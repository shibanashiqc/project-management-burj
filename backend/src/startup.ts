import { Logger } from '@nestjs/common';
import { execFileSync } from 'child_process';
import { existsSync, mkdirSync } from 'fs';
import { join, resolve } from 'path';

const log = new Logger('Startup');

/** prisma/ sits next to dist/ in the repo; the build also copies it into dist/prisma. */
function findSchema(): string | undefined {
  return [join(__dirname, 'prisma', 'schema.prisma'), join(__dirname, '..', 'prisma', 'schema.prisma')].find((p) => existsSync(p));
}

/**
 * Work that used to live in the Docker start command, done in-process so the API can
 * run on hosts where you only pick an entry file (Hostinger Node.js apps, cPanel, etc.):
 *  - create the upload folder
 *  - apply pending database migrations (RUN_MIGRATIONS=false turns this off)
 *  - create the Main Admin and default settings when ADMIN_PASSWORD is set (safe to repeat)
 */
export function runStartupTasks() {
  mkdirSync(resolve(process.env.UPLOAD_DIR ?? './uploads'), { recursive: true });

  if (process.env.RUN_MIGRATIONS !== 'false') {
    const schema = findSchema();
    if (!schema) throw new Error('prisma/schema.prisma not found next to the app; cannot apply migrations');
    log.log('Applying database migrations');
    execFileSync(process.execPath, [require.resolve('prisma/build/index.js'), 'migrate', 'deploy', '--schema', schema], { stdio: 'inherit', env: process.env });
  }

  const seed = join(__dirname, 'seed', 'seed.js');
  if (process.env.ADMIN_PASSWORD && existsSync(seed)) {
    execFileSync(process.execPath, [seed], { stdio: 'inherit', env: process.env });
  }
}
