import { Body, Controller, ForbiddenException, Get, Headers, HttpCode, Module, NotFoundException, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { IsIn, IsString, MaxLength, MinLength } from 'class-validator';
import { PrismaService } from '../common/prisma.service';
import { AuthUser, CurrentUser, Public, Roles } from '../common/auth.decorators';
import { timingSafeEqual } from 'crypto';
import { NotificationSchedulerService } from './notification-scheduler.service';
import { NotificationsService } from './notifications.service';
import { PushService } from './push.service';

export class RegisterDeviceDto {
  @IsString() @MinLength(10) @MaxLength(512) token!: string;
  @IsIn(['android', 'windows', 'ios', 'web']) platform!: string;
}

export class UnregisterDeviceDto {
  @IsString() @MaxLength(512) token!: string;
}

/** Firebase tokens of the signed-in user's phones and PCs, for push notifications. */
@ApiTags('notifications')
@ApiBearerAuth()
@Controller('devices')
export class DevicesController {
  constructor(private prisma: PrismaService, private push: PushService) {}

  /** Tells the app whether the server can send push notifications. */
  @Get('push-status') status() { return { enabled: this.push.enabled }; }

  /** Saves the token for the current user. A token moves to whoever signed in last on that device. */
  @Post() @HttpCode(200)
  async register(@CurrentUser() u: AuthUser, @Body() dto: RegisterDeviceDto) {
    await this.prisma.deviceToken.upsert({
      where: { token: dto.token },
      create: { token: dto.token, platform: dto.platform, userId: u.id },
      update: { platform: dto.platform, userId: u.id },
    });
    return { success: true };
  }

  /** Called on sign-out so the device stops receiving this user's alerts. */
  @Post('unregister') @HttpCode(200)
  async unregister(@CurrentUser() u: AuthUser, @Body() dto: UnregisterDeviceDto) {
    await this.prisma.deviceToken.deleteMany({ where: { token: dto.token, userId: u.id } });
    return { success: true };
  }
}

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

  /**
   * For hosts that may put the app to sleep (shared hosting), so the 07:00 run is not missed:
   * a cron job calls this with the CRON_SECRET in the X-Cron-Key header. Repeats are harmless
   * because each alert is stored once per user. Disabled (404) when CRON_SECRET is not set.
   */
  @Public() @Post('cron') @HttpCode(200)
  async cron(@Headers('x-cron-key') key?: string) {
    const secret = process.env.CRON_SECRET;
    if (!secret) throw new NotFoundException();
    const a = Buffer.from(key ?? '');
    const b = Buffer.from(secret);
    if (a.length !== b.length || !timingSafeEqual(a, b)) throw new ForbiddenException('Invalid cron key');
    return { created: await this.scheduler.runAll(new Date()) };
  }
}

@Module({
  controllers: [NotificationsController, DevicesController],
  providers: [NotificationsService, NotificationSchedulerService, PushService],
  exports: [NotificationsService, PushService],
})
export class NotificationsModule {}
