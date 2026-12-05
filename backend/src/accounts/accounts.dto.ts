import { PartialType } from '@nestjs/swagger';
import { ExpenseCategory, PaymentStatus } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsBoolean, IsDateString, IsEnum, IsNumber, IsOptional, IsString, IsUUID, Max, Min, MinLength } from 'class-validator';

export class CreateInvoiceDto {
  @IsUUID() projectId!: string;
  @IsString() @MinLength(1) invoiceNumber!: string;
  @IsDateString() invoiceDate!: string;
  @IsOptional() @IsString() companyName?: string;
  @IsOptional() @IsString() lpoNumber?: string;
  @Type(() => Number) @IsNumber() @Min(0) subtotal!: number;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(0) @Max(100) vatRate?: number;
  @IsOptional() @IsDateString() sentDate?: string;
  @IsOptional() @IsBoolean() sentByMail?: boolean;
  @IsOptional() @IsBoolean() sentHardCopy?: boolean;
  @IsOptional() @IsBoolean() sentWhatsApp?: boolean;
  @IsOptional() @IsString() sentOtherRemarks?: string;
  @IsOptional() @IsDateString() expectedPaymentDate?: string;
  @IsOptional() @IsDateString() followUpDate?: string;
  @IsOptional() @IsString() remarks?: string;
}
export class UpdateInvoiceDto extends PartialType(CreateInvoiceDto) {}

export class InvoiceQueryDto {
  @IsOptional() @IsUUID() projectId?: string;
  @IsOptional() @IsEnum(PaymentStatus) paymentStatus?: PaymentStatus;
  @IsOptional() @IsString() search?: string;
}

export class CreatePaymentDto {
  @Type(() => Number) @IsNumber() @Min(0.01) amount!: number;
  @IsDateString() paymentDate!: string;
  @IsOptional() @IsString() mode?: string;
  @IsOptional() @IsString() reference?: string;
}

export class CreateExpenseDto {
  @IsEnum(ExpenseCategory) category!: ExpenseCategory;
  @Type(() => Number) @IsNumber() @Min(0) amount!: number;
  @IsDateString() expenseDate!: string;
  @IsOptional() @IsString() description?: string;
}
export class UpdateExpenseDto extends PartialType(CreateExpenseDto) {}
