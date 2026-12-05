import { BadRequestException, Body, ConflictException, Controller, Delete, Get, Injectable, Module, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { PaymentStatus, Prisma } from '@prisma/client';
import { FINANCE_VIEW_ROLES, FINANCE_WRITE_ROLES, Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { SettingsService } from '../settings/settings.module';
import { CreateExpenseDto, CreateInvoiceDto, CreatePaymentDto, InvoiceQueryDto, UpdateExpenseDto, UpdateInvoiceDto } from './accounts.dto';
import { computeInvoiceTotals, FinanceService, paymentStatusFor } from './finance.service';

const d = (v?: string) => (v ? new Date(v) : undefined);

@Injectable()
export class AccountsService {
  constructor(private prisma: PrismaService, private finance: FinanceService, private settings: SettingsService) {}

  listInvoices(q: InvoiceQueryDto) {
    return this.prisma.invoice.findMany({
      where: {
        ...(q.projectId ? { projectId: q.projectId } : {}),
        ...(q.paymentStatus ? { paymentStatus: q.paymentStatus } : {}),
        ...(q.search ? { OR: [{ invoiceNumber: { contains: q.search, mode: 'insensitive' } }, { companyName: { contains: q.search, mode: 'insensitive' } }] } : {}),
      },
      orderBy: { invoiceDate: 'desc' },
      include: { project: { select: { id: true, code: true, name: true } } },
    });
  }

  getInvoice(id: string) {
    return this.prisma.invoice.findUniqueOrThrow({
      where: { id },
      include: { project: { select: { id: true, code: true, name: true } }, payments: { orderBy: { paymentDate: 'asc' } }, attachments: true },
    });
  }

  async createInvoice(dto: CreateInvoiceDto) {
    const project = await this.prisma.project.findUniqueOrThrow({ where: { id: dto.projectId }, include: { client: true } });
    const vatRate = dto.vatRate ?? Number((await this.settings.get()).vatRate);
    const totals = computeInvoiceTotals(dto.subtotal, vatRate);
    try {
      return await this.prisma.invoice.create({
        data: {
          ...dto,
          ...totals,
          companyName: dto.companyName ?? project.client.companyName,
          lpoNumber: dto.lpoNumber ?? project.lpoNumber,
          invoiceDate: new Date(dto.invoiceDate),
          sentDate: d(dto.sentDate),
          expectedPaymentDate: d(dto.expectedPaymentDate),
          followUpDate: d(dto.followUpDate),
        },
      });
    } catch (e) {
      if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002') throw new ConflictException('Invoice number already exists');
      throw e;
    }
  }

  async updateInvoice(id: string, dto: UpdateInvoiceDto) {
    const inv = await this.prisma.invoice.findUniqueOrThrow({ where: { id } });
    if (dto.projectId && dto.projectId !== inv.projectId) throw new BadRequestException('An invoice cannot be moved to another project');
    const subtotal = dto.subtotal ?? Number(inv.subtotal);
    const vatRate = dto.vatRate ?? Number(inv.vatRate);
    const totals = computeInvoiceTotals(subtotal, vatRate);
    if (totals.totalAmount + 0.005 < Number(inv.amountReceived)) throw new BadRequestException('Total cannot be less than the amount already received');
    return this.prisma.invoice.update({
      where: { id },
      data: {
        ...dto,
        ...totals,
        paymentStatus: paymentStatusFor(totals.totalAmount, Number(inv.amountReceived)),
        invoiceDate: d(dto.invoiceDate),
        sentDate: d(dto.sentDate),
        expectedPaymentDate: d(dto.expectedPaymentDate),
        followUpDate: d(dto.followUpDate),
      },
    });
  }

  async deleteInvoice(id: string) {
    const inv = await this.prisma.invoice.findUniqueOrThrow({ where: { id }, include: { _count: { select: { payments: true } } } });
    if (inv._count.payments > 0) throw new ConflictException('Delete the payments on this invoice first');
    await this.prisma.invoice.delete({ where: { id } });
    return { success: true };
  }

  async addPayment(invoiceId: string, dto: CreatePaymentDto) {
    return this.prisma.$transaction(async (tx) => {
      const inv = await tx.invoice.findUniqueOrThrow({ where: { id: invoiceId } });
      const received = Number(inv.amountReceived) + dto.amount;
      if (received > Number(inv.totalAmount) + 0.005) throw new BadRequestException('Payment exceeds the outstanding amount');
      await tx.payment.create({ data: { ...dto, paymentDate: new Date(dto.paymentDate), invoiceId } });
      return tx.invoice.update({
        where: { id: invoiceId },
        data: { amountReceived: received, paymentStatus: paymentStatusFor(Number(inv.totalAmount), received) },
        include: { payments: true },
      });
    });
  }

  async deletePayment(paymentId: string) {
    return this.prisma.$transaction(async (tx) => {
      const p = await tx.payment.delete({ where: { id: paymentId } });
      const inv = await tx.invoice.findUniqueOrThrow({ where: { id: p.invoiceId } });
      const received = Math.max(Number(inv.amountReceived) - Number(p.amount), 0);
      return tx.invoice.update({ where: { id: inv.id }, data: { amountReceived: received, paymentStatus: paymentStatusFor(Number(inv.totalAmount), received) } });
    });
  }

  listExpenses(projectId: string) {
    return this.prisma.expense.findMany({ where: { projectId }, orderBy: { expenseDate: 'desc' } });
  }
  async createExpense(projectId: string, dto: CreateExpenseDto) {
    await this.prisma.project.findUniqueOrThrow({ where: { id: projectId }, select: { id: true } });
    return this.prisma.expense.create({ data: { ...dto, expenseDate: new Date(dto.expenseDate), projectId } });
  }
  updateExpense(id: string, dto: UpdateExpenseDto) {
    return this.prisma.expense.update({ where: { id }, data: { ...dto, expenseDate: d(dto.expenseDate) } });
  }
  async deleteExpense(id: string) {
    await this.prisma.expense.delete({ where: { id } });
    return { success: true };
  }

  /** Company-wide accounts overview. */
  async overview() {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const [totals, outstanding, overdue, followUps] = await Promise.all([
      this.prisma.invoice.aggregate({ _sum: { totalAmount: true, amountReceived: true }, _count: true }),
      this.prisma.invoice.findMany({
        where: { paymentStatus: { not: PaymentStatus.RECEIVED } },
        orderBy: { expectedPaymentDate: 'asc' },
        include: { project: { select: { id: true, code: true, name: true } } },
      }),
      this.prisma.invoice.count({ where: { paymentStatus: { not: PaymentStatus.RECEIVED }, expectedPaymentDate: { lt: today } } }),
      this.prisma.invoice.findMany({
        where: { paymentStatus: { not: PaymentStatus.RECEIVED }, followUpDate: { lte: new Date(today.getTime() + 7 * 86_400_000) } },
        orderBy: { followUpDate: 'asc' },
        select: { id: true, invoiceNumber: true, companyName: true, followUpDate: true, totalAmount: true, amountReceived: true },
      }),
    ]);
    const invoiced = Number(totals._sum.totalAmount ?? 0);
    const received = Number(totals._sum.amountReceived ?? 0);
    return {
      invoiceCount: totals._count,
      totalInvoiced: invoiced,
      totalReceived: received,
      totalOutstanding: Math.round((invoiced - received) * 100) / 100,
      overdueCount: overdue,
      outstandingInvoices: outstanding.map((i) => ({ ...i, outstanding: Number(i.totalAmount) - Number(i.amountReceived) })),
      followUps,
    };
  }

  projectSummary(projectId: string) {
    return this.finance.projectSummary(projectId);
  }
}

const P = ParseUUIDPipe;

@ApiTags('accounts')
@ApiBearerAuth()
@Roles(...FINANCE_VIEW_ROLES)
@Controller()
export class AccountsController {
  constructor(private s: AccountsService) {}

  @Get('accounts/overview') overview() { return this.s.overview(); }
  @Get('invoices') listInvoices(@Query() q: InvoiceQueryDto) { return this.s.listInvoices(q); }
  @Get('invoices/:id') getInvoice(@Param('id', P) id: string) { return this.s.getInvoice(id); }
  @Roles(...FINANCE_WRITE_ROLES) @Post('invoices') createInvoice(@Body() dto: CreateInvoiceDto) { return this.s.createInvoice(dto); }
  @Roles(...FINANCE_WRITE_ROLES) @Patch('invoices/:id') updateInvoice(@Param('id', P) id: string, @Body() dto: UpdateInvoiceDto) { return this.s.updateInvoice(id, dto); }
  @Roles(...FINANCE_WRITE_ROLES) @Delete('invoices/:id') deleteInvoice(@Param('id', P) id: string) { return this.s.deleteInvoice(id); }
  @Roles(...FINANCE_WRITE_ROLES) @Post('invoices/:id/payments') addPayment(@Param('id', P) id: string, @Body() dto: CreatePaymentDto) { return this.s.addPayment(id, dto); }
  @Roles(...FINANCE_WRITE_ROLES) @Delete('payments/:id') deletePayment(@Param('id', P) id: string) { return this.s.deletePayment(id); }

  @Get('projects/:projectId/expenses') listExpenses(@Param('projectId', P) id: string) { return this.s.listExpenses(id); }
  @Roles(...FINANCE_WRITE_ROLES) @Post('projects/:projectId/expenses') createExpense(@Param('projectId', P) id: string, @Body() dto: CreateExpenseDto) { return this.s.createExpense(id, dto); }
  @Roles(...FINANCE_WRITE_ROLES) @Patch('expenses/:id') updateExpense(@Param('id', P) id: string, @Body() dto: UpdateExpenseDto) { return this.s.updateExpense(id, dto); }
  @Roles(...FINANCE_WRITE_ROLES) @Delete('expenses/:id') deleteExpense(@Param('id', P) id: string) { return this.s.deleteExpense(id); }
  @Get('projects/:projectId/finance') projectFinance(@Param('projectId', P) id: string) { return this.s.projectSummary(id); }
}

@Module({ controllers: [AccountsController], providers: [AccountsService, FinanceService], exports: [FinanceService] })
export class AccountsModule {}
