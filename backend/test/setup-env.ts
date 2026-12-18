process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'mysql://burj:burj@localhost:3306/burj_pm_test';
process.env.JWT_SECRET = 'test-secret';
process.env.UPLOAD_DIR = require('path').join(require('os').tmpdir(), 'burj-test-uploads');
process.env.CRON_SECRET = 'test-cron-key';
