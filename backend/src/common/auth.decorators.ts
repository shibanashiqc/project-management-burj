import { createParamDecorator, ExecutionContext, SetMetadata } from '@nestjs/common';
import { Role } from '@prisma/client';

export interface AuthUser {
  id: string;
  email: string;
  role: Role;
  name: string;
}

export const ROLES_KEY = 'roles';
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);

export const IS_PUBLIC_KEY = 'isPublic';
export const Public = () => SetMetadata(IS_PUBLIC_KEY, true);

export const CurrentUser = createParamDecorator(
  (_data: unknown, ctx: ExecutionContext): AuthUser => ctx.switchToHttp().getRequest().user,
);

/** Roles that create, plan, assign and close projects. */
export const MANAGEMENT_ROLES: Role[] = [Role.ADMIN, Role.MANAGER];
/** Roles that create and edit invoices, payments and expenses. */
export const FINANCE_WRITE_ROLES: Role[] = [Role.ADMIN, Role.ACCOUNTS];
/** Roles that can see money: contract value, invoices, costs and profit. */
export const FINANCE_VIEW_ROLES: Role[] = [Role.ADMIN, Role.MANAGER, Role.ACCOUNTS];
/** Roles that record site execution data. */
export const SITE_ROLES: Role[] = [Role.ADMIN, Role.MANAGER, Role.SUPERVISOR];
/** Roles allowed to sign in to the apps. Employees are staff records only. */
export const LOGIN_ROLES: Role[] = [Role.ADMIN, Role.MANAGER, Role.SUPERVISOR, Role.ACCOUNTS];
