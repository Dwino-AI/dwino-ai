import { describe, expect, it } from 'vitest';
import { dayBounds, evaluateDay, parseUsageCsv } from './anomaly.js';
describe('fraud monitoring ratio', () => {
  it('alerts only below the minimum ratio', () => {
    expect(evaluateDay('2026-01-01', 800, 1000, 0.8).alert).toBe(false);
    expect(evaluateDay('2026-01-01', 799, 1000, 0.8).alert).toBe(true);
    expect(evaluateDay('2026-01-01', 5000, 1000, 0.8).alert).toBe(false);
  });
  it('never alerts on a day without usage', () => {
    const r = evaluateDay('2026-01-01', 0, 0, 0.8);
    expect(r.ratio).toBeNull();
    expect(r.alert).toBe(false);
  });
  it('parses the usage file and adds up repeated days', () => {
    const map = parseUsageCsv('date,usageMicro\n# comment\n2026-01-01,100\n2026-01-01, 50\n2026-01-02,7\n\n');
    expect([...map]).toEqual([['2026-01-01', 150], ['2026-01-02', 7]]);
    expect(() => parseUsageCsv('2026-1-1,5')).toThrow(/line 1/);
    expect(() => parseUsageCsv('2026-01-01,-5')).toThrow();
  });
  it('uses UTC day bounds', () => {
    const [a, b] = dayBounds('2026-03-10');
    expect([a.toISOString(), b.toISOString()]).toEqual(['2026-03-10T00:00:00.000Z', '2026-03-11T00:00:00.000Z']);
  });
});
