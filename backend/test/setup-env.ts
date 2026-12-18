process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgresql://burj:burj@localhost:5432/burj_pm_test?schema=public';
process.env.JWT_SECRET = 'test-secret';
process.env.UPLOAD_DIR = require('path').join(require('os').tmpdir(), 'burj-test-uploads');
