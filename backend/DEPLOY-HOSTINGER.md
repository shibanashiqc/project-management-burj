# Deploying the API on Hostinger (Node.js web app, shared/cloud hosting)

The API runs as a plain Node.js app with a MySQL database, so it fits Hostinger's
**Websites → Add website → Node.js app** feature. No Docker, PostgreSQL or SSH commands are needed:
on every start the API creates the upload folder, applies pending database migrations and
(when `ADMIN_PASSWORD` is set) creates the Main Admin. All of these are safe to repeat.

## 1. Create the database

hPanel → **Databases → MySQL Databases**: create a database and a user with a strong password.
Hostinger prefixes both with your account id, e.g. `u123456789_burjpm` / `u123456789_burj`.
The host is `localhost` for apps on the same hosting plan.

## 2. Create the Node.js app

Import from GitHub (`shibanashiqqc/project-management-burj`, branch `main`) and use these build settings:

| Setting | Value |
| --- | --- |
| Framework preset | NestJS (or Other) |
| Node version | 22.x |
| Root directory | `backend` |
| Package manager | npm |
| Build command | `npm run build` |
| Output directory | `dist` |
| Entry file | `main.js` (relative to `dist`) |

## 3. Environment variables

| Variable | Value |
| --- | --- |
| `DATABASE_URL` | `mysql://DB_USER:DB_PASSWORD@localhost:3306/DB_NAME` (URL-encode special characters in the password: `@`→`%40`, `#`→`%23`, `/`→`%2F`, `:`→`%3A`) |
| `JWT_SECRET` | 64 random hex characters |
| `JWT_EXPIRES_IN` | `7d` |
| `ADMIN_EMAIL` | Main Admin sign-in email |
| `ADMIN_PASSWORD` | Main Admin password (8+ characters). Only used to create the account the first time; you can remove it after the first successful start |
| `UPLOAD_DIR` | An absolute path **outside** `public_html` and the build folder, e.g. `/home/u123456789/burj-uploads` (files in the build folder are replaced on every deploy) |
| `TRUST_PROXY` | `1` |
| `TZ_NOTIFICATIONS` | `Asia/Dubai` |
| `CRON_SECRET` | 32+ random characters (see step 5) |
| `CORS_ORIGIN` | leave unset (the Android and Windows apps do not need CORS) |
| `FCM_SERVICE_ACCOUNT` | optional, Firebase service account JSON or base64 for Android push |

Do not set `PORT`; Hostinger provides it.

## 4. Domain and SSL

Attach `burj.rdrtechnology.com` to the app and turn on the free SSL certificate. Check
`https://burj.rdrtechnology.com/api/health` returns `{"status":"ok"}` and the API docs open at
`https://burj.rdrtechnology.com/api/docs`.

## 5. Daily alerts cron job

Shared hosting may put an idle app to sleep, so the built-in 07:00 run can be missed. Add an hPanel
**Advanced → Cron Jobs** entry, daily at 03:00 UTC (07:00 Dubai):

```
curl -s -X POST https://burj.rdrtechnology.com/api/notifications/cron -H "X-Cron-Key: YOUR_CRON_SECRET"
```

It returns `{"created": N}`. Repeats are harmless: each alert is stored once per user.

## 6. Point the apps at the server

In the Android/Windows app, on the sign-in screen tap **Server** and enter
`https://burj.rdrtechnology.com`. To bake it into new builds, set the GitHub repository variable
`API_URL` to the same value and re-run the app build workflow.

## Updating

Push to `main` and press **Redeploy** (or enable auto-deploy). Migrations run on the next start.
If a start fails, the runtime logs show the Prisma or startup error.
