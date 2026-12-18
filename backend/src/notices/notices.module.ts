import { BadRequestException, Body, Controller, Delete, Get, HttpCode, Injectable, Module, NotFoundException, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags, PartialType } from '@nestjs/swagger';
import { NoticeCategory, NotificationType, Prisma, Role } from '@prisma/client';
import { IsArray, IsBoolean, IsDateString, IsEnum, IsIn, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
import { AuthUser, CurrentUser, LOGIN_ROLES, Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { NotificationsModule } from '../notifications/notifications.module';
import { NotificationsService } from '../notifications/notifications.service';

/** Roles a notice can be addressed to (everyone who signs in). */
export const NOTICE_AUDIENCE: Role[] = LOGIN_ROLES;

export class CreateNoticeDto {
  @IsString() @MinLength(2) @MaxLength(150) title!: string;
  @IsString() @MinLength(1) @MaxLength(5000) body!: string;
  @IsOptional() @IsEnum(NoticeCategory) category?: NoticeCategory;
  @IsOptional() @IsBoolean() pinned?: boolean;
  /** Empty or missing = everyone who signs in. */
  @IsOptional() @IsArray() @IsIn(NOTICE_AUDIENCE, { each: true }) audience?: Role[];
  @IsOptional() @IsDateString() expiresAt?: string | null;
}

export class UpdateNoticeDto extends PartialType(CreateNoticeDto) {}

const CATEGORY_LABEL: Record<NoticeCategory, string> = {
  GENERAL: 'Notice',
  LEAVE: 'Leave notice',
  HOLIDAY: 'Holiday notice',
  URGENT: 'Urgent notice',
};

const author = { select: { id: true, name: true } } as const;

/** MySQL has no array columns, so the audience is stored as ",MANAGER,SUPERVISOR," ("" = everyone). */
export const encodeAudience = (roles: Role[]) => (roles.length ? `,${[...new Set(roles)].join(',')},` : '');
export const decodeAudience = (s: string): Role[] => s.split(',').filter(Boolean) as Role[];
const withAudience = <T extends { audience: string }>(n: T) => ({ ...n, audience: decodeAudience(n.audience) });

@Injectable()
export class NoticesService {
  constructor(private prisma: PrismaService, private notifications: NotificationsService) {}

  /** Notices addressed to this role, or to everyone. */
  private visibleTo(role: Role): Prisma.NoticeWhereInput {
    return role === Role.ADMIN ? {} : { OR: [{ audience: '' }, { audience: { contains: `,${role},` } }] };
  }

  /** Active users who should receive the notice, excluding the author. */
  private async recipients(audience: Role[], exceptId?: string) {
    const roles = audience.length ? [...new Set([...audience, Role.ADMIN])] : NOTICE_AUDIENCE;
    const users = await this.prisma.user.findMany({ where: { role: { in: roles }, active: true, id: exceptId ? { not: exceptId } : undefined }, select: { id: true, name: true, role: true } });
    return users;
  }

  async list(user: AuthUser, includeExpired = false) {
    const now = new Date();
    const showExpired = includeExpired && user.role === Role.ADMIN;
    const notices = await this.prisma.notice.findMany({
      where: { AND: [this.visibleTo(user.role), showExpired ? {} : { OR: [{ expiresAt: null }, { expiresAt: { gt: now } }] }] },
      orderBy: [{ pinned: 'desc' }, { createdAt: 'desc' }],
      take: 200,
      include: { createdBy: author, reads: { where: { userId: user.id }, select: { readAt: true } }, _count: { select: { reads: true } } },
    });
    return notices.map(({ reads, _count, ...n }) => ({
      ...withAudience(n),
      read: reads.length > 0 || n.createdById === user.id,
      expired: n.expiresAt !== null && n.expiresAt <= now,
      ...(user.role === Role.ADMIN ? { readCount: _count.reads } : {}),
    }));
  }

  async unreadCount(user: AuthUser) {
    const count = await this.prisma.notice.count({
      where: {
        AND: [this.visibleTo(user.role), { OR: [{ expiresAt: null }, { expiresAt: { gt: new Date() } }] }],
        createdById: { not: user.id },
        reads: { none: { userId: user.id } },
      },
    });
    return { count };
  }

  private async findVisible(user: AuthUser, id: string) {
    const n = await this.prisma.notice.findFirst({ where: { id, ...this.visibleTo(user.role) }, include: { createdBy: author } });
    if (!n) throw new NotFoundException('Notice not found');
    return n;
  }

  async get(user: AuthUser, id: string) {
    const n = await this.findVisible(user, id);
    const read = await this.prisma.noticeRead.findUnique({ where: { noticeId_userId: { noticeId: id, userId: user.id } } });
    return { ...withAudience(n), read: Boolean(read) || n.createdById === user.id, expired: n.expiresAt !== null && n.expiresAt <= new Date() };
  }

  async create(admin: AuthUser, dto: CreateNoticeDto) {
    if (dto.expiresAt && new Date(dto.expiresAt) <= new Date()) throw new BadRequestException('The expiry date must be in the future');
    const notice = await this.prisma.notice.create({
      data: {
        title: dto.title.trim(),
        body: dto.body.trim(),
        category: dto.category ?? NoticeCategory.GENERAL,
        pinned: dto.pinned ?? false,
        audience: encodeAudience(dto.audience ?? []),
        expiresAt: dto.expiresAt ? new Date(dto.expiresAt) : null,
        createdById: admin.id,
      },
      include: { createdBy: author },
    });
    const to = await this.recipients(decodeAudience(notice.audience), admin.id);
    const sentTo = await this.notifications.notifyUsers(to.map((u) => u.id), {
      type: NotificationType.NOTICE,
      noticeId: notice.id,
      title: `${CATEGORY_LABEL[notice.category]}: ${notice.title}`,
      body: notice.body.length > 180 ? `${notice.body.slice(0, 177)}...` : notice.body,
      dedupeKey: `notice:${notice.id}`,
    });
    return { ...withAudience(notice), read: true, expired: false, readCount: 0, sentTo };
  }

  async update(id: string, dto: UpdateNoticeDto) {
    await this.prisma.notice.findUniqueOrThrow({ where: { id } });
    if (dto.expiresAt && new Date(dto.expiresAt) <= new Date()) throw new BadRequestException('The expiry date must be in the future');
    const notice = await this.prisma.notice.update({
      where: { id },
      data: {
        title: dto.title?.trim(),
        body: dto.body?.trim(),
        category: dto.category,
        pinned: dto.pinned,
        audience: dto.audience ? encodeAudience(dto.audience) : undefined,
        expiresAt: dto.expiresAt === undefined ? undefined : dto.expiresAt ? new Date(dto.expiresAt) : null,
      },
      include: { createdBy: author },
    });
    return withAudience(notice);
  }

  async remove(id: string) {
    await this.prisma.notice.delete({ where: { id } });
    return { success: true };
  }

  /** Marks the notice and its alert as read. */
  async markRead(user: AuthUser, id: string) {
    await this.findVisible(user, id);
    await this.prisma.noticeRead.upsert({
      where: { noticeId_userId: { noticeId: id, userId: user.id } },
      create: { noticeId: id, userId: user.id },
      update: {},
    });
    await this.prisma.notification.updateMany({ where: { noticeId: id, userId: user.id }, data: { read: true } });
    return { success: true };
  }

  /** Who has seen the notice, for the Main Admin. */
  async readers(id: string) {
    const notice = await this.prisma.notice.findUnique({ where: { id }, include: { reads: true } });
    if (!notice) throw new NotFoundException('Notice not found');
    const readAt = new Map(notice.reads.map((r) => [r.userId, r.readAt]));
    const people = await this.recipients(decodeAudience(notice.audience), notice.createdById);
    const rows = people
      .map((u) => ({ userId: u.id, name: u.name, role: u.role, readAt: readAt.get(u.id) ?? null }))
      .sort((a, b) => Number(Boolean(b.readAt)) - Number(Boolean(a.readAt)) || a.name.localeCompare(b.name));
    return { total: rows.length, read: rows.filter((r) => r.readAt).length, people: rows };
  }
}

@ApiTags('notices')
@ApiBearerAuth()
@Controller('notices')
export class NoticesController {
  constructor(private s: NoticesService) {}

  @Get() list(@CurrentUser() u: AuthUser, @Query('includeExpired') includeExpired?: string) {
    return this.s.list(u, includeExpired === 'true');
  }
  @Get('unread-count') unread(@CurrentUser() u: AuthUser) { return this.s.unreadCount(u); }
  @Get(':id') get(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.s.get(u, id); }
  @Post(':id/read') @HttpCode(200) read(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.s.markRead(u, id); }

  @Roles(Role.ADMIN) @Post() create(@CurrentUser() u: AuthUser, @Body() dto: CreateNoticeDto) { return this.s.create(u, dto); }
  @Roles(Role.ADMIN) @Patch(':id') update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateNoticeDto) { return this.s.update(id, dto); }
  @Roles(Role.ADMIN) @Delete(':id') remove(@Param('id', ParseUUIDPipe) id: string) { return this.s.remove(id); }
  @Roles(Role.ADMIN) @Get(':id/readers') readers(@Param('id', ParseUUIDPipe) id: string) { return this.s.readers(id); }
}

@Module({ imports: [NotificationsModule], controllers: [NoticesController], providers: [NoticesService] })
export class NoticesModule {}
