import { BadRequestException, ForbiddenException, Injectable } from '@nestjs/common';
import { AttachmentCategory, NotificationType, Prisma, ProjectStatus, Role, SnagStatus } from '@prisma/client';
import { FinanceService } from '../accounts/finance.service';
import { AuthUser } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';
import { NotificationsService } from '../notifications/notifications.service';
import { assertTransition, closeBlockers, nextProjectCode } from './project-workflow';
import { CreateProjectDto, ProjectQueryDto, ReviewProjectDto, StatusChangeDto, UpdateProjectDto } from './projects.dto';

const toDate = (v?: string | null) => (v ? new Date(v) : v === null ? null : undefined);
const COMMERCIAL_FIELDS = ['contractValue', 'advanceAmount', 'advancePaymentMode', 'retentionAmount'];

/** Removes contract and payment values for roles that must not see money. */
export function forRole<T extends Record<string, any>>(user: AuthUser, project: T): T {
  if (ProjectAccessService.seesFinance(user)) return project;
  const copy: Record<string, any> = { ...project };
  for (const k of COMMERCIAL_FIELDS) delete copy[k];
  return copy as T;
}

@Injectable()
export class ProjectsService {
  constructor(
    private prisma: PrismaService,
    private access: ProjectAccessService,
    private finance: FinanceService,
    private notifications: NotificationsService,
  ) {}

  private mapDates<T extends Record<string, any>>(dto: T) {
    const out: Record<string, any> = { ...dto };
    for (const k of ['lpoDate', 'advanceReceivedDate', 'startDate', 'expectedCompletionDate', 'retentionDueDate']) {
      if (k in out) out[k] = toDate(out[k]);
    }
    return out;
  }

  async list(user: AuthUser, q: ProjectQueryDto) {
    const where: Prisma.ProjectWhereInput = {
      AND: [
        this.access.visibleProjectsWhere(user),
        q.status ? { status: q.status } : { status: { not: ProjectStatus.ARCHIVED } },
        q.priority ? { priority: q.priority } : {},
        q.workCategory ? { workCategory: q.workCategory } : {},
        q.clientId ? { clientId: q.clientId } : {},
        q.search
          ? {
              OR: [
                { name: { contains: q.search, mode: 'insensitive' } },
                { code: { contains: q.search, mode: 'insensitive' } },
                { lpoNumber: { contains: q.search, mode: 'insensitive' } },
                { client: { companyName: { contains: q.search, mode: 'insensitive' } } },
              ],
            }
          : {},
      ],
    };
    const projects = await this.prisma.project.findMany({
      where,
      orderBy: [{ status: 'asc' }, { expectedCompletionDate: 'asc' }],
      include: {
        client: { select: { id: true, companyName: true } },
        supervisor: { select: { id: true, name: true } },
        tasks: { select: { status: true, progress: true } },
      },
    });
    return projects.map(({ tasks, ...p }) => forRole(user, { ...p, progress: this.progressOf(tasks) }));
  }

  progressOf(tasks: { progress: number }[]) {
    if (tasks.length === 0) return 0;
    return Math.round(tasks.reduce((s, t) => s + t.progress, 0) / tasks.length);
  }

  async get(user: AuthUser, id: string) {
    await this.access.assertAccess(user, id);
    const project = await this.prisma.project.findUniqueOrThrow({
      where: { id },
      include: {
        client: true,
        supervisor: { select: { id: true, name: true, phone: true, email: true } },
        approvedBy: { select: { id: true, name: true } },
        members: { include: { user: { select: { id: true, name: true, role: true, designation: true, phone: true } } } },
        tasks: { select: { status: true, progress: true } },
        _count: { select: { attachments: true, dailyReports: true, purchases: true, invoices: true } },
      },
    });
    const openSnags = await this.prisma.snagItem.count({ where: { projectId: id, status: SnagStatus.OPEN } });
    const hasCert = (await this.prisma.attachment.count({ where: { projectId: id, category: AttachmentCategory.COMPLETION_CERTIFICATE } })) > 0;
    const { tasks, ...rest } = project;
    const taskSummary = {
      total: tasks.length,
      pending: tasks.filter((t) => t.status === 'PENDING').length,
      inProgress: tasks.filter((t) => t.status === 'IN_PROGRESS').length,
      completed: tasks.filter((t) => t.status === 'COMPLETED').length,
    };
    const result: Record<string, unknown> = {
      ...rest,
      progress: this.progressOf(tasks),
      taskSummary,
      openSnags,
      hasCompletionCertificate: hasCert,
      closeBlockers: closeBlockers({ status: project.status, openSnags, hasCompletionCertificate: hasCert, completionVerified: project.completionVerified }),
    };
    return forRole(user, result);
  }

  async create(user: AuthUser, dto: CreateProjectDto) {
    const { memberIds = [], ...data } = dto;
    await this.assertAssignable(dto.supervisorId, memberIds);
    for (let attempt = 0; attempt < 5; attempt++) {
      const year = new Date().getFullYear();
      const last = await this.prisma.project.findFirst({ where: { code: { startsWith: `PRJ-${year}-` } }, orderBy: { code: 'desc' }, select: { code: true } });
      try {
        const project = await this.prisma.project.create({
          data: {
            ...(this.mapDates(data) as any),
            code: nextProjectCode(year, last?.code ?? null),
            members: { create: memberIds.map((userId) => ({ userId })) },
          },
        });
        await this.notifyAssigned(project.id, project.name, [...memberIds, ...(dto.supervisorId ? [dto.supervisorId] : [])]);
        return project;
      } catch (e) {
        if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002' && attempt < 4) continue;
        throw e;
      }
    }
    throw new BadRequestException('Could not allocate a project code');
  }

  async update(user: AuthUser, id: string, dto: UpdateProjectDto) {
    await this.access.assertSiteWrite(user, id);
    const { memberIds, ...data } = dto;
    if (!ProjectAccessService.isManagement(user)) {
      // Supervisors may only update execution fields.
      const allowed = ['materialsPending', 'executionRemarks'];
      const disallowed = Object.keys(dto).filter((k) => (dto as any)[k] !== undefined && !allowed.includes(k));
      if (disallowed.length) throw new ForbiddenException(`Supervisors cannot change: ${disallowed.join(', ')}`);
    }
    await this.assertAssignable(dto.supervisorId, memberIds ?? []);
    const before = await this.prisma.project.findUniqueOrThrow({ where: { id }, select: { supervisorId: true } });
    const project = await this.prisma.project.update({ where: { id }, data: this.mapDates(data) as any });
    if (memberIds) await this.setMembers(user, id, memberIds);
    if (dto.supervisorId && dto.supervisorId !== before.supervisorId) {
      await this.notifyAssigned(id, project.name, [dto.supervisorId]);
    }
    return forRole(user, project);
  }

  async setMembers(user: AuthUser, id: string, userIds: string[]) {
    if (!ProjectAccessService.isManagement(user)) throw new ForbiddenException();
    await this.assertAssignable(undefined, userIds);
    const existing = await this.prisma.projectMember.findMany({ where: { projectId: id }, select: { userId: true } });
    const existingIds = new Set(existing.map((m) => m.userId));
    await this.prisma.$transaction([
      this.prisma.projectMember.deleteMany({ where: { projectId: id, userId: { notIn: userIds } } }),
      this.prisma.projectMember.createMany({ data: userIds.map((userId) => ({ projectId: id, userId })), skipDuplicates: true }),
    ]);
    const project = await this.prisma.project.findUniqueOrThrow({ where: { id }, select: { name: true } });
    await this.notifyAssigned(id, project.name, userIds.filter((u) => !existingIds.has(u)));
    return this.prisma.projectMember.findMany({ where: { projectId: id }, include: { user: { select: { id: true, name: true, role: true } } } });
  }

  private async assertAssignable(supervisorId: string | undefined, memberIds: string[]) {
    if (supervisorId) {
      const sup = await this.prisma.user.findUnique({ where: { id: supervisorId } });
      if (!sup || !sup.active) throw new BadRequestException('Supervisor not found or inactive');
      if (sup.role === Role.EMPLOYEE || sup.role === Role.ACCOUNTS) throw new BadRequestException('Supervisor must be a Site Supervisor, Project Manager or Main Admin');
    }
    if (memberIds.length) {
      const count = await this.prisma.user.count({ where: { id: { in: memberIds }, active: true } });
      if (count !== new Set(memberIds).size) throw new BadRequestException('One or more employees were not found or are inactive');
    }
  }

  private async notifyAssigned(projectId: string, name: string, userIds: string[]) {
    await this.notifications.notifyUsers(userIds, {
      type: NotificationType.PROJECT_ASSIGNED,
      title: 'New project assignment',
      body: `You have been assigned to project "${name}".`,
      projectId,
      dedupeKey: `assigned:${projectId}`,
    });
  }

  async changeStatus(user: AuthUser, id: string, dto: StatusChangeDto) {
    const project = await this.access.assertSiteWrite(user, id);
    if (dto.status === ProjectStatus.CLOSED || dto.status === ProjectStatus.ARCHIVED) {
      throw new BadRequestException('Use the close or archive action for this status');
    }
    assertTransition(project.status, dto.status);
    const date = dto.date ? new Date(dto.date) : new Date();
    const data: Prisma.ProjectUpdateInput = { status: dto.status };
    if (dto.status === ProjectStatus.ONGOING && project.status === ProjectStatus.PLANNED) data.workStartDate = date;
    if (dto.status === ProjectStatus.COMPLETED) data.completionDate = date;
    if (dto.remarks) data.executionRemarks = dto.remarks;
    return forRole(user, await this.prisma.project.update({ where: { id }, data }));
  }

  async close(user: AuthUser, id: string, closingRemarks?: string) {
    const detail = (await this.get(user, id)) as any;
    if (detail.closeBlockers.length) {
      throw new BadRequestException({ message: 'Project cannot be closed yet', blockers: detail.closeBlockers });
    }
    return this.prisma.project.update({
      where: { id },
      data: { status: ProjectStatus.CLOSED, closedAt: new Date(), approvedById: user.id, closingRemarks },
    });
  }

  async review(user: AuthUser, id: string, dto: ReviewProjectDto) {
    const project = await this.access.assertAccess(user, id);
    if (project.status !== ProjectStatus.CLOSED && project.status !== ProjectStatus.ARCHIVED) {
      throw new BadRequestException('Reviews are recorded after the project is closed');
    }
    return this.prisma.project.update({ where: { id }, data: dto });
  }

  async archive(user: AuthUser, id: string) {
    const project = await this.access.assertAccess(user, id);
    assertTransition(project.status, ProjectStatus.ARCHIVED);
    return this.prisma.project.update({ where: { id }, data: { status: ProjectStatus.ARCHIVED, archivedAt: new Date() } });
  }

  /** Final report: everything needed for the Review step in one response. */
  async report(user: AuthUser, id: string) {
    const project = await this.get(user, id);
    const [tasks, dailyReports, snags] = await Promise.all([
      this.prisma.task.findMany({ where: { projectId: id }, include: { assignee: { select: { name: true } } }, orderBy: { dueDate: 'asc' } }),
      this.prisma.dailyReport.findMany({ where: { projectId: id }, select: { employeesWorked: true, workingHours: true } }),
      this.prisma.snagItem.findMany({ where: { projectId: id } }),
    ]);
    const manDays = dailyReports.reduce((s, r) => s + r.employeesWorked, 0);
    const manHours = dailyReports.reduce((s, r) => s + r.employeesWorked * Number(r.workingHours), 0);
    const p = project as any;
    const plannedDays = p.startDate && p.expectedCompletionDate ? Math.round((+new Date(p.expectedCompletionDate) - +new Date(p.startDate)) / 86_400_000) : null;
    const actualDays = p.workStartDate && p.completionDate ? Math.round((+new Date(p.completionDate) - +new Date(p.workStartDate)) / 86_400_000) : null;
    return {
      project,
      tasks,
      snags,
      labour: { reportDays: dailyReports.length, manDays, manHours },
      schedule: { plannedDays, actualDays, delayDays: plannedDays !== null && actualDays !== null ? actualDays - plannedDays : null },
      finance: ProjectAccessService.seesFinance(user) ? await this.finance.projectSummary(id) : undefined,
    };
  }
}
