/**
 * Seeds the Main Admin account and default settings.
 * Set SEED_DEMO=true to also create demo users, a client and a project.
 */
import 'dotenv/config';
import { PrismaClient, Role, WorkCategory, Priority } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  const email = (process.env.ADMIN_EMAIL ?? 'admin@example.com').toLowerCase();
  const password = process.env.ADMIN_PASSWORD;
  if (!password || password.length < 8) throw new Error('Set ADMIN_PASSWORD (at least 8 characters) before seeding');

  await prisma.setting.upsert({ where: { id: 1 }, update: {}, create: { id: 1 } });
  await prisma.user.upsert({
    where: { email },
    update: {},
    create: { name: 'Main Admin', email, role: Role.ADMIN, passwordHash: await bcrypt.hash(password, 10) },
  });
  console.log(`Main Admin ready: ${email}`);

  if (process.env.SEED_DEMO !== 'true') return;
  const hash = await bcrypt.hash(password, 10);
  const mk = (name: string, mail: string, role: Role, designation: string) =>
    prisma.user.upsert({ where: { email: mail }, update: {}, create: { name, email: mail, role, designation, passwordHash: hash } });
  const pm = await mk('Project Manager', 'pm@example.com', Role.MANAGER, 'Project Manager');
  const sup = await mk('Site Supervisor', 'supervisor@example.com', Role.SUPERVISOR, 'Supervisor');
  await mk('Accounts', 'accounts@example.com', Role.ACCOUNTS, 'Accountant');
  const workers = await Promise.all(
    ['Worker One', 'Worker Two', 'Worker Three'].map((n) =>
      prisma.user.create({ data: { name: n, role: Role.EMPLOYEE, designation: 'Technician' } }),
    ),
  );
  const client = await prisma.client.create({
    data: { companyName: 'Demo Contracting LLC', address: 'Dubai, UAE', trn: '100000000000003', contactPerson: 'Ahmed', contactNumber: '+971500000000', email: 'client@example.com' },
  });
  const start = new Date();
  await prisma.project.create({
    data: {
      code: `PRJ-${start.getFullYear()}-0001`,
      name: 'GRP Water Tank Installation',
      clientId: client.id,
      objectives: 'Supply and install 2 x 20,000 L GRP tanks',
      lpoNumber: 'LPO-1001',
      location: 'Al Quoz, Dubai',
      workCategory: WorkCategory.GRP_PRODUCTS,
      workSubCategory: 'GRP TANKS',
      priority: Priority.HIGH,
      supervisorId: sup.id,
      startDate: start,
      expectedCompletionDate: new Date(start.getTime() + 14 * 86_400_000),
      contractValue: 85000,
      members: { create: workers.map((w) => ({ userId: w.id })) },
      tasks: {
        create: [
          { title: 'Site survey', isMilestone: true, assigneeId: sup.id },
          { title: 'Base preparation', assigneeId: workers[0].id },
          { title: 'Tank assembly', assigneeId: workers[1].id },
          { title: 'Leak test and handover', isMilestone: true, assigneeId: sup.id },
        ],
      },
    },
  });
  console.log(`Demo data created (manager: ${pm.email})`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
