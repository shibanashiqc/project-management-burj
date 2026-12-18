import { Body, ConflictException, Controller, Delete, Get, Injectable, Module, Param, ParseUUIDPipe, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiTags, PartialType } from '@nestjs/swagger';
import { Prisma, SnagStatus } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsBoolean, IsDateString, IsEnum, IsInt, IsNumber, IsOptional, IsString, Max, Min, MinLength } from 'class-validator';
import { AuthUser, CurrentUser, SITE_ROLES, Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';

export class DailyReportDto {
  @IsDateString() reportDate!: string;
  @IsString() @MinLength(2) workDone!: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(100) progressPercent?: number;
  @Type(() => Number) @IsInt() @Min(0) employeesWorked!: number;
  @Type(() => Number) @IsNumber() @Min(0) @Max(24) workingHours!: number;
  @IsOptional() @IsString() remarks?: string;
}
export class UpdateDailyReportDto extends PartialType(DailyReportDto) {}

export class PurchaseDto {
  @IsDateString() purchaseDate!: string;
  @IsString() @MinLength(1) item!: string;
  @IsOptional() @IsString() vendor?: string;
  @IsOptional() @IsString() billNumber?: string;
  @Type(() => Number) @IsNumber() @Min(0) amount!: number;
  @IsOptional() @IsBoolean() delivered?: boolean;
  @IsOptional() @IsString() remarks?: string;
}
export class UpdatePurchaseDto extends PartialType(PurchaseDto) {}

export class SnagDto {
  @IsString() @MinLength(2) description!: string;
}
export class UpdateSnagDto {
  @IsOptional() @IsString() description?: string;
  @IsOptional() @IsEnum(SnagStatus) status?: SnagStatus;
}

@Injectable()
export class ExecutionService {
  constructor(private prisma: PrismaService, private access: ProjectAccessService) {}

  // Daily reports
  async listReports(user: AuthUser, projectId: string) {
    await this.access.assertAccess(user, projectId);
    return this.prisma.dailyReport.findMany({
      where: { projectId },
      orderBy: { reportDate: 'desc' },
      include: { author: { select: { id: true, name: true } }, attachments: true },
    });
  }
  async createReport(user: AuthUser, projectId: string, dto: DailyReportDto) {
    await this.access.assertSiteWrite(user, projectId);
    try {
      return await this.prisma.dailyReport.create({ data: { ...dto, reportDate: new Date(dto.reportDate), projectId, authorId: user.id } });
    } catch (e) {
      if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002') throw new ConflictException('A report for this date already exists');
      throw e;
    }
  }
  async updateReport(user: AuthUser, id: string, dto: UpdateDailyReportDto) {
    const r = await this.prisma.dailyReport.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, r.projectId);
    return this.prisma.dailyReport.update({ where: { id }, data: { ...dto, reportDate: dto.reportDate ? new Date(dto.reportDate) : undefined } });
  }
  async deleteReport(user: AuthUser, id: string) {
    const r = await this.prisma.dailyReport.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, r.projectId);
    await this.prisma.dailyReport.delete({ where: { id } });
    return { success: true };
  }

  // Purchases
  async listPurchases(user: AuthUser, projectId: string) {
    await this.access.assertAccess(user, projectId);
    return this.prisma.purchase.findMany({ where: { projectId }, orderBy: { purchaseDate: 'desc' }, include: { attachments: true } });
  }
  async createPurchase(user: AuthUser, projectId: string, dto: PurchaseDto) {
    await this.access.assertSiteWrite(user, projectId);
    return this.prisma.purchase.create({ data: { ...dto, purchaseDate: new Date(dto.purchaseDate), projectId } });
  }
  async updatePurchase(user: AuthUser, id: string, dto: UpdatePurchaseDto) {
    const p = await this.prisma.purchase.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, p.projectId);
    return this.prisma.purchase.update({ where: { id }, data: { ...dto, purchaseDate: dto.purchaseDate ? new Date(dto.purchaseDate) : undefined } });
  }
  async deletePurchase(user: AuthUser, id: string) {
    const p = await this.prisma.purchase.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, p.projectId);
    await this.prisma.purchase.delete({ where: { id } });
    return { success: true };
  }

  // Snag list
  async listSnags(user: AuthUser, projectId: string) {
    await this.access.assertAccess(user, projectId);
    return this.prisma.snagItem.findMany({ where: { projectId }, orderBy: [{ status: 'asc' }, { createdAt: 'asc' }] });
  }
  async createSnag(user: AuthUser, projectId: string, dto: SnagDto) {
    await this.access.assertSiteWrite(user, projectId);
    return this.prisma.snagItem.create({ data: { ...dto, projectId } });
  }
  async updateSnag(user: AuthUser, id: string, dto: UpdateSnagDto) {
    const s = await this.prisma.snagItem.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, s.projectId);
    const resolvedAt = dto.status === SnagStatus.RESOLVED ? s.resolvedAt ?? new Date() : dto.status === SnagStatus.OPEN ? null : undefined;
    return this.prisma.snagItem.update({ where: { id }, data: { ...dto, resolvedAt } });
  }
  async deleteSnag(user: AuthUser, id: string) {
    const s = await this.prisma.snagItem.findUniqueOrThrow({ where: { id } });
    await this.access.assertSiteWrite(user, s.projectId);
    await this.prisma.snagItem.delete({ where: { id } });
    return { success: true };
  }
}

const P = ParseUUIDPipe;

@ApiTags('execution')
@ApiBearerAuth()
@Controller()
export class ExecutionController {
  constructor(private s: ExecutionService) {}

  @Get('projects/:projectId/daily-reports') listReports(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string) { return this.s.listReports(u, id); }
  @Roles(...SITE_ROLES) @Post('projects/:projectId/daily-reports') createReport(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string, @Body() dto: DailyReportDto) { return this.s.createReport(u, id, dto); }
  @Roles(...SITE_ROLES) @Patch('daily-reports/:id') updateReport(@CurrentUser() u: AuthUser, @Param('id', P) id: string, @Body() dto: UpdateDailyReportDto) { return this.s.updateReport(u, id, dto); }
  @Roles(...SITE_ROLES) @Delete('daily-reports/:id') deleteReport(@CurrentUser() u: AuthUser, @Param('id', P) id: string) { return this.s.deleteReport(u, id); }

  @Get('projects/:projectId/purchases') listPurchases(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string) { return this.s.listPurchases(u, id); }
  @Roles(...SITE_ROLES) @Post('projects/:projectId/purchases') createPurchase(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string, @Body() dto: PurchaseDto) { return this.s.createPurchase(u, id, dto); }
  @Roles(...SITE_ROLES) @Patch('purchases/:id') updatePurchase(@CurrentUser() u: AuthUser, @Param('id', P) id: string, @Body() dto: UpdatePurchaseDto) { return this.s.updatePurchase(u, id, dto); }
  @Roles(...SITE_ROLES) @Delete('purchases/:id') deletePurchase(@CurrentUser() u: AuthUser, @Param('id', P) id: string) { return this.s.deletePurchase(u, id); }

  @Get('projects/:projectId/snags') listSnags(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string) { return this.s.listSnags(u, id); }
  @Roles(...SITE_ROLES) @Post('projects/:projectId/snags') createSnag(@CurrentUser() u: AuthUser, @Param('projectId', P) id: string, @Body() dto: SnagDto) { return this.s.createSnag(u, id, dto); }
  @Roles(...SITE_ROLES) @Patch('snags/:id') updateSnag(@CurrentUser() u: AuthUser, @Param('id', P) id: string, @Body() dto: UpdateSnagDto) { return this.s.updateSnag(u, id, dto); }
  @Roles(...SITE_ROLES) @Delete('snags/:id') deleteSnag(@CurrentUser() u: AuthUser, @Param('id', P) id: string) { return this.s.deleteSnag(u, id); }
}

@Module({ controllers: [ExecutionController], providers: [ExecutionService] })
export class ExecutionModule {}
