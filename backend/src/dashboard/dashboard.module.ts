import { Controller, Get, Injectable, Module } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { PaymentStatus, ProjectStatus, TaskStatus } from '@prisma/client';
import { AuthUser, CurrentUser, Public } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';

const round2 = (n: number) => Math.round(n * 100) / 100;

/** The last [count] calendar months (UTC), oldest first, ending with the month of [today]. */
export function lastMonths(count: number, today: Date) {
  const out: { key: string; start: Date; end: Date }[] = [];
  for (let i = count - 1; i >= 0; i--) {
    const start = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() - i, 1));
    const end = new Date(Date.UTC(start.getUTCFullYear(), start.getUTCMonth() + 1, 1));
    out.push({ key: start.toISOString().slice(0, 7), start, end });
  }
  return out;
}

@Injectable()
export class DashboardService {
  constructor(private prisma: PrismaService, private access: ProjectAccessService) {}

  async summary(user: AuthUser) {
    const visible = this.access.visibleProjectsWhere(user);
    const today = new Date();
    today.setUTCHours(0, 0, 0, 0);
    const in7 = new Date(today.getTime() + 7 * 86_400_000);
    const active = { in: [ProjectStatus.PLANNED, ProjectStatus.ONGOING, ProjectStatus.ON_HOLD] };

    const [byStatus, tasksByStatus, overdue, upcoming, recentReports] = await Promise.all([
      this.prisma.project.groupBy({ by: ['status'], where: visible, _count: true }),
      this.prisma.task.groupBy({ by: ['status'], where: { project: { ...visible, status: { not: ProjectStatus.ARCHIVED } } }, _count: true }),
      this.prisma.project.findMany({
        where: { AND: [visible, { status: active, expectedCompletionDate: { lt: today } }] },
        select: { id: true, code: true, name: true, expectedCompletionDate: true, priority: true, supervisor: { select: { name: true } } },
        orderBy: { expectedCompletionDate: 'asc' },
        take: 10,
      }),
      this.prisma.project.findMany({
        where: { AND: [visible, { status: active, expectedCompletionDate: { gte: today, lte: in7 } }] },
        select: { id: true, code: true, name: true, expectedCompletionDate: true, priority: true },
        orderBy: { expectedCompletionDate: 'asc' },
        take: 10,
      }),
      this.prisma.dailyReport.findMany({
        where: { project: visible },
        orderBy: { createdAt: 'desc' },
        take: 5,
        select: { id: true, reportDate: true, workDone: true, employeesWorked: true, project: { select: { id: true, code: true, name: true } }, author: { select: { name: true } } },
      }),
    ]);

    const projects = Object.fromEntries(Object.values(ProjectStatus).map((s) => [s, 0])) as Record<ProjectStatus, number>;
    byStatus.forEach((r) => (projects[r.status] = r._count));
    const tasks = Object.fromEntries(Object.values(TaskStatus).map((s) => [s, 0])) as Record<TaskStatus, number>;
    tasksByStatus.forEach((r) => (tasks[r.status] = r._count));

    // Six-month trend: projects completed per month, and money invoiced/received for finance roles.
    const months = lastMonths(6, today);
    const since = months[0].start;
    const completedRows = await this.prisma.project.findMany({
      where: { AND: [visible, { completionDate: { gte: since } }] },
      select: { completionDate: true },
    });
    const trend = months.map((m) => ({
      month: m.key,
      completedProjects: completedRows.filter((p) => p.completionDate! >= m.start && p.completionDate! < m.end).length,
      invoiced: 0,
      received: 0,
    }));

    let finance: Record<string, number> | undefined;
    if (ProjectAccessService.seesFinance(user)) {
      const [invRows, payRows] = await Promise.all([
        this.prisma.invoice.findMany({ where: { invoiceDate: { gte: since } }, select: { invoiceDate: true, totalAmount: true } }),
        this.prisma.payment.findMany({ where: { paymentDate: { gte: since } }, select: { paymentDate: true, amount: true } }),
      ]);
      months.forEach((m, i) => {
        trend[i].invoiced = round2(invRows.filter((r) => r.invoiceDate >= m.start && r.invoiceDate < m.end).reduce((s, r) => s + Number(r.totalAmount), 0));
        trend[i].received = round2(payRows.filter((r) => r.paymentDate >= m.start && r.paymentDate < m.end).reduce((s, r) => s + Number(r.amount), 0));
      });
      const [inv, overdueInv] = await Promise.all([
        this.prisma.invoice.aggregate({ _sum: { totalAmount: true, amountReceived: true } }),
        this.prisma.invoice.count({ where: { paymentStatus: { not: PaymentStatus.RECEIVED }, expectedPaymentDate: { lt: today } } }),
      ]);
      const invoiced = Number(inv._sum.totalAmount ?? 0);
      const received = Number(inv._sum.amountReceived ?? 0);
      finance = { totalInvoiced: invoiced, totalReceived: received, totalOutstanding: Math.round((invoiced - received) * 100) / 100, overdueInvoices: overdueInv };
    }

    return {
      projects,
      work: { pending: projects.PLANNED, ongoing: projects.ONGOING + projects.ON_HOLD, completed: projects.COMPLETED + projects.CLOSED },
      tasks,
      overdueProjects: overdue,
      upcomingDeadlines: upcoming,
      recentReports,
      finance,
      trend,
    };
  }
}

@ApiTags('dashboard')
@ApiBearerAuth()
@Controller()
export class DashboardController {
  constructor(private s: DashboardService) {}
  @Get('dashboard') summary(@CurrentUser() u: AuthUser) { return this.s.summary(u); }
  @Public() @Get('health') health() { return { status: 'ok', time: new Date().toISOString() }; }
}

@Module({ controllers: [DashboardController], providers: [DashboardService] })
export class DashboardModule {}
