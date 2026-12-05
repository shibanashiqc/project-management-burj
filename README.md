# Burj Project Manager

Project management system for contracting work (GRP products, fabrication, fencing):
clients, projects, planning, site execution, accounts, profit and automatic alerts.

| Part | Tech | Folder |
| --- | --- | --- |
| API | Node.js, NestJS, TypeScript, PostgreSQL (Prisma) | `backend/` |
| Android and Windows apps | Flutter (one codebase) | `app/` |

## Login roles

| Role | Can do |
| --- | --- |
| **Main Admin** | Everything, plus users and company settings (currency, VAT %, alert timings). |
| **Project Manager** | Clients, projects, planning, assigning supervisor and employees, closing and reviewing. Sees costs and profit. |
| **Site Supervisor** | Only their assigned projects: daily reports, headcount and hours, photos, purchases, snag list, completion certificate. |
| **Accounts** | Invoices, payments, follow-ups, expenses and profit. Reads all projects. |

Employees (site workers) are records that can be assigned to projects and tasks; they do not sign in.

## Workflow

1. **Create project:** client (TRN, PEPPOL ID), LPO, quotation, location and map link, advance, work category and scope.
2. **Plan work:** tasks and milestones.
3. **Assign employees:** supervisor plus multiple employees, priority, start and expected completion dates.
4. **Execute:** start date, before photos, daily reports (employees, hours), purchases with bills, final photos, snag list, signed completion certificate.
5. **Monitor:** dashboard of pending, ongoing and completed work, overdue projects and deadlines.
6. **Close:** blocked until snags are resolved, the certificate is uploaded and completion is verified.
7. **Accounts:** invoices with VAT, sent by mail, hard copy or WhatsApp, payments, outstanding and follow-up dates, expenses and profit.
8. **Review:** final report with labour, schedule and profit, and improvements.

Automatic alerts run daily at 07:00 (Asia/Dubai): project starting soon, deadline approaching, overdue,
materials pending, completion certificate pending, invoice submission pending, payment due, overdue payments,
retention dates and automatic archiving.

## Backend quick start

```bash
cd backend
cp .env.example .env          # set DATABASE_URL, JWT_SECRET, ADMIN_PASSWORD
npm ci
npx prisma migrate deploy
npm run seed                  # creates the Main Admin (SEED_DEMO=true adds demo data)
npm run start:dev             # http://localhost:3000/api, docs at /api/docs
```

Tests: `npm test` (unit) and `npm run test:e2e` (needs a PostgreSQL database named `*_test`, see `TEST_DATABASE_URL`).

### Production with Docker

```bash
# .env at the repo root: POSTGRES_PASSWORD, JWT_SECRET, ADMIN_EMAIL, ADMIN_PASSWORD
docker compose up -d --build
```

The API applies migrations and creates the Main Admin on start. Uploaded files are kept in the `uploads` volume.
