import { Injectable } from '@nestjs/common';
import { ExpenseCategory, PaymentStatus } from '@prisma/client';
import { PrismaService } from '../common/prisma.service';

const round2 = (n: number) => Math.round(n * 100) / 100;

/** VAT and total for an invoice subtotal. */
export function computeInvoiceTotals(subtotal: number, vatRate: number) {
  const vatAmount = round2((subtotal * vatRate) / 100);
  return { subtotal: round2(subtotal), vatRate, vatAmount, totalAmount: round2(subtotal + vatAmount) };
}

/** Payment status from what has been received against the invoice total. */
export function paymentStatusFor(total: number, received: number): PaymentStatus {
  if (received <= 0) return PaymentStatus.NOT_RECEIVED;
  if (received + 0.005 >= total) return PaymentStatus.RECEIVED;
  return PaymentStatus.PARTIAL;
}

export interface CostBreakdown {
  material: number;
  labour: number;
  transportation: number;
  equipmentRental: number;
  other: number;
}

/** Section G of the spec: expenses, invoiced, received, outstanding and profit. */
export function profitSummary(costs: CostBreakdown, invoiced: number, received: number) {
  const totalCost = round2(costs.material + costs.labour + costs.transportation + costs.equipmentRental + costs.other);
  return {
    costs: Object.fromEntries(Object.entries(costs).map(([k, v]) => [k, round2(v)])) as unknown as CostBreakdown,
    totalCost,
    totalInvoiced: round2(invoiced),
    totalPaymentReceived: round2(received),
    outstandingAmount: round2(Math.max(invoiced - received, 0)),
    actualProfit: round2(invoiced - totalCost),
    profitMargin: invoiced > 0 ? round2(((invoiced - totalCost) / invoiced) * 100) : 0,
  };
}

@Injectable()
export class FinanceService {
  constructor(private prisma: PrismaService) {}

  async projectSummary(projectId: string) {
    const [project, expenses, purchases, invoices] = await Promise.all([
      this.prisma.project.findUniqueOrThrow({ where: { id: projectId }, select: { advanceReceived: true, advanceAmount: true, contractValue: true } }),
      this.prisma.expense.groupBy({ by: ['category'], where: { projectId }, _sum: { amount: true } }),
      this.prisma.purchase.aggregate({ where: { projectId }, _sum: { amount: true } }),
      this.prisma.invoice.aggregate({ where: { projectId }, _sum: { totalAmount: true, amountReceived: true } }),
    ]);
    const sum = (c: ExpenseCategory) => Number(expenses.find((e) => e.category === c)?._sum.amount ?? 0);
    const costs: CostBreakdown = {
      material: sum(ExpenseCategory.MATERIAL) + Number(purchases._sum.amount ?? 0),
      labour: sum(ExpenseCategory.LABOUR),
      transportation: sum(ExpenseCategory.TRANSPORTATION),
      equipmentRental: sum(ExpenseCategory.EQUIPMENT_RENTAL),
      other: sum(ExpenseCategory.OTHER),
    };
    // The advance is shown for reference; it is expected to be recorded as a payment against the first invoice.
    const advance = project.advanceReceived ? Number(project.advanceAmount ?? 0) : 0;
    return {
      contractValue: project.contractValue ? Number(project.contractValue) : null,
      advanceReceived: advance,
      ...profitSummary(costs, Number(invoices._sum.totalAmount ?? 0), Number(invoices._sum.amountReceived ?? 0)),
    };
  }
}
