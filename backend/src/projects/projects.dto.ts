import { PartialType } from '@nestjs/swagger';
import { Priority, ProjectStatus, WorkCategory } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsArray, IsBoolean, IsDateString, IsEnum, IsNumber, IsOptional, IsString, IsUrl, IsUUID, Min, MinLength } from 'class-validator';

export class CreateProjectDto {
  @IsString() @MinLength(2) name!: string;
  @IsUUID() clientId!: string;
  @IsOptional() @IsString() objectives?: string;
  @IsOptional() @IsString() lpoNumber?: string;
  @IsOptional() @IsDateString() lpoDate?: string;
  @IsOptional() @IsString() quotationNumber?: string;
  @IsOptional() @IsString() location?: string;
  @IsOptional() @IsUrl() mapsLink?: string;
  @IsOptional() @IsString() siteContactPerson?: string;
  @IsOptional() @IsString() siteContactNumber?: string;
  @IsOptional() @IsBoolean() advanceReceived?: boolean;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(0) advanceAmount?: number;
  @IsOptional() @IsString() advancePaymentMode?: string;
  @IsOptional() @IsDateString() advanceReceivedDate?: string;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(0) contractValue?: number;
  @IsOptional() @IsEnum(WorkCategory) workCategory?: WorkCategory;
  @IsOptional() @IsString() workSubCategory?: string;
  @IsOptional() @IsString() scopeOfWork?: string;
  @IsOptional() @IsString() remarks?: string;
  @IsOptional() @IsUUID() supervisorId?: string;
  @IsOptional() @IsArray() @IsUUID('all', { each: true }) memberIds?: string[];
  @IsOptional() @IsEnum(Priority) priority?: Priority;
  @IsOptional() @IsDateString() startDate?: string;
  @IsOptional() @IsDateString() expectedCompletionDate?: string;
  @IsOptional() @IsString() assignmentRemarks?: string;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(0) retentionAmount?: number;
  @IsOptional() @IsDateString() retentionDueDate?: string;
}

export class UpdateProjectDto extends PartialType(CreateProjectDto) {
  @IsOptional() @IsBoolean() materialsPending?: boolean;
  @IsOptional() @IsString() executionRemarks?: string;
  @IsOptional() @IsBoolean() completionVerified?: boolean;
}

export class ProjectQueryDto {
  @IsOptional() @IsEnum(ProjectStatus) status?: ProjectStatus;
  @IsOptional() @IsEnum(Priority) priority?: Priority;
  @IsOptional() @IsEnum(WorkCategory) workCategory?: WorkCategory;
  @IsOptional() @IsUUID() clientId?: string;
  @IsOptional() @IsString() search?: string;
}

export class SetMembersDto {
  @IsArray() @IsUUID('all', { each: true }) userIds!: string[];
}

export class StatusChangeDto {
  @IsEnum(ProjectStatus) status!: ProjectStatus;
  @IsOptional() @IsDateString() date?: string;
  @IsOptional() @IsString() remarks?: string;
}

export class CloseProjectDto {
  @IsOptional() @IsString() closingRemarks?: string;
}

export class ReviewProjectDto {
  @IsOptional() @IsString() finalReport?: string;
  @IsOptional() @IsString() improvements?: string;
}
