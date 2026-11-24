import { readFileSync } from 'node:fs';
import fc from 'fast-check';
import { describe, expect, it } from 'vitest';
import { ageBand, isValidBirth, youngestAge } from './age.js';

interface Row {
  birthYear: number;
  birthMonth: number;
  nowYear: number;
  nowMonth: number;
  nowDay: number;
  expected: unknown;
  minimumAge?: number;
  consentAge?: number;
}
const vectors = JSON.parse(readFileSync(new URL('../../../shared/age/vectors.json', import.meta.url), 'utf8')) as Record<string, Row[]>;
const at = (r: Row) => new Date(Date.UTC(r.nowYear, r.nowMonth - 1, r.nowDay));

describe('Property 5: shared age vectors', () => {
  it('youngestAge', () => {
    for (const r of vectors.youngestAge) expect(youngestAge(r.birthYear, r.birthMonth, at(r)), JSON.stringify(r)).toBe(r.expected);
  });
  it('ageBand', () => {
    for (const r of vectors.ageBand) {
      const config = { minimumAge: r.minimumAge!, consentAge: r.consentAge! };
      expect(ageBand(r.birthYear, r.birthMonth, at(r), config), JSON.stringify(r)).toBe(r.expected);
    }
  });
  it('validBirth', () => {
    for (const r of vectors.validBirth) expect(isValidBirth(r.birthYear, r.birthMonth, at(r)), JSON.stringify(r)).toBe(r.expected);
  });
});

describe('Property 3: youngest age', () => {
  const date = fc.date({ min: new Date('1990-01-01'), max: new Date('2060-12-31'), noInvalidDate: true });
  it('equals year difference minus one unless the month has passed, and never decreases', () => {
    fc.assert(
      fc.property(fc.integer({ min: 1950, max: 2040 }), fc.integer({ min: 1, max: 12 }), date, fc.integer({ min: 1, max: 400 }), (y, m, d, days) => {
        const later = new Date(d.getTime() + days * 86_400_000);
        const age = youngestAge(y, m, d);
        expect(age).toBe(d.getUTCFullYear() - y - (d.getUTCMonth() + 1 > m ? 0 : 1));
        expect(youngestAge(y, m, later)).toBeGreaterThanOrEqual(age);
      }),
    );
  });
  it('the age is 13 in the month after the birth month of year Y+13, not before', () => {
    expect(youngestAge(2013, 10, new Date(Date.UTC(2026, 10, 1)))).toBe(13);
    expect(youngestAge(2013, 11, new Date(Date.UTC(2026, 10, 30)))).toBe(12);
    expect(youngestAge(2013, 11, new Date(Date.UTC(2026, 11, 1)))).toBe(13);
  });
});
