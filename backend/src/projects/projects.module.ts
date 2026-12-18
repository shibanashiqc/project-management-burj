import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Patch, Post, Put, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AccountsModule } from '../accounts/accounts.module';
import { AuthUser, CurrentUser, MANAGEMENT_ROLES, Roles, SITE_ROLES } from '../common/auth.decorators';
import { NotificationsModule } from '../notifications/notifications.module';
import { CloseProjectDto, CreateProjectDto, ProjectQueryDto, ReviewProjectDto, SetMembersDto, StatusChangeDto, UpdateProjectDto } from './projects.dto';
import { ProjectsService } from './projects.service';

@ApiTags('projects')
@ApiBearerAuth()
@Controller('projects')
export class ProjectsController {
  constructor(private projects: ProjectsService) {}

  @Get() list(@CurrentUser() u: AuthUser, @Query() q: ProjectQueryDto) { return this.projects.list(u, q); }
  @Get(':id') get(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.projects.get(u, id); }
  @Get(':id/report') report(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.projects.report(u, id); }

  @Roles(...MANAGEMENT_ROLES)
  @Post() create(@CurrentUser() u: AuthUser, @Body() dto: CreateProjectDto) { return this.projects.create(u, dto); }

  @Roles(...SITE_ROLES)
  @Patch(':id') update(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateProjectDto) { return this.projects.update(u, id, dto); }

  @Roles(...MANAGEMENT_ROLES)
  @Put(':id/members') setMembers(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: SetMembersDto) { return this.projects.setMembers(u, id, dto.userIds); }

  @Roles(...SITE_ROLES)
  @Post(':id/status') @HttpCode(200)
  status(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: StatusChangeDto) { return this.projects.changeStatus(u, id, dto); }

  @Roles(...MANAGEMENT_ROLES)
  @Post(':id/close') @HttpCode(200)
  close(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: CloseProjectDto) { return this.projects.close(u, id, dto.closingRemarks); }

  @Roles(...MANAGEMENT_ROLES)
  @Post(':id/review') @HttpCode(200)
  review(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ReviewProjectDto) { return this.projects.review(u, id, dto); }

  @Roles(...MANAGEMENT_ROLES)
  @Post(':id/archive') @HttpCode(200)
  archive(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) { return this.projects.archive(u, id); }
}

@Module({ imports: [AccountsModule, NotificationsModule], controllers: [ProjectsController], providers: [ProjectsService], exports: [ProjectsService] })
export class ProjectsModule {}
