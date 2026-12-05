import { Prisma } from '@prisma/client';
import { serializeDecimals } from './decimal.interceptor';

it('converts nested Decimals to numbers and keeps dates', () => {
  const d = new Date();
  expect(serializeDecimals({ a: new Prisma.Decimal('12.50'), b: [{ c: new Prisma.Decimal(3) }], d })).toEqual({ a: 12.5, b: [{ c: 3 }], d });
});
