import { Injectable, Logger } from '@nestjs/common';
import { createSign } from 'crypto';
import { readFileSync } from 'fs';
import { PrismaService } from '../common/prisma.service';

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

export interface PushMessage {
  title: string;
  body: string;
  /** String values only (FCM requirement). Used by the app to open the right screen. */
  data?: Record<string, string>;
}

type Fetch = typeof fetch;

/** Reads the Firebase service account from FCM_SERVICE_ACCOUNT (JSON or base64 JSON) or FCM_SERVICE_ACCOUNT_FILE. */
export function loadServiceAccount(env: NodeJS.ProcessEnv = process.env): ServiceAccount | null {
  let raw = env.FCM_SERVICE_ACCOUNT?.trim();
  if (!raw && env.FCM_SERVICE_ACCOUNT_FILE) raw = readFileSync(env.FCM_SERVICE_ACCOUNT_FILE, 'utf8');
  if (!raw) return null;
  if (!raw.startsWith('{')) raw = Buffer.from(raw, 'base64').toString('utf8');
  const json = JSON.parse(raw);
  if (!json.project_id || !json.client_email || !json.private_key) throw new Error('Firebase service account is missing project_id, client_email or private_key');
  return { project_id: json.project_id, client_email: json.client_email, private_key: json.private_key };
}

const b64url = (v: string | Buffer) => Buffer.from(v).toString('base64url');

/** Signed JWT assertion for Google's OAuth token endpoint. */
export function buildAssertion(sa: ServiceAccount, nowSec = Math.floor(Date.now() / 1000)) {
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: nowSec,
    exp: nowSec + 3600,
  }));
  const signature = createSign('RSA-SHA256').update(`${header}.${claims}`).sign(sa.private_key);
  return `${header}.${claims}.${b64url(signature)}`;
}

/**
 * Sends push notifications through Firebase Cloud Messaging (HTTP v1).
 * Without a service account configured it does nothing, so the app keeps
 * working with in-app alerts only.
 */
@Injectable()
export class PushService {
  private readonly log = new Logger(PushService.name);
  private account: ServiceAccount | null = null;
  private accessToken: { value: string; expiresAt: number } | null = null;
  /** Replaced in tests. */
  fetcher: Fetch = (...args) => fetch(...args);

  constructor(private prisma: PrismaService) {
    try {
      this.account = loadServiceAccount();
      if (this.account) this.log.log(`Push notifications enabled for Firebase project ${this.account.project_id}`);
    } catch (e) {
      this.log.error(`Push notifications disabled: ${(e as Error).message}`);
    }
  }

  get enabled() {
    return this.account !== null;
  }

  /** For tests. */
  configure(account: ServiceAccount | null) {
    this.account = account;
    this.accessToken = null;
  }

  private async token(): Promise<string> {
    if (this.accessToken && this.accessToken.expiresAt > Date.now() + 60_000) return this.accessToken.value;
    const res = await this.fetcher('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: buildAssertion(this.account!) }).toString(),
    });
    if (!res.ok) throw new Error(`Firebase sign-in failed (${res.status}): ${await res.text()}`);
    const json = (await res.json()) as { access_token: string; expires_in: number };
    this.accessToken = { value: json.access_token, expiresAt: Date.now() + json.expires_in * 1000 };
    return json.access_token;
  }

  /** Sends to every registered device of these users. Never throws. Returns the number of devices reached. */
  async sendToUsers(userIds: string[], msg: PushMessage): Promise<number> {
    if (!this.account || userIds.length === 0) return 0;
    try {
      const devices = await this.prisma.deviceToken.findMany({ where: { userId: { in: [...new Set(userIds)] } } });
      if (devices.length === 0) return 0;
      const bearer = await this.token();
      const url = `https://fcm.googleapis.com/v1/projects/${this.account.project_id}/messages:send`;
      const stale: string[] = [];
      let sent = 0;
      await Promise.all(devices.map(async (d) => {
        const res = await this.fetcher(url, {
          method: 'POST',
          headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              token: d.token,
              notification: { title: msg.title, body: msg.body },
              data: msg.data ?? {},
              android: { priority: 'HIGH', notification: { channel_id: 'alerts', sound: 'default' } },
            },
          }),
        });
        if (res.ok) {
          sent++;
          return;
        }
        const text = await res.text();
        // Uninstalled app or expired token: forget it.
        if (res.status === 404 || text.includes('UNREGISTERED') || (res.status === 400 && text.includes('registration token'))) stale.push(d.token);
        else this.log.warn(`Push to ${d.platform} device failed (${res.status}): ${text.slice(0, 200)}`);
      }));
      if (stale.length) await this.prisma.deviceToken.deleteMany({ where: { token: { in: stale } } });
      return sent;
    } catch (e) {
      this.log.error('Push notification failed', e as Error);
      return 0;
    }
  }
}
