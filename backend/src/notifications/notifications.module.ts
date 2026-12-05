import { Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { AuthUser, CurrentUser, Roles } from '../common/auth.decorators';
import { NotificationSchedulerService } from './notification-scheduler.service';
import { NotificationsService } from './notifications.service';

@ApiTags('notifications')
@ApiBearerAuth()
@Controller('notifications')
export class NotificationsController {
  constructor(private s: NotificationsService, private scheduler: NotificationSchedulerService) {}
  @Get() list(@CurrentUser() u: AuthUser, @Query('unread') unread?: string) { return this.s.list(u.id, unread === 'true'); }
  @Get('unread-count') unread(@CurrentUser() u: AuthUser) { return this.s.unreadCount(u.id); }
  @Post('read-all') @HttpCode(200) readAll(@CurrentUser() u: AuthUser) { return this.s.markAllRead(u.id); }
  @Post(':id/read') @HttpCode(200) read(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.s.markRead(u.id, id); }

  /** Lets the Main Admin trigger the daily checks immediately. */
  @Roles(Role.ADMIN) @Post('run-checks') @HttpCode(200)
  async run() { return { created: await this.scheduler.runAll(new Date()) }; }
}

@Module({
  controllers: [NotificationsController],
  providers: [NotificationsService, NotificationSchedulerService],
  exports: [NotificationsService],
})
export class NotificationsModule {}
