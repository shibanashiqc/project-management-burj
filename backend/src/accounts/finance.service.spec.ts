import { computeInvoiceTotals, paymentStatusFor, profitSummary } from './finance.service';

describe('finance calculations', () => {
  it('computes VAT and totals rounded to 2 decimals', () => {
    expect(computeInvoiceTotals(1000, 5)).toEqual({ subtotal: 1000, vatRate: 5, vatAmount: 50, totalAmount: 1050 });
    expect(computeInvoiceTotals(333.33, 5).vatAmount).toBe(16.67);
    expect(computeInvoiceTotals(500, 0).totalAmount).toBe(500);
  });

  it('derives payment status', () => {
    expect(paymentStatusFor(1050, 0)).toBe('NOT_RECEIVED');
    expect(paymentStatusFor(1050, 500)).toBe('PARTIAL');
    expect(paymentStatusFor(1050, 1050)).toBe('RECEIVED');
  });

  it('computes outstanding and profit', () => {
    const r = profitSummary({ material: 3000, labour: 2000, transportation: 500, equipmentRental: 250, other: 250 }, 10500, 4000);
    expect(r.totalCost).toBe(6000);
    expect(r.outstandingAmount).toBe(6500);
    expect(r.actualProfit).toBe(4500);
    expect(r.profitMargin).toBe(42.86);
  });

  it('never reports negative outstanding', () => {
    expect(profitSummary({ material: 0, labour: 0, transportation: 0, equipmentRental: 0, other: 0 }, 100, 150).outstandingAmount).toBe(0);
  });
});
