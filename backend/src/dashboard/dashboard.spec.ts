import { lastMonths } from './dashboard.module';

it('builds six month buckets ending this month, across a year boundary', () => {
  const m = lastMonths(6, new Date('2026-02-15T00:00:00Z'));
  expect(m.map((x) => x.key)).toEqual(['2025-09', '2025-10', '2025-11', '2025-12', '2026-01', '2026-02']);
  expect(m[5].end.toISOString()).toBe('2026-03-01T00:00:00.000Z');
});
