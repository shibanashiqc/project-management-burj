# Burj Project Manager

Project management system for contracting work (GRP products, fabrication, fencing):
clients, projects, planning, site execution, accounts, profit and automatic alerts.

| Part | Tech | Folder |
| --- | --- | --- |
| API | Node.js, NestJS, TypeScript, MySQL / MariaDB (Prisma) | `backend/` |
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

### Notice board and push alerts

The Main Admin posts notices (General, Leave, Holiday, Urgent) from **Notices > Post notice**. Each notice can
go to everyone or only to some roles, can be pinned, and can be removed from the board after a date. Everyone
in the audience gets it straight away as an alert, and the admin sees who has read it ("Seen by 3 of 8").
Editing a notice does not send a new alert.

Every alert (notices and the daily automatic alerts) also pops up on the device:

- **Android:** real push through Firebase Cloud Messaging, so it arrives even when the app is closed.
  Needs the Firebase setup below. Without it, Android alerts pop up only while the app is running.
- **Windows:** a Windows notification while the app is open or minimised (the app checks every 30 seconds).

#### Firebase setup (one time)

1. In the [Firebase console](https://console.firebase.google.com) create a project.
2. Add an **Android** app with package name `com.burjsydney.burj_pm` and download `google-services.json`.
3. In **Project settings > Cloud Messaging**, check that *Firebase Cloud Messaging API (V1)* is enabled.
4. **Server:** in **Project settings > Service accounts**, click *Generate new private key*. Put the whole JSON
   (or its base64) in `FCM_SERVICE_ACCOUNT` in the server `.env`, or its path in `FCM_SERVICE_ACCOUNT_FILE`,
   and restart the API. The log says `Push notifications enabled for Firebase project ...`. Keep this file
   secret: never commit it.
5. **App:** the values from `google-services.json` are already in `app/lib/core/firebase_config.dart`
   (they ship inside every app, so they are not secret). To point a build at another Firebase project, add these
   GitHub repository *variables* (Settings > Secrets and variables > Actions > Variables), which take priority:

   | Variable | Value in google-services.json |
   | --- | --- |
   | `FIREBASE_API_KEY` | `client[0].api_key[0].current_key` |
   | `FIREBASE_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
   | `FIREBASE_SENDER_ID` | `project_info.project_number` |
   | `FIREBASE_PROJECT_ID` | `project_info.project_id` |

   For a local build pass the same values with `--dart-define=FIREBASE_API_KEY=...` and so on.

## Backend quick start

Needs Node.js 20+ and MySQL 8+ or MariaDB 10.6+.

**Windows (Command Prompt)**
```bat
cd backend
copy .env.example .env
:: Make a JWT secret and paste it into .env as JWT_SECRET
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
:: Edit .env: DATABASE_URL (your MySQL user/password), JWT_SECRET, ADMIN_EMAIL, ADMIN_PASSWORD
npm ci
npx prisma migrate deploy
npm run seed
npm run start:dev
```

**macOS / Linux**
```bash
cd backend
cp .env.example .env          # set DATABASE_URL, JWT_SECRET, ADMIN_PASSWORD
npm ci                        # also generates the Prisma client
npx prisma migrate deploy
npm run seed                  # creates the Main Admin (SEED_DEMO=true adds demo data)
npm run start:dev
```

The API runs at http://localhost:3000/api and the interactive docs at http://localhost:3000/api/docs.
`npm run seed` reads `ADMIN_EMAIL` and `ADMIN_PASSWORD` from `.env`. To add demo users and a sample project,
set `SEED_DEMO=true` in `.env` before seeding (demo users share the admin password).

If `npm run seed` says `@prisma/client` has no exported member, run `npx prisma generate` once and retry.

Tests: `npm test` (unit) and `npm run test:e2e` (needs a MySQL/MariaDB database named `*_test`, see `TEST_DATABASE_URL`).

### Production on shared hosting (Hostinger Node.js app)

See [backend/DEPLOY-HOSTINGER.md](backend/DEPLOY-HOSTINGER.md). Short version: root directory `backend`,
build command `npm run build`, output directory `dist`, entry file `main.js`, plus the environment variables
listed there. On start the API applies pending migrations, creates the Main Admin (when `ADMIN_PASSWORD` is set)
and creates the upload folder, so no SSH commands are needed.

### Production with Docker

```bash
# .env at the repo root: DB_PASSWORD, JWT_SECRET, ADMIN_EMAIL, ADMIN_PASSWORD
docker compose up -d --build
```

The API applies migrations and creates the Main Admin on start. Uploaded files are kept in the `uploads` volume.

## App (Android and Windows)

```bash
cd app
flutter pub get
flutter test                                   # unit and widget tests
flutter run -d windows                         # on a Windows PC
flutter run -d <android-device>                # phone or emulator
```

The server address is set on the sign-in screen. To bake a default into a build:
`flutter build apk --dart-define=API_URL=https://pm.yourcompany.com`.

`API_URL=http://localhost:3000 ADMIN_PASSWORD=... flutter test test/api_contract_test.dart`
runs the app's data layer against a live backend.

### Demo mode (no server)

On the sign-in screen, tap **Explore demo, no server needed** and pick a login
type (Main Admin, Project Manager, Site Supervisor or Accounts). The app then
runs on built-in sample projects, invoices and alerts, so you can click through
every screen on a phone or PC without the backend. Changes are kept in memory
only and are cleared when you exit the demo (yellow **Demo mode** badge in the
header). Files cannot be opened in demo mode.

Design screenshots of every main screen (desktop and phone, light and dark)
can be regenerated with:

```bash
SCREENSHOTS=1 flutter test test/screenshots_test.dart --update-goldens
```

### Release builds

The **App CI and builds** GitHub workflow tests the app, then builds:

- `android-release`: `app-release.apk` (install directly) and `app-release.aab` (Google Play).
- `windows-release`: `BurjProjectManager-Setup-x.y.z.exe` installer and the portable app folder.

Run it from the Actions tab (it also runs on every change to `app/`). Set the repository variable
`API_URL` to bake in your server address.

For a Play Store or production APK, add these repository secrets so the APK is signed with your own key:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
Without them the APK is signed with a debug key, which is fine for testing.
