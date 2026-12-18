import { normalizeTaskProgress } from './tasks.module';

describe('normalizeTaskProgress', () => {
  const cur = { status: 'PENDING' as const, progress: 0 };
  it('moves status with progress', () => {
    expect(normalizeTaskProgress({ progress: 40 }, cur)).toEqual({ status: 'IN_PROGRESS', progress: 40 });
    expect(normalizeTaskProgress({ progress: 100 }, cur)).toEqual({ status: 'COMPLETED', progress: 100 });
    expect(normalizeTaskProgress({ progress: 0 }, { status: 'IN_PROGRESS', progress: 30 })).toEqual({ status: 'PENDING', progress: 0 });
  });
  it('sets progress from status', () => {
    expect(normalizeTaskProgress({ status: 'COMPLETED' }, cur)).toEqual({ status: 'COMPLETED', progress: 100 });
    expect(normalizeTaskProgress({ status: 'PENDING' }, { status: 'IN_PROGRESS', progress: 60 })).toEqual({ status: 'PENDING', progress: 0 });
  });
  it('caps progress below 100 for unfinished tasks', () => {
    expect(normalizeTaskProgress({ status: 'IN_PROGRESS', progress: 100 }, cur)).toEqual({ status: 'IN_PROGRESS', progress: 99 });
  });
});
