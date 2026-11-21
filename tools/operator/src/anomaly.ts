import type { Firestore } from 'firebase-admin/firestore';
/** One UTC day of the comparison. Amounts are micro-credits. */
export interface DayReport {
  day: string;
  debitedMicro: number;
  usageMicro: number;
  /** debited / usage; null when there was no usage. */
  ratio: number | null;
  alert: boolean;
}
/**
 * The ratio check of the beta fraud monitoring (Requirement 52.14). A modified client can skip debits, which shows as
 * less debited credit than the model usage of the project is worth. An alert fires when a day with usage has a ratio
 * below `anomalyRatioMin`. A day without usage never alerts.
 */
export function evaluateDay(day: string, debitedMicro: number, usageMicro: number, anomalyRatioMin: number): DayReport {
  const ratio = usageMicro > 0 ? debitedMicro / usageMicro : null;
  return { day, debitedMicro, usageMicro, ratio, alert: ratio !== null && ratio < anomalyRatioMin };
}
/** Parses `date,usageMicro` lines (a header line and `#` comments are ignored). Rejects malformed lines. */
export function parseUsageCsv(text: string): Map<string, number> {
  const out = new Map<string, number>();
  for (const [i, raw] of text.split(/\r?\n/).entries()) {
    const line = raw.trim();
    if (!line || line.startsWith('#') || /^date\s*,/i.test(line)) continue;
    const m = /^(\d{4}-\d{2}-\d{2})\s*,\s*(\d+)$/.exec(line);
    if (!m) throw new Error(`usage file line ${i + 1} is not "YYYY-MM-DD,micro-credits"`);
    out.set(m[1], (out.get(m[1]) ?? 0) + Number(m[2]));
  }
  return out;
}
export const dayBounds = (day: string): [Date, Date] => {
  const start = new Date(`${day}T00:00:00Z`);
  return [start, new Date(start.getTime() + 86_400_000)];
};
/** Sum of the debits (negative amounts of settle and expiry entries) written on the UTC [day], in micro-credits. */
export async function debitedOn(db: Firestore, day: string): Promise<number> {
  const [start, end] = dayBounds(day);
  let total = 0;
  const snapshot = await db.collectionGroup('ledger').where('createdAt', '>=', start).where('createdAt', '<', end).orderBy('createdAt').get();
  for (const doc of snapshot.docs) {
    const entry = doc.data() as { amountMicro?: number; type?: string };
    if ((entry.type === 'settle' || entry.type === 'expiry') && typeof entry.amountMicro === 'number' && entry.amountMicro < 0) {
      total += -entry.amountMicro;
    }
  }
  return total;
}
