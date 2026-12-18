import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { NotificationSchedulerService } from '../src/notifications/notification-scheduler.service';
import { PushService } from '../src/notifications/push.service';
import { setupApp } from '../src/setup-app';

const PASSWORD = 'Passw0rd!';
const DAY = 86_400_000;

describe('Project management API (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  const tok: Record<string, string> = {};
  const ids: Record<string, string> = {};
  const api = () => request(app.getHttpServer());
  const as = (role: string) => ({ Authorization: `Bearer ${tok[role]}` });

  beforeAll(async () => {
    prisma = new PrismaClient();
    const hash = await bcrypt.hash(PASSWORD, 4);
    for (const [key, role] of [['admin', Role.ADMIN], ['pm', Role.MANAGER], ['sup', Role.SUPERVISOR], ['sup2', Role.SUPERVISOR], ['acc', Role.ACCOUNTS]] as const) {
      const u = await prisma.user.create({ data: { name: key, email: `${key}@test.local`, role, passwordHash: hash } });
      ids[key] = u.id;
    }
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = setupApp(moduleRef.createNestApplication());
    await app.init();
    for (const key of ['admin', 'pm', 'sup', 'sup2', 'acc']) {
      const res = await api().post('/api/auth/login').send({ email: `${key}@test.local`, password: PASSWORD }).expect(200);
      tok[key] = res.body.accessToken;
    }
  });

  afterAll(async () => {
    await app.close();
    await prisma.$disconnect();
  });

  describe('auth and users', () => {
    it('rejects bad credentials and missing tokens', async () => {
      await api().post('/api/auth/login').send({ email: 'admin@test.local', password: 'nope' }).expect(401);
      await api().get('/api/projects').expect(401);
      await api().get('/api/health').expect(200);
    });

    it('lets the Main Admin create an employee without a login', async () => {
      const res = await api().post('/api/users').set(as('admin')).send({ name: 'Worker A', role: 'EMPLOYEE', designation: 'Fabricator' }).expect(201);
      ids.worker = res.body.id;
      expect(res.body.passwordHash).toBeUndefined();
    });

    it('requires email and password for roles that sign in', async () => {
      await api().post('/api/users').set(as('admin')).send({ name: 'No Login PM', role: 'MANAGER' }).expect(400);
    });

    it('only the Main Admin manages users and settings', async () => {
      await api().post('/api/users').set(as('pm')).send({ name: 'X', role: 'EMPLOYEE' }).expect(403);
      await api().patch('/api/settings').set(as('pm')).send({ vatRate: 10 }).expect(403);
      const s = await api().patch('/api/settings').set(as('admin')).send({ currency: 'aed', vatRate: 5 }).expect(200);
      expect(s.body.currency).toBe('AED');
    });

    it('rejects unknown fields', async () => {
      await api().patch('/api/settings').set(as('admin')).send({ hacker: true }).expect(400);
    });
  });

  describe('full project lifecycle', () => {
    it('Project Manager creates a client and a project with assignments', async () => {
      const c = await api().post('/api/clients').set(as('pm')).send({ companyName: 'Acme LLC', trn: '100200300400500', peppolId: '0235:100200300400500' }).expect(201);
      ids.client = c.body.id;
      const p = await api().post('/api/projects').set(as('pm')).send({
        name: 'Parking Shade Fabrication', clientId: ids.client, objectives: 'Install 20 parking shades', lpoNumber: 'LPO-77',
        workCategory: 'FABRICATION', workSubCategory: 'PARKING SHADE', priority: 'HIGH', supervisorId: ids.sup, memberIds: [ids.worker],
        startDate: new Date(Date.now() + DAY).toISOString(), expectedCompletionDate: new Date(Date.now() + 10 * DAY).toISOString(), contractValue: 50000,
      }).expect(201);
      ids.project = p.body.id;
      expect(p.body.code).toMatch(/^PRJ-\d{4}-0001$/);
    });

    it('Supervisors and Accounts cannot create projects', async () => {
      await api().post('/api/projects').set(as('sup')).send({ name: 'x', clientId: ids.client }).expect(403);
      await api().post('/api/projects').set(as('acc')).send({ name: 'x', clientId: ids.client }).expect(403);
    });

    it('Employee role is not a valid supervisor', async () => {
      await api().post('/api/projects').set(as('pm')).send({ name: 'Bad', clientId: ids.client, supervisorId: ids.worker }).expect(400);
    });

    it('assigned supervisor sees the project without commercial values; others do not see it', async () => {
      const list = await api().get('/api/projects').set(as('sup')).expect(200);
      expect(list.body).toHaveLength(1);
      expect(list.body[0].contractValue).toBeUndefined();
      const detail = await api().get(`/api/projects/${ids.project}`).set(as('sup')).expect(200);
      expect(detail.body.contractValue).toBeUndefined();
      expect((await api().get('/api/projects').set(as('sup2')).expect(200)).body).toHaveLength(0);
      await api().get(`/api/projects/${ids.project}`).set(as('sup2')).expect(403);
      const accView = await api().get(`/api/projects/${ids.project}`).set(as('acc')).expect(200);
      expect(accView.body.contractValue).toBe(50000);
    });

    it('plans tasks and milestones and updates progress', async () => {
      const t = await api().post(`/api/projects/${ids.project}/tasks`).set(as('pm')).send({ title: 'Fabricate columns', assigneeId: ids.worker }).expect(201);
      ids.task = t.body.id;
      await api().post(`/api/projects/${ids.project}/tasks`).set(as('sup')).send({ title: 'Handover', isMilestone: true }).expect(201);
      await api().post(`/api/projects/${ids.project}/tasks`).set(as('pm')).send({ title: 'Bad', assigneeId: ids.sup2 }).expect(400);
      const u = await api().patch(`/api/tasks/${ids.task}`).set(as('sup')).send({ progress: 50 }).expect(200);
      expect(u.body.status).toBe('IN_PROGRESS');
    });

    it('starts work and records site execution', async () => {
      await api().post(`/api/projects/${ids.project}/status`).set(as('sup')).send({ status: 'COMPLETED' }).expect(400);
      const s = await api().post(`/api/projects/${ids.project}/status`).set(as('sup')).send({ status: 'ONGOING' });
      expect(s.status).toBe(200);
      expect(s.body.workStartDate).toBeTruthy();
      expect(s.body.contractValue).toBeUndefined();
      const r = await api().post(`/api/projects/${ids.project}/daily-reports`).set(as('sup')).send({ reportDate: '2026-12-01', workDone: 'Columns fabricated', employeesWorked: 6, workingHours: 9 }).expect(201);
      ids.report = r.body.id;
      await api().post(`/api/projects/${ids.project}/daily-reports`).set(as('sup')).send({ reportDate: '2026-12-01', workDone: 'dup', employeesWorked: 1, workingHours: 1 }).expect(409);
      const other = await api().post(`/api/projects/${ids.project}/daily-reports`).set(as('sup2')).send({ reportDate: '2026-12-02', workDone: 'Other work', employeesWorked: 1, workingHours: 1 });
      expect(other.status).toBe(403);
      await api().post(`/api/projects/${ids.project}/purchases`).set(as('sup')).send({ purchaseDate: '2026-12-01', item: 'Steel pipes', amount: 3000, delivered: false }).expect(201);
      const snag = await api().post(`/api/projects/${ids.project}/snags`).set(as('sup')).send({ description: 'Paint touch-up on column 3' }).expect(201);
      ids.snag = snag.body.id;
    });

    it('uploads photos with role rules', async () => {
      const png = Buffer.from('89504e470d0a1a0a0000000d49484452', 'hex');
      const up = await api().post(`/api/projects/${ids.project}/attachments`).set(as('sup')).field('category', 'BEFORE_PHOTO').field('dailyReportId', ids.report).attach('file', png, { filename: 'before.png', contentType: 'image/png' }).expect(201);
      const dl = await api().get(`/api/attachments/${up.body.id}/download`).set(as('sup')).buffer(true).parse((res, cb) => {
        const chunks: Buffer[] = [];
        res.on('data', (c: Buffer) => chunks.push(c));
        res.on('end', () => cb(null, Buffer.concat(chunks)));
      }).expect(200);
      expect(dl.headers['content-type']).toContain('image/png');
      expect(Buffer.compare(dl.body as Buffer, png)).toBe(0);
      await api().post(`/api/projects/${ids.project}/attachments`).set(as('sup')).field('category', 'INVOICE').attach('file', png, { filename: 'i.png', contentType: 'image/png' }).expect(403);
      await api().post(`/api/projects/${ids.project}/attachments`).set(as('sup')).field('category', 'PHOTO').attach('file', Buffer.from('x'), { filename: 'a.exe', contentType: 'application/x-msdownload' }).expect(400);
    });

    it('completes the work and blocks closing until requirements are met', async () => {
      await api().post(`/api/projects/${ids.project}/status`).set(as('sup')).send({ status: 'COMPLETED' }).expect(200);
      const blocked = await api().post(`/api/projects/${ids.project}/close`).set(as('pm')).send({}).expect(400);
      expect(blocked.body.blockers.length).toBe(3);
      await api().patch(`/api/snags/${ids.snag}`).set(as('sup')).send({ status: 'RESOLVED' }).expect(200);
      const pdf = Buffer.from('%PDF-1.4 test');
      await api().post(`/api/projects/${ids.project}/attachments`).set(as('sup')).field('category', 'COMPLETION_CERTIFICATE').attach('file', pdf, { filename: 'cert.pdf', contentType: 'application/pdf' }).expect(201);
      await api().patch(`/api/projects/${ids.project}`).set(as('sup')).send({ completionVerified: true }).expect(403);
      await api().patch(`/api/projects/${ids.project}`).set(as('pm')).send({ completionVerified: true }).expect(200);
    });

    it('Accounts raises an invoice with VAT from settings and records payments', async () => {
      await api().post('/api/invoices').set(as('pm')).send({ projectId: ids.project, invoiceNumber: 'INV-1', invoiceDate: '2026-12-05', subtotal: 10000 }).expect(403);
      await api().post('/api/invoices').set(as('sup')).send({ projectId: ids.project, invoiceNumber: 'INV-1', invoiceDate: '2026-12-05', subtotal: 10000 }).expect(403);
      const inv = await api().post('/api/invoices').set(as('acc')).send({
        projectId: ids.project, invoiceNumber: 'INV-1', invoiceDate: '2026-12-05', subtotal: 10000, sentByMail: true, sentWhatsApp: true,
        expectedPaymentDate: new Date(Date.now() - 2 * DAY).toISOString(),
      }).expect(201);
      ids.invoice = inv.body.id;
      expect(inv.body.totalAmount).toBe(10500);
      expect(inv.body.companyName).toBe('Acme LLC');
      expect(inv.body.lpoNumber).toBe('LPO-77');
      await api().post('/api/invoices').set(as('acc')).send({ projectId: ids.project, invoiceNumber: 'INV-1', invoiceDate: '2026-12-05', subtotal: 1 }).expect(409);
      const paid = await api().post(`/api/invoices/${ids.invoice}/payments`).set(as('acc')).send({ amount: 4000, paymentDate: '2026-12-05', mode: 'Cheque' }).expect(201);
      expect(paid.body.paymentStatus).toBe('PARTIAL');
      await api().post(`/api/invoices/${ids.invoice}/payments`).set(as('acc')).send({ amount: 999999, paymentDate: '2026-12-05' }).expect(400);
      await api().post(`/api/projects/${ids.project}/expenses`).set(as('acc')).send({ category: 'LABOUR', amount: 2000, expenseDate: '2026-12-03' }).expect(201);
      await api().get('/api/invoices').set(as('sup')).expect(403);
    });

    it('computes project profit and the accounts overview', async () => {
      const f = await api().get(`/api/projects/${ids.project}/finance`).set(as('pm')).expect(200);
      expect(f.body.costs.material).toBe(3000);
      expect(f.body.costs.labour).toBe(2000);
      expect(f.body.totalInvoiced).toBe(10500);
      expect(f.body.totalPaymentReceived).toBe(4000);
      expect(f.body.outstandingAmount).toBe(6500);
      expect(f.body.actualProfit).toBe(5500);
      const o = await api().get('/api/accounts/overview').set(as('acc')).expect(200);
      expect(o.body.totalOutstanding).toBe(6500);
      expect(o.body.overdueCount).toBe(1);
    });

    it('sends automatic notifications without duplicates', async () => {
      const scheduler = app.get(NotificationSchedulerService);
      // A second, active project with pending materials and a start date tomorrow.
      const p2 = await api().post('/api/projects').set(as('pm')).send({
        name: 'Chainlink Fencing', clientId: ids.client, workCategory: 'FENCING', supervisorId: ids.sup,
        startDate: new Date(Date.now() + DAY).toISOString(), expectedCompletionDate: new Date(Date.now() - DAY).toISOString(),
      }).expect(201);
      await api().patch(`/api/projects/${p2.body.id}`).set(as('sup')).send({ materialsPending: true }).expect(200);
      const first = await scheduler.runAll(new Date());
      expect(first).toBeGreaterThan(0);
      expect(await scheduler.runAll(new Date())).toBe(0);
      const accNotes = await api().get('/api/notifications').set(as('acc')).expect(200);
      expect(accNotes.body.map((n: any) => n.type)).toContain('PAYMENT_OVERDUE');
      const supNotes = await api().get('/api/notifications').set(as('sup')).expect(200);
      expect(supNotes.body.map((n: any) => n.type)).toContain('PROJECT_ASSIGNED');
      expect(supNotes.body.map((n: any) => n.type)).toEqual(expect.arrayContaining(['MATERIALS_PENDING', 'PROJECT_STARTING_SOON', 'PROJECT_OVERDUE']));
      expect(supNotes.body.map((n: any) => n.type)).not.toContain('PAYMENT_OVERDUE');
      await api().post('/api/notifications/read-all').set(as('sup')).expect(200);
      expect((await api().get('/api/notifications/unread-count').set(as('sup')).expect(200)).body.count).toBe(0);
    });

    it('closes, reviews and archives the project', async () => {
      const closed = await api().post(`/api/projects/${ids.project}/close`).set(as('pm')).send({ closingRemarks: 'All good' }).expect(200);
      expect(closed.body.status).toBe('CLOSED');
      expect(closed.body.approvedById).toBe(ids.pm);
      await api().post(`/api/projects/${ids.project}/review`).set(as('pm')).send({ finalReport: 'Delivered on time', improvements: 'Order steel earlier' }).expect(200);
      const report = await api().get(`/api/projects/${ids.project}/report`).set(as('pm')).expect(200);
      expect(report.body.labour.manDays).toBe(6);
      expect(report.body.labour.manHours).toBe(54);
      expect(report.body.finance.actualProfit).toBe(5500);
      const supReport = await api().get(`/api/projects/${ids.project}/report`).set(as('sup')).expect(200);
      expect(supReport.body.finance).toBeUndefined();
      await api().post(`/api/projects/${ids.project}/archive`).set(as('pm')).expect(200);
      expect((await api().get('/api/projects').set(as('pm')).expect(200)).body.map((p: any) => p.id)).not.toContain(ids.project);
      expect((await api().get('/api/projects?status=ARCHIVED').set(as('pm')).expect(200)).body).toHaveLength(1);
    });

    it('dashboard reflects role', async () => {
      const admin = await api().get('/api/dashboard').set(as('admin')).expect(200);
      expect(admin.body.finance.totalInvoiced).toBe(10500);
      expect(admin.body.trend).toHaveLength(6);
      const thisMonth = admin.body.trend[5];
      expect(thisMonth.received).toBe(4000);
      const sup = await api().get('/api/dashboard').set(as('sup')).expect(200);
      expect(sup.body.finance).toBeUndefined();
    });
  });

  describe('notice board', () => {
    const pushed: { userIds: string[]; title: string; data?: Record<string, string> }[] = [];

    beforeAll(() => {
      const push = app.get(PushService);
      jest.spyOn(push, 'sendToUsers').mockImplementation(async (userIds, msg) => {
        pushed.push({ userIds, title: msg.title, data: msg.data });
        return userIds.length;
      });
    });

    it('only the Main Admin posts notices', async () => {
      await api().post('/api/notices').set(as('pm')).send({ title: 'Hi', body: 'x' }).expect(403);
      await api().post('/api/notices').set(as('admin')).send({ title: 'Bad', body: 'x', audience: ['EMPLOYEE'] }).expect(400);
      await api().post('/api/notices').set(as('admin')).send({ title: 'Old', body: 'x', expiresAt: new Date(Date.now() - DAY).toISOString() }).expect(400);
    });

    it('sends a notice to everyone instantly, with an alert and a push', async () => {
      pushed.length = 0;
      const res = await api().post('/api/notices').set(as('admin')).send({
        title: 'Office closed on National Day', body: 'The office and all sites are closed on 2 and 3 December.', category: 'HOLIDAY', pinned: true,
      }).expect(201);
      ids.notice = res.body.id;
      expect(res.body.sentTo).toBe(4); // pm, sup, sup2, acc
      expect(pushed).toHaveLength(1);
      expect(pushed[0].userIds.sort()).toEqual([ids.pm, ids.sup, ids.sup2, ids.acc].sort());
      expect(pushed[0].title).toBe('Holiday notice: Office closed on National Day');
      expect(pushed[0].data).toMatchObject({ type: 'NOTICE', noticeId: ids.notice });

      const supAlerts = await api().get('/api/notifications?unread=true').set(as('sup')).expect(200);
      expect(supAlerts.body.find((n: any) => n.noticeId === ids.notice)).toBeTruthy();
      expect((await api().get('/api/notices/unread-count').set(as('sup')).expect(200)).body.count).toBe(1);
    });

    it('targets roles and hides notices from everyone else', async () => {
      const res = await api().post('/api/notices').set(as('admin')).send({ title: 'Supervisors: leave plan', body: 'Send leave requests by Friday.', category: 'LEAVE', audience: ['SUPERVISOR'] }).expect(201);
      ids.supNotice = res.body.id;
      expect(res.body.sentTo).toBe(2);
      const acc = await api().get('/api/notices').set(as('acc')).expect(200);
      expect(acc.body.map((n: any) => n.id)).toEqual([ids.notice]);
      await api().get(`/api/notices/${ids.supNotice}`).set(as('acc')).expect(404);
      const sup = await api().get('/api/notices').set(as('sup')).expect(200);
      expect(sup.body[0].id).toBe(ids.notice); // pinned first
      expect(sup.body.map((n: any) => n.id)).toContain(ids.supNotice);
    });

    it('tracks who has read a notice', async () => {
      await api().post(`/api/notices/${ids.notice}/read`).set(as('sup')).expect(200);
      expect((await api().get('/api/notices/unread-count').set(as('sup')).expect(200)).body.count).toBe(1);
      const alerts = await api().get('/api/notifications').set(as('sup')).expect(200);
      expect(alerts.body.find((n: any) => n.noticeId === ids.notice).read).toBe(true);
      const readers = await api().get(`/api/notices/${ids.notice}/readers`).set(as('admin')).expect(200);
      expect(readers.body).toMatchObject({ total: 4, read: 1 });
      expect(readers.body.people[0]).toMatchObject({ userId: ids.sup });
      await api().get(`/api/notices/${ids.notice}/readers`).set(as('pm')).expect(403);
      const list = await api().get('/api/notices').set(as('admin')).expect(200);
      expect(list.body.find((n: any) => n.id === ids.notice).readCount).toBe(1);
    });

    it('edits, expires and deletes notices', async () => {
      await api().patch(`/api/notices/${ids.supNotice}`).set(as('pm')).send({ pinned: true }).expect(403);
      const edited = await api().patch(`/api/notices/${ids.supNotice}`).set(as('admin')).send({ title: 'Supervisors: leave plan (updated)' }).expect(200);
      expect(edited.body.title).toBe('Supervisors: leave plan (updated)');
      await prisma.notice.update({ where: { id: ids.supNotice }, data: { expiresAt: new Date(Date.now() - 1000) } });
      expect((await api().get('/api/notices').set(as('sup')).expect(200)).body.map((n: any) => n.id)).not.toContain(ids.supNotice);
      const all = await api().get('/api/notices?includeExpired=true').set(as('admin')).expect(200);
      expect(all.body.find((n: any) => n.id === ids.supNotice).expired).toBe(true);
      await api().delete(`/api/notices/${ids.supNotice}`).set(as('admin')).expect(200);
      await api().get(`/api/notices/${ids.supNotice}`).set(as('admin')).expect(404);
    });

    it('registers devices for push and moves a token to the latest user', async () => {
      const token = 'fcm-token-' + 'x'.repeat(40);
      await api().post('/api/devices').set(as('sup')).send({ token, platform: 'android' }).expect(200);
      await api().post('/api/devices').set(as('acc')).send({ token, platform: 'android' }).expect(200);
      expect((await prisma.deviceToken.findUnique({ where: { token } }))?.userId).toBe(ids.acc);
      await api().post('/api/devices').set(as('acc')).send({ token, platform: 'blackberry' }).expect(400);
      expect((await api().get('/api/devices/push-status').set(as('acc')).expect(200)).body.enabled).toBe(false);
      await api().post('/api/devices/unregister').set(as('acc')).send({ token }).expect(200);
      expect(await prisma.deviceToken.count()).toBe(0);
    });
  });

  it('runs the daily checks from a cron job only with the cron key', async () => {
    await api().post('/api/notifications/cron').expect(403);
    await api().post('/api/notifications/cron').set('X-Cron-Key', 'wrong-key-here').expect(403);
    const res = await api().post('/api/notifications/cron').set('X-Cron-Key', 'test-cron-key').expect(200);
    expect(typeof res.body.created).toBe('number');
  });

  it('searches case-insensitively', async () => {
    const lower = await api().get('/api/clients?search=acme').set(as('admin')).expect(200);
    const upper = await api().get('/api/clients?search=ACME').set(as('admin')).expect(200);
    expect(JSON.stringify(lower.body)).toEqual(JSON.stringify(upper.body));
    expect(JSON.stringify(lower.body)).toContain('Acme LLC');
  });

  it('deactivated users can no longer use their token', async () => {
    await api().delete(`/api/users/${ids.sup2}`).set(as('admin')).expect(200);
    await api().get('/api/projects').set(as('sup2')).expect(401);
  });
});
