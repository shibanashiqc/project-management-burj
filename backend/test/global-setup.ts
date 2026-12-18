import { PrismaClient } from '@prisma/client';
import { execSync } from 'child_process';

/** Recreates the disposable test database schema. Refuses to touch any database not named *_test. */
export default async function () {
  const url = process.env.TEST_DATABASE_URL ?? 'mysql://burj:burj@localhost:3306/burj_pm_test';
  const dbName = new URL(url).pathname.slice(1);
  if (!dbName.endsWith('_test')) throw new Error(`Refusing to reset non-test database "${dbName}"`);
  const prisma = new PrismaClient({ datasources: { db: { url } } });
  await prisma.$executeRawUnsafe(`DROP DATABASE IF EXISTS \`${dbName}\``);
  await prisma.$executeRawUnsafe(`CREATE DATABASE \`${dbName}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
  await prisma.$disconnect();
  execSync('npx prisma migrate deploy', { env: { ...process.env, DATABASE_URL: url }, stdio: 'ignore' });
}
