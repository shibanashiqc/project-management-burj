import { Injectable } from '@nestjs/common';
import { NotificationType, Role } from '@prisma/client';
import { PrismaService } from '../common/prisma.service';

export interface NotificationInput {
  type: NotificationType;
  title: string;
  body: string;
  projectId?: string;
  invoiceId?: string;
  /** Same user + dedupeKey is only ever stored once. */
  dedupeKey: string;
}

@Injectable()
export class NotificationsService {
  constructor(private prisma: PrismaService) {}

  async notifyUsers(userIds: (string | null | undefined)[], n: NotificationInput) {
    const ids = [...new Set(userIds.filter((u): u is string => Boolean(u)))];
    if (ids.length === 0) return 0;
    const res = await this.prisma.notification.createMany({
      data: ids.map((userId) => ({ userId, ...n })),
      skipDuplicates: true,
    });
    return res.count;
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
