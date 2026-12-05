import { Controller, Get, Injectable, Module } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { PaymentStatus, ProjectStatus, TaskStatus } from '@prisma/client';
import { AuthUser, CurrentUser, Public } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';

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

    let finance: Record<string, number> | undefined;
    if (ProjectAccessService.seesFinance(user)) {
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
