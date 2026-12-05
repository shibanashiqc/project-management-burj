import { isoDay, startOfDay, weekKey } from './notification-scheduler.service';

describe('scheduler date helpers', () => {
  it('normalises to the start of the UTC day', () => {
    expect(startOfDay(new Date('2026-12-05T18:30:00Z')).toISOString()).toBe('2026-12-05T00:00:00.000Z');
    expect(isoDay(new Date('2026-12-05T23:59:00Z'))).toBe('2026-12-05');
  });
  it('gives the same week key within a week and a new one after', () => {
    expect(weekKey(new Date('2026-12-07T00:00:00Z'))).toBe(weekKey(new Date('2026-12-13T12:00:00Z')));
    expect(weekKey(new Date('2026-12-07T00:00:00Z'))).not.toBe(weekKey(new Date('2026-12-14T00:00:00Z')));
  });
});
