import { describe, expect, it } from 'vitest';
import { parseVnd, pointsFor } from './points';

describe('pointsFor', () => {
  it('rounds the bill down to whole points, then the tier multiplier down once', () => {
    expect(pointsFor(368_000, 10_000, 1)).toBe(36);
    expect(pointsFor(368_000, 10_000, 1.2)).toBe(43);
    expect(pointsFor(9_999, 10_000, 1.5)).toBe(0);
  });

  it('is exact where floating point is not (10 × 1.1, 30 × 1.1, 7 × 1.15)', () => {
    expect(pointsFor(100_000, 10_000, 1.1)).toBe(11);
    expect(pointsFor(300_000, 10_000, 1.1)).toBe(33);
    expect(pointsFor(70_000, 10_000, 1.15)).toBe(8);
  });
});

describe('parseVnd', () => {
  it('reads the ways a cashier writes an amount', () => {
    expect(parseVnd('368.000')).toBe(368_000);
    expect(parseVnd('368,000 đ')).toBe(368_000);
    expect(parseVnd(' 1 250 000 VND ')).toBe(1_250_000);
  });

  it('refuses what is not a whole amount', () => {
    expect(parseVnd('')).toBeNaN();
    expect(parseVnd('12a')).toBeNaN();
    expect(parseVnd('-5000')).toBeNaN();
  });
});
