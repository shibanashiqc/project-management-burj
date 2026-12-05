import { BadRequestException, Body, Controller, Delete, ForbiddenException, Get, Injectable, Module, Param, ParseUUIDPipe, Post, Query, Res, StreamableFile, UploadedFile, UseInterceptors } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiConsumes, ApiTags } from '@nestjs/swagger';
import { AttachmentCategory, Role } from '@prisma/client';
import { IsEnum, IsOptional, IsUUID } from 'class-validator';
import { randomUUID } from 'crypto';
import type { Response } from 'express';
import { createReadStream, promises as fs } from 'fs';
import { extname, join, resolve } from 'path';
import { AuthUser, CurrentUser } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';

export const MAX_UPLOAD_BYTES = 25 * 1024 * 1024;
export const ALLOWED_MIME = [
  'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif',
  'application/pdf',
  'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.ms-excel', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/acad', 'image/vnd.dwg', 'application/dxf', 'application/octet-stream',
];
const FINANCE_CATEGORIES: AttachmentCategory[] = [AttachmentCategory.INVOICE];
const ACCOUNTS_CATEGORIES: AttachmentCategory[] = [AttachmentCategory.INVOICE, AttachmentCategory.PURCHASE_BILL, AttachmentCategory.DOCUMENT];
const SITE_CATEGORIES: AttachmentCategory[] = [
  AttachmentCategory.BEFORE_PHOTO, AttachmentCategory.FINAL_PHOTO, AttachmentCategory.DAILY_REPORT,
  AttachmentCategory.PURCHASE_BILL, AttachmentCategory.COMPLETION_CERTIFICATE, AttachmentCategory.PHOTO,
];

export class UploadDto {
  @IsEnum(AttachmentCategory) category!: AttachmentCategory;
  @IsOptional() @IsUUID() dailyReportId?: string;
  @IsOptional() @IsUUID() purchaseId?: string;
  @IsOptional() @IsUUID() invoiceId?: string;
}
export class ListQuery {
  @IsOptional() @IsEnum(AttachmentCategory) category?: AttachmentCategory;
}

@Injectable()
export class AttachmentsService {
  private root: string;
  constructor(private prisma: PrismaService, private access: ProjectAccessService, config: ConfigService) {
    this.root = resolve(config.get<string>('UPLOAD_DIR') ?? './uploads');
  }

  private assertCategoryAllowed(user: AuthUser, category: AttachmentCategory, write: boolean) {
    if (ProjectAccessService.isManagement(user)) return;
    if (user.role === Role.ACCOUNTS) {
      if (write && !ACCOUNTS_CATEGORIES.includes(category)) throw new ForbiddenException('Accounts can upload invoices, bills and documents only');
      return;
    }
    if (FINANCE_CATEGORIES.includes(category)) throw new ForbiddenException('Finance documents are restricted');
    if (write && user.role !== Role.SUPERVISOR) throw new ForbiddenException('Only supervisors and managers can upload');
    if (write && !SITE_CATEGORIES.includes(category)) throw new ForbiddenException('Supervisors can upload site documents only');
  }

  async list(user: AuthUser, projectId: string, category?: AttachmentCategory) {
    await this.access.assertAccess(user, projectId);
    const hidden = ProjectAccessService.seesFinance(user) ? [] : FINANCE_CATEGORIES;
    return this.prisma.attachment.findMany({
      where: { projectId, ...(category ? { category } : { category: { notIn: hidden } }) },
      orderBy: { createdAt: 'desc' },
      include: { uploadedBy: { select: { id: true, name: true } } },
    });
  }

  async upload(user: AuthUser, projectId: string, dto: UploadDto, file?: Express.Multer.File) {
    if (!file) throw new BadRequestException('File is required');
    if (!ALLOWED_MIME.includes(file.mimetype)) throw new BadRequestException(`File type ${file.mimetype} is not allowed`);
    this.assertCategoryAllowed(user, dto.category, true);
    if (user.role !== Role.SUPERVISOR) await this.access.assertAccess(user, projectId);
    else await this.access.assertSiteWrite(user, projectId);
    await this.assertLinkedRecords(projectId, dto);
    const storageKey = `${projectId}/${randomUUID()}${extname(file.originalname).toLowerCase().slice(0, 10)}`;
    const path = join(this.root, storageKey);
    await fs.mkdir(join(this.root, projectId), { recursive: true });
    await fs.writeFile(path, file.buffer);
    return this.prisma.attachment.create({
      data: { projectId, category: dto.category, fileName: file.originalname, mimeType: file.mimetype, size: file.size, storageKey, uploadedById: user.id, dailyReportId: dto.dailyReportId, purchaseId: dto.purchaseId, invoiceId: dto.invoiceId },
    });
  }

  private async assertLinkedRecords(projectId: string, dto: UploadDto) {
    const checks: [string | undefined, () => Promise<{ projectId: string } | null>][] = [
      [dto.dailyReportId, () => this.prisma.dailyReport.findUnique({ where: { id: dto.dailyReportId! }, select: { projectId: true } })],
      [dto.purchaseId, () => this.prisma.purchase.findUnique({ where: { id: dto.purchaseId! }, select: { projectId: true } })],
      [dto.invoiceId, () => this.prisma.invoice.findUnique({ where: { id: dto.invoiceId! }, select: { projectId: true } })],
    ];
    for (const [id, find] of checks) {
      if (!id) continue;
      const rec = await find();
      if (!rec || rec.projectId !== projectId) throw new BadRequestException('Linked record does not belong to this project');
    }
  }

  async open(user: AuthUser, id: string) {
    const att = await this.prisma.attachment.findUniqueOrThrow({ where: { id } });
    await this.access.assertAccess(user, att.projectId);
    this.assertCategoryAllowed(user, att.category, false);
    return { att, stream: createReadStream(join(this.root, att.storageKey)) };
  }

  async remove(user: AuthUser, id: string) {
    const att = await this.prisma.attachment.findUniqueOrThrow({ where: { id } });
    if (!ProjectAccessService.isManagement(user) && att.uploadedById !== user.id) throw new ForbiddenException('You can only delete your own uploads');
    await this.access.assertAccess(user, att.projectId);
    await this.prisma.attachment.delete({ where: { id } });
    await fs.rm(join(this.root, att.storageKey), { force: true });
    return { success: true };
  }
}

@ApiTags('attachments')
@ApiBearerAuth()
@Controller()
export class AttachmentsController {
  constructor(private s: AttachmentsService) {}

  @Get('projects/:projectId/attachments')
  list(@CurrentUser() u: AuthUser, @Param('projectId', ParseUUIDPipe) id: string, @Query() q: ListQuery) {
    return this.s.list(u, id, q.category);
  }

  @Post('projects/:projectId/attachments')
  @ApiConsumes('multipart/form-data')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: MAX_UPLOAD_BYTES } }))
  upload(@CurrentUser() u: AuthUser, @Param('projectId', ParseUUIDPipe) id: string, @Body() dto: UploadDto, @UploadedFile() file?: Express.Multer.File) {
    return this.s.upload(u, id, dto, file);
  }

  @Get('attachments/:id/download')
  async download(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Res({ passthrough: true }) res: Response) {
    const { att, stream } = await this.s.open(u, id);
    res.set({ 'Content-Type': att.mimeType, 'Content-Disposition': `inline; filename="${encodeURIComponent(att.fileName)}"` });
    return new StreamableFile(stream);
  }

  @Delete('attachments/:id')
  remove(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.s.remove(u, id);
  }
}

@Module({ controllers: [AttachmentsController], providers: [AttachmentsService] })
export class AttachmentsModule {}
