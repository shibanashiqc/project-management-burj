import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma, Role } from '@prisma/client';
import { AuthUser } from './auth.decorators';
import { PrismaService } from './prisma.service';

@Injectable()
export class ProjectAccessService {
  constructor(private prisma: PrismaService) {}

  /** Admin and Project Manager: may change any project. */
  static isManagement(user: AuthUser) {
    return user.role === Role.ADMIN || user.role === Role.MANAGER;
  }

  /** Admin, Project Manager and Accounts see every project. */
  static seesAllProjects(user: AuthUser) {
    return ProjectAccessService.isManagement(user) || user.role === Role.ACCOUNTS;
  }

  static seesFinance(user: AuthUser) {
    return ProjectAccessService.seesAllProjects(user);
  }

  /** Prisma filter limiting projects to the ones the user may see. */
  visibleProjectsWhere(user: AuthUser): Prisma.ProjectWhereInput {
    if (ProjectAccessService.seesAllProjects(user)) return {};
    return { OR: [{ supervisorId: user.id }, { members: { some: { userId: user.id } } }] };
  }

  /** Throws if the project does not exist or the user cannot access it. */
  async assertAccess(user: AuthUser, projectId: string) {
    const project = await this.prisma.project.findUnique({
      where: { id: projectId },
      select: { id: true, supervisorId: true, status: true, members: { where: { userId: user.id }, select: { userId: true } } },
    });
    if (!project) throw new NotFoundException('Project not found');
    if (ProjectAccessService.seesAllProjects(user)) return project;
    if (project.supervisorId === user.id || project.members.length > 0) return project;
    throw new ForbiddenException('You are not assigned to this project');
  }

  /** Supervisors may only write to projects they supervise. */
  async assertSiteWrite(user: AuthUser, projectId: string) {
    const project = await this.assertAccess(user, projectId);
    if (ProjectAccessService.isManagement(user)) return project;
    if (user.role === Role.SUPERVISOR && project.supervisorId === user.id) return project;
    throw new ForbiddenException('Only the project supervisor or a project manager can do this');
  }
}
