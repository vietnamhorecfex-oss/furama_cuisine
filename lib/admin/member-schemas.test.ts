import { describe, expect, it } from 'vitest';
import { parseMemberSettings } from './member-schemas';

const form = (over: Record<string, string> = {}, extra: [string, string][] = []) => {
  const f = new FormData();
  const base: Record<string, string> = {
    token: '1',
    enabled: 'on',
    'name.a': ' Hải Vân ', 'minVisits.a': '0', 'giftVi.a': 'Trà', 'giftEn.a': 'Tea', 'giftDays.a': '90',
    'name.b': 'The Fan', 'minVisits.b': '3', 'giftVi.b': '', 'giftEn.b': '', 'giftDays.b': '90',
    ...over,
  };
  f.append('tier', 'a');
  f.append('tier', 'b');
  for (const [k, v] of [...Object.entries(base), ...extra]) f.append(k, v);
  return parseMemberSettings(f);
};

describe('parseMemberSettings', () => {
  it('reads the tiers in order, the ticked restaurants, and an empty gift as none', () => {
    const r = form({}, [['restaurant', 'the-fan'], ['restaurant', 'hura-izakaya']]);
    expect(r).toEqual({
      ok: true,
      value: {
        token: '1',
        enabled: true,
        restaurantIds: ['the-fan', 'hura-izakaya'],
        tiers: [
          { id: 'a', name: 'Hải Vân', minVisits: 0, giftVi: 'Trà', giftEn: 'Tea', giftDays: 90 },
          { id: 'b', name: 'The Fan', minVisits: 3, giftVi: null, giftEn: null, giftDays: 90 },
        ],
      },
    });
  });

  it.each([
    [{ 'minVisits.a': '1' }, 'minVisits.a'],
    [{ 'minVisits.b': '0' }, 'minVisits.b'],
    [{ 'minVisits.b': '' }, 'minVisits.b'],
    [{ 'giftEn.a': '' }, 'giftEn.a'],
    [{ 'name.b': ' ' }, 'name.b'],
  ])('refuses %j at its own field', (over, field) => {
    const r = form(over);
    expect(r.ok ? [] : Object.keys(r.fieldErrors)).toEqual([field]);
  });
});
