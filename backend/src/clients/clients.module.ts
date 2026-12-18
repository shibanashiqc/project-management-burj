import { Body, ConflictException, Controller, Delete, Get, Injectable, Module, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags, PartialType } from '@nestjs/swagger';
import { IsEmail, IsOptional, IsString, MinLength } from 'class-validator';
import { MANAGEMENT_ROLES, Roles } from '../common/auth.decorators';
import { PrismaService } from '../common/prisma.service';

export class CreateClientDto {
  @IsString() @MinLength(2) companyName!: string;
  @IsOptional() @IsString() address?: string;
  @IsOptional() @IsString() trn?: string;
  @IsOptional() @IsString() peppolId?: string;
  @IsOptional() @IsString() contactPerson?: string;
  @IsOptional() @IsString() contactNumber?: string;
  @IsOptional() @IsEmail() email?: string;
}
export class UpdateClientDto extends PartialType(CreateClientDto) {}

@Injectable()
export class ClientsService {
  constructor(private prisma: PrismaService) {}

  list(search?: string) {
    return this.prisma.client.findMany({
      where: search ? { companyName: { contains: search, mode: 'insensitive' } } : {},
      orderBy: { companyName: 'asc' },
      include: { _count: { select: { projects: true } } },
    });
  }
  get(id: string) {
    return this.prisma.client.findUniqueOrThrow({
      where: { id },
      include: { projects: { select: { id: true, code: true, name: true, status: true } } },
    });
  }
  create(dto: CreateClientDto) {
    return this.prisma.client.create({ data: dto });
  }
  update(id: string, dto: UpdateClientDto) {
    return this.prisma.client.update({ where: { id }, data: dto });
  }
  async remove(id: string) {
    const count = await this.prisma.project.count({ where: { clientId: id } });
    if (count > 0) throw new ConflictException('Client has projects and cannot be deleted');
    await this.prisma.client.delete({ where: { id } });
    return { success: true };
  }
}

@ApiTags('clients')
@ApiBearerAuth()
@Roles(...MANAGEMENT_ROLES)
@Controller('clients')
export class ClientsController {
  constructor(private clients: ClientsService) {}
  @Get() list(@Query('search') search?: string) { return this.clients.list(search); }
  @Get(':id') get(@Param('id', ParseUUIDPipe) id: string) { return this.clients.get(id); }
  @Post() create(@Body() dto: CreateClientDto) { return this.clients.create(dto); }
  @Patch(':id') update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateClientDto) { return this.clients.update(id, dto); }
  @Delete(':id') remove(@Param('id', ParseUUIDPipe) id: string) { return this.clients.remove(id); }
}

@Module({ controllers: [ClientsController], providers: [ClientsService] })
export class ClientsModule {}
