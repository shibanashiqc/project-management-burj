import { Injectable } from '@nestjs/common';
import { NotificationType, Role } from '@prisma/client';
import { PrismaService } from '../common/prisma.service';
import { PushService } from './push.service';

export interface NotificationInput {
  type: NotificationType;
  title: string;
  body: string;
  projectId?: string;
  invoiceId?: string;
  noticeId?: string;
  /** Same user + dedupeKey is only ever stored once. */
  dedupeKey: string;
}

@Injectable()
export class NotificationsService {
  constructor(private prisma: PrismaService, private push: PushService) {}

  /** Stores the alert for each user (once per dedupeKey) and pushes it to their devices. */
  async notifyUsers(userIds: (string | null | undefined)[], n: NotificationInput) {
    const ids = [...new Set(userIds.filter((u): u is string => Boolean(u)))];
    if (ids.length === 0) return 0;
    // MySQL has no createManyAndReturn, so find who already has this alert first.
    const existing = await this.prisma.notification.findMany({
      where: { userId: { in: ids }, dedupeKey: n.dedupeKey },
      select: { userId: true },
    });
    const had = new Set(existing.map((e) => e.userId));
    const fresh = ids.filter((id) => !had.has(id));
    if (fresh.length === 0) return 0;
    await this.prisma.notification.createMany({
      data: fresh.map((userId) => ({ userId, ...n })),
      skipDuplicates: true,
    });
    const created = fresh.map((userId) => ({ userId }));
    if (created.length > 0) {
      const data: Record<string, string> = { type: n.type };
      if (n.projectId) data.projectId = n.projectId;
      if (n.invoiceId) data.invoiceId = n.invoiceId;
      if (n.noticeId) data.noticeId = n.noticeId;
      // Push in the background so a slow network never delays the request.
      void this.push.sendToUsers(created.map((c) => c.userId), { title: n.title, body: n.body, data });
    }
    return created.length;
  }

  async usersWithRoles(roles: Role[]) {
    const users = await this.prisma.user.findMany({ where: { role: { in: roles }, active: true }, select: { id: true } });
    return users.map((u) => u.id);
  }

  list(userId: string, unreadOnly: boolean) {
    return this.prisma.notification.findMany({
      where: { userId, ...(unreadOnly ? { read: false } : {}) },
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: { project: { select: { id: true, name: true, code: true } } },
    });
  }

  unreadCount(userId: string) {
    return this.prisma.notification.count({ where: { userId, read: false } }).then((count) => ({ count }));
  }

  async markRead(userId: string, id: string) {
    await this.prisma.notification.updateMany({ where: { id, userId }, data: { read: true } });
    return { success: true };
  }

  async markAllRead(userId: string) {
    await this.prisma.notification.updateMany({ where: { userId, read: false }, data: { read: true } });
    return { success: true };
  }
}
