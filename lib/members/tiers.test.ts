import { describe, expect, it } from 'vitest';
import { giftAt, tierFor } from './tiers';

const tiers = [
  { id: 'hai-van', minVisits: 0 },
  { id: 'the-fan', minVisits: 3 },
  { id: 'taya', minVisits: 8 },
  { id: 'danaksara', minVisits: 20 },
];

describe('tierFor', () => {
  it.each([
    [0, 'hai-van', 'the-fan'],
    [2, 'hai-van', 'the-fan'],
    [3, 'the-fan', 'taya'],
    [7, 'the-fan', 'taya'],
    [8, 'taya', 'danaksara'],
    [19, 'taya', 'danaksara'],
    [20, 'danaksara', undefined],
    [300, 'danaksara', undefined],
  ])('%i check-ins: %s, then %s', (visits, current, next) => {
    const t = tierFor(tiers, visits);
    expect([t.current.id, t.next?.id]).toEqual([current, next]);
  });

  it('the first tier gives its gift at the first check-in, the others at their threshold', () => {
    expect(tiers.map(giftAt)).toEqual([1, 3, 8, 20]);
  });
});
