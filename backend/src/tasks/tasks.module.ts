import { BadRequestException, Body, Controller, Delete, ForbiddenException, Get, Injectable, Module, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags, PartialType } from '@nestjs/swagger';
import { NotificationType, Priority, Prisma, Role, TaskStatus } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsBoolean, IsDateString, IsEnum, IsInt, IsOptional, IsString, IsUUID, Max, Min, MinLength } from 'class-validator';
import { AuthUser, CurrentUser } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';
import { ProjectAccessService } from '../common/project-access.service';
import { NotificationsModule } from '../notifications/notifications.module';
import { NotificationsService } from '../notifications/notifications.service';

export class CreateTaskDto {
  @IsString() @MinLength(2) title!: string;
  @IsOptional() @IsString() description?: string;
  @IsOptional() @IsBoolean() isMilestone?: boolean;
  @IsOptional() @IsUUID() assigneeId?: string;
  @IsOptional() @IsEnum(Priority) priority?: Priority;
  @IsOptional() @IsDateString() startDate?: string;
  @IsOptional() @IsDateString() dueDate?: string;
}
export class UpdateTaskDto extends PartialType(CreateTaskDto) {
  @IsOptional() @IsEnum(TaskStatus) status?: TaskStatus;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(100) progress?: number;
}
export class MyTasksQuery {
  @IsOptional() @IsEnum(TaskStatus) status?: TaskStatus;
}

/** Keeps status and progress consistent with each other. */
export function normalizeTaskProgress(input: { status?: TaskStatus; progress?: number }, current: { status: TaskStatus; progress: number }) {
  let status = input.status ?? current.status;
  let progress = input.progress ?? current.progress;
  if (input.progress !== undefined && input.status === undefined) {
    status = progress >= 100 ? TaskStatus.COMPLETED : progress > 0 ? TaskStatus.IN_PROGRESS : TaskStatus.PENDING;
  }
  if (input.status === TaskStatus.COMPLETED) progress = 100;
  if (input.status === TaskStatus.PENDING && input.progress === undefined) progress = 0;
  if (status !== TaskStatus.COMPLETED && progress >= 100) progress = 99;
  return { status, progress };
}

@Injectable()
export class TasksService {
  constructor(private prisma: PrismaService, private access: ProjectAccessService, private notifications: NotificationsService) {}

  private dates<T extends Partial<CreateTaskDto>>(dto: T) {
    return {
      ...dto,
      startDate: dto.startDate ? new Date(dto.startDate) : undefined,
      dueDate: dto.dueDate ? new Date(dto.dueDate) : undefined,
    };
  }

  async list(user: AuthUser, projectId: string) {
    await this.access.assertAccess(user, projectId);
    return this.prisma.task.findMany({
      where: { projectId },
      orderBy: [{ isMilestone: 'desc' }, { dueDate: 'asc' }, { createdAt: 'asc' }],
      include: { assignee: { select: { id: true, name: true } } },
    });
  }

  myTasks(user: AuthUser, q: MyTasksQuery) {
    return this.prisma.task.findMany({
      where: { assigneeId: user.id, ...(q.status ? { status: q.status } : {}) },
      orderBy: [{ status: 'asc' }, { dueDate: 'asc' }],
      include: { project: { select: { id: true, name: true, code: true } } },
    });
  }

  async create(user: AuthUser, projectId: string, dto: CreateTaskDto) {
    await this.access.assertSiteWrite(user, projectId);
    await this.assertAssignee(projectId, dto.assigneeId);
    const task = await this.prisma.task.create({ data: { ...this.dates(dto), projectId } });
    if (task.assigneeId) await this.notifyAssignee(task.id, task.title, projectId, task.assigneeId);
    return task;
  }

  async update(user: AuthUser, taskId: string, dto: UpdateTaskDto) {
    const task = await this.prisma.task.findUniqueOrThrow({ where: { id: taskId } });
    await this.access.assertAccess(user, task.projectId);
    const isAssignee = task.assigneeId === user.id;
    let canManage = ProjectAccessService.isManagement(user);
    if (!canManage && user.role === Role.SUPERVISOR) {
      canManage = await this.access.assertSiteWrite(user, task.projectId).then(() => true, () => false);
    }
    if (!canManage) {
      if (!isAssignee) throw new ForbiddenException('You can only update tasks assigned to you');
      const extra = Object.keys(dto).filter((k) => (dto as any)[k] !== undefined && k !== 'status' && k !== 'progress');
      if (extra.length) throw new ForbiddenException('You can only update status and progress');
    }
    if (dto.assigneeId) await this.assertAssignee(task.projectId, dto.assigneeId);
    const { status, progress } = normalizeTaskProgress(dto, task);
    const data: Prisma.TaskUncheckedUpdateInput = {
      ...this.dates(dto),
      status,
      progress,
      completedAt: status === TaskStatus.COMPLETED ? task.completedAt ?? new Date() : null,
    };
    const updated = await this.prisma.task.update({ where: { id: taskId }, data });
    if (dto.assigneeId && dto.assigneeId !== task.assigneeId) await this.notifyAssignee(taskId, updated.title, task.projectId, dto.assigneeId);
    return updated;
  }

  async remove(user: AuthUser, taskId: string) {
    const task = await this.prisma.task.findUniqueOrThrow({ where: { id: taskId } });
    await this.access.assertSiteWrite(user, task.projectId);
    await this.prisma.task.delete({ where: { id: taskId } });
    return { success: true };
  }

  private async assertAssignee(projectId: string, userId?: string) {
    if (!userId) return;
    const project = await this.prisma.project.findUniqueOrThrow({ where: { id: projectId }, select: { supervisorId: true, members: { where: { userId }, select: { userId: true } } } });
    if (project.supervisorId !== userId && project.members.length === 0) {
      throw new BadRequestException('Assignee must be the supervisor or a member of this project');
    }
  }

  private notifyAssignee(taskId: string, title: string, projectId: string, userId: string) {
    return this.notifications.notifyUsers([userId], {
      type: NotificationType.TASK_ASSIGNED,
      title: 'Task assigned to you',
      body: `"${title}" has been assigned to you.`,
      projectId,
      dedupeKey: `task:${taskId}:${userId}`,
    });
  }
}

@ApiTags('tasks')
@ApiBearerAuth()
@Controller()
export class TasksController {
  constructor(private tasks: TasksService) {}
  @Get('tasks/mine') mine(@CurrentUser() u: AuthUser, @Query() q: MyTasksQuery) { return this.tasks.myTasks(u, q); }
  @Get('projects/:projectId/tasks') list(@CurrentUser() u: AuthUser, @Param('projectId', ParseUUIDPipe) id: string) { return this.tasks.list(u, id); }
  @Post('projects/:projectId/tasks') create(@CurrentUser() u: AuthUser, @Param('projectId', ParseUUIDPipe) id: string, @Body() dto: CreateTaskDto) { return this.tasks.create(u, id, dto); }
  @Patch('tasks/:id') update(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateTaskDto) { return this.tasks.update(u, id, dto); }
  @Delete('tasks/:id') remove(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.tasks.remove(u, id); }
}

@Module({ imports: [NotificationsModule], controllers: [TasksController], providers: [TasksService] })
export class TasksModule {}
