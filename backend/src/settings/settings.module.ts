import { Body, Controller, Get, Global, Injectable, Module, Patch } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Role, Setting } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsInt, IsNumber, IsOptional, IsString, Length, Max, Min, MinLength } from 'class-validator';
import { Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';

export class UpdateSettingsDto {
  @IsOptional() @IsString() @MinLength(2) companyName?: string;
  @IsOptional() @IsString() companyAddress?: string;
  @IsOptional() @IsString() companyTrn?: string;
  @IsOptional() @IsString() @Length(3, 3) currency?: string;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(0) @Max(100) vatRate?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(90) startingSoonDays?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(90) deadlineWarningDays?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(90) invoicePendingDays?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(90) paymentDueDays?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(180) retentionWarningDays?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(365) autoArchiveAfterDays?: number;
}

@Injectable()
export class SettingsService {
  constructor(private prisma: PrismaService) {}

  /** Returns the settings row, creating it with defaults the first time. */
  get(): Promise<Setting> {
    return this.prisma.setting.upsert({ where: { id: 1 }, update: {}, create: { id: 1 } });
  }

  async update(dto: UpdateSettingsDto) {
    await this.get();
    return this.prisma.setting.update({ where: { id: 1 }, data: { ...dto, currency: dto.currency?.toUpperCase() } });
  }
}

@ApiTags('settings')
@ApiBearerAuth()
@Controller('settings')
export class SettingsController {
  constructor(private s: SettingsService) {}
  @Get() get() { return this.s.get(); }
  @Roles(Role.ADMIN) @Patch() update(@Body() dto: UpdateSettingsDto) { return this.s.update(dto); }
}

@Global()
@Module({ controllers: [SettingsController], providers: [SettingsService], exports: [SettingsService] })
export class SettingsModule {}
