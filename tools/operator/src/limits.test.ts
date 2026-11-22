import { describe, expect, it } from 'vitest';
import { buildLimits, compare, derive } from './limits.js';
import { fromDefaults } from './remote-config.js';
describe('limits mirroring', () => {
  const config = { maxReservationMicro: 2_000_000, overrunCapPct: 25, dailyRequestsPerUser: 200 };
  it('derives the maximum entry from the reservation cap and the overrun cap', () => {
    expect(derive(config)).toEqual({ maxEntryMicro: 10_000_000, dailyRequests: 200 });
    expect(derive({ ...config, maxReservationMicro: 3, overrunCapPct: 50 }).maxEntryMicro).toBe(20); // rounds up
  });
  it('matches the bundled defaults of the app', () => {
    const limits = buildLimits(fromDefaults(), 20_000_000);
    expect(compare(limits, fromDefaults())).toEqual([]);
  });
  it('reports every difference', () => {
    const stored = { maxEntryMicro: 2_000_000, dailyRequests: 100, dailySpendMicro: 1 };
    expect(compare(stored, config).map((d) => d.field)).toEqual(['maxEntryMicro', 'dailyRequests', 'dailySpendMicro']);
    expect(compare(undefined, config)).toHaveLength(1);
  });
  it('refuses a daily spend that is below one entry', () => {
    expect(() => buildLimits(config, 1_000_000)).toThrow();
    expect(() => buildLimits({ ...config, dailyRequestsPerUser: 0 }, 5_000_000)).toThrow();
  });
});
