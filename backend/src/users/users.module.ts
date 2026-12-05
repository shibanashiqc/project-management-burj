import { BadRequestException, Body, ConflictException, Controller, Delete, Get, Injectable, Module, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags, PartialType } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { IsBoolean, IsEmail, IsEnum, IsOptional, IsString, MinLength } from 'class-validator';
import { hashPassword, publicUser } from '../auth/auth.service';
import { LOGIN_ROLES, MANAGEMENT_ROLES, Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';

export class CreateUserDto {
  @IsString() @MinLength(2) name!: string;
  /** Required for roles that sign in; optional for employees. */
  @IsOptional() @IsEmail() email?: string;
  @IsOptional() @IsString() phone?: string;
  @IsOptional() @IsString() designation?: string;
  @IsEnum(Role) role!: Role;
  /** Required for roles that sign in; employees have no password. */
  @IsOptional() @IsString() @MinLength(8) password?: string;
}

export class UpdateUserDto extends PartialType(CreateUserDto) {
  @IsOptional() @IsBoolean() active?: boolean;
}

@Injectable()
export class UsersService {
  constructor(private prisma: PrismaService) {}

  async list(role?: Role, search?: string, includeInactive = false) {
    const users = await this.prisma.user.findMany({
      where: {
        ...(role ? { role } : {}),
        ...(search ? { OR: [{ name: { contains: search, mode: 'insensitive' } }, { email: { contains: search, mode: 'insensitive' } }] } : {}),
        active: includeInactive ? undefined : true,
      },
      orderBy: { name: 'asc' },
    });
    return users.map(publicUser);
  }

  async get(id: string) {
    return publicUser(await this.prisma.user.findUniqueOrThrow({ where: { id } }));
  }

  private async assertEmailFree(email: string, exceptId?: string) {
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing && existing.id !== exceptId) throw new ConflictException('Email already in use');
  }

  async create(dto: CreateUserDto) {
    const email = dto.email?.toLowerCase().trim() || null;
    if (LOGIN_ROLES.includes(dto.role) && (!email || !dto.password)) {
      throw new BadRequestException('Email and password are required for users who sign in');
    }
    if (email) await this.assertEmailFree(email);
    const { password, ...rest } = dto;
    const user = await this.prisma.user.create({
      data: { ...rest, email, passwordHash: password ? await hashPassword(password) : null },
    });
    return publicUser(user);
  }

  async update(id: string, dto: UpdateUserDto) {
    const current = await this.prisma.user.findUniqueOrThrow({ where: { id } });
    const { password, email, ...rest } = dto;
    const data: Record<string, unknown> = { ...rest };
    if (email !== undefined) {
      data.email = email ? email.toLowerCase().trim() : null;
      if (data.email) await this.assertEmailFree(data.email as string, id);
    }
    if (password) data.passwordHash = await hashPassword(password);
    const role = dto.role ?? current.role;
    const finalEmail = data.email !== undefined ? data.email : current.email;
    const hasPassword = Boolean(password || current.passwordHash);
    if (LOGIN_ROLES.includes(role) && (!finalEmail || !hasPassword)) {
      throw new BadRequestException('Email and password are required for users who sign in');
    }
    return publicUser(await this.prisma.user.update({ where: { id }, data }));
  }

  /** Users are deactivated, never deleted, so project history stays intact. */
  async deactivate(id: string) {
    return publicUser(await this.prisma.user.update({ where: { id }, data: { active: false } }));
  }
}

@ApiTags('users')
@ApiBearerAuth()
@Controller('users')
export class UsersController {
  constructor(private users: UsersService) {}

  @Roles(...MANAGEMENT_ROLES)
  @Get()
  list(@Query('role') role?: Role, @Query('search') search?: string, @Query('includeInactive') includeInactive?: string) {
    return this.users.list(role, search, includeInactive === 'true');
  }

  @Roles(...MANAGEMENT_ROLES)
  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.users.get(id);
  }

  @Roles(Role.ADMIN)
  @Post()
  create(@Body() dto: CreateUserDto) {
    return this.users.create(dto);
  }

  @Roles(Role.ADMIN)
  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateUserDto) {
    return this.users.update(id, dto);
  }

  @Roles(Role.ADMIN)
  @Delete(':id')
  deactivate(@Param('id', ParseUUIDPipe) id: string) {
    return this.users.deactivate(id);
  }
}

@Module({ controllers: [UsersController], providers: [UsersService], exports: [UsersService] })
export class UsersModule {}
