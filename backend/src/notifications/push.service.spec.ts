import { createVerify, generateKeyPairSync } from 'crypto';
import { buildAssertion, loadServiceAccount, PushService } from './push.service';

const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const account = { project_id: 'burj-pm', client_email: 'push@burj-pm.iam.gserviceaccount.com', private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }).toString() };

const response = (status: number, body: unknown) =>
  ({ ok: status < 300, status, json: async () => body, text: async () => (typeof body === 'string' ? body : JSON.stringify(body)) }) as Response;

describe('PushService', () => {
  it('reads the service account from JSON or base64 and is off without one', () => {
    expect(loadServiceAccount({})).toBeNull();
    expect(loadServiceAccount({ FCM_SERVICE_ACCOUNT: JSON.stringify(account) })?.project_id).toBe('burj-pm');
    expect(loadServiceAccount({ FCM_SERVICE_ACCOUNT: Buffer.from(JSON.stringify(account)).toString('base64') })?.client_email).toBe(account.client_email);
    expect(() => loadServiceAccount({ FCM_SERVICE_ACCOUNT: '{"project_id":"x"}' })).toThrow();
  });

  it('signs a valid Google OAuth assertion', () => {
    const jwt = buildAssertion(account, 1_000);
    const [h, c, sig] = jwt.split('.');
    expect(createVerify('RSA-SHA256').update(`${h}.${c}`).verify(publicKey, Buffer.from(sig, 'base64url'))).toBe(true);
    const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
    expect(claims).toMatchObject({ iss: account.client_email, aud: 'https://oauth2.googleapis.com/token', iat: 1_000, exp: 4_600 });
  });

  it('sends to every device and forgets uninstalled ones', async () => {
    const prisma = {
      deviceToken: {
        findMany: jest.fn().mockResolvedValue([{ token: 'good', platform: 'android' }, { token: 'gone', platform: 'android' }]),
        deleteMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
    };
    const push = new PushService(prisma as any);
    push.configure(account);
    const calls: { url: string; body: any }[] = [];
    push.fetcher = jest.fn(async (url: any, init: any) => {
      if (String(url).includes('oauth2')) return response(200, { access_token: 'tok', expires_in: 3600 });
      const body = JSON.parse(init.body);
      calls.push({ url: String(url), body });
      return body.message.token === 'good' ? response(200, {}) : response(404, { error: { status: 'NOT_FOUND', details: [{ errorCode: 'UNREGISTERED' }] } });
    }) as any;

    expect(await push.sendToUsers(['u1'], { title: 'Leave notice', body: 'Hello', data: { noticeId: 'n1' } })).toBe(1);
    expect(calls[0].url).toBe('https://fcm.googleapis.com/v1/projects/burj-pm/messages:send');
    expect(calls[0].body.message).toMatchObject({ notification: { title: 'Leave notice', body: 'Hello' }, data: { noticeId: 'n1' } });
    expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({ where: { token: { in: ['gone'] } } });
  });

  it('does nothing when Firebase is not configured', async () => {
    const prisma = { deviceToken: { findMany: jest.fn() } };
    const push = new PushService(prisma as any);
    push.configure(null);
    expect(await push.sendToUsers(['u1'], { title: 't', body: 'b' })).toBe(0);
    expect(prisma.deviceToken.findMany).not.toHaveBeenCalled();
  });
});
