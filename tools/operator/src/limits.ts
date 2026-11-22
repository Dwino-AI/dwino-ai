/** The Limits_Document `config/credits` that the Security_Rules read. */
export interface LimitsDocument {
  maxEntryMicro: number;
  dailyRequests: number;
  dailySpendMicro: number;
}
/** The Remote_Config values the Limits_Document mirrors (`cfg_credits` and `cfg_limits`). */
export interface MirroredConfig {
  maxReservationMicro: number;
  overrunCapPct: number;
  dailyRequestsPerUser: number;
}
/** A Turn_Bundle settles several calls in one entry (Tutor call, follow-up, transcription, speech chunks), so the entry may be this many times the largest single reservation. */
export const BUNDLE_FACTOR = 4;
const isCount = (v: unknown): v is number => typeof v === 'number' && Number.isSafeInteger(v) && v > 0;
/**
 * The two values that follow from Remote_Config:
 * - `maxEntryMicro` is the largest debit a settlement may write: the maximum reservation raised by the overrun cap,
 *   rounded up (the same rule as CreditMath.overrunLimit), times BUNDLE_FACTOR because one entry settles a whole turn;
 * - `dailyRequests` equals `dailyRequestsPerUser`.
 * `dailySpendMicro` has no Remote_Config counterpart; the operator chooses it.
 */
export function derive(config: MirroredConfig): Pick<LimitsDocument, 'maxEntryMicro' | 'dailyRequests'> {
  for (const [k, v] of Object.entries(config)) if (!isCount(v) && !(k === 'overrunCapPct' && v === 0)) throw new Error(`${k} must be a positive integer`);
  const maxEntryMicro = Math.ceil((config.maxReservationMicro * (100 + config.overrunCapPct)) / 100) * BUNDLE_FACTOR;
  return { maxEntryMicro, dailyRequests: config.dailyRequestsPerUser };
}
/** Builds the document to write, and refuses values the rules could not work with. */
export function buildLimits(config: MirroredConfig, dailySpendMicro: number): LimitsDocument {
  const derived = derive(config);
  if (!isCount(dailySpendMicro)) throw new Error('dailySpendMicro must be a positive integer');
  if (dailySpendMicro < derived.maxEntryMicro) throw new Error('dailySpendMicro must be at least maxEntryMicro, or no request could ever settle');
  return { ...derived, dailySpendMicro };
}
export interface Difference {
  field: keyof LimitsDocument;
  stored: unknown;
  expected: unknown;
}
/** Differences between the stored document and what Remote_Config implies. Empty means consistent. */
export function compare(stored: Partial<LimitsDocument> | undefined, config: MirroredConfig): Difference[] {
  if (!stored) return [{ field: 'maxEntryMicro', stored: undefined, expected: derive(config).maxEntryMicro }];
  const expected = derive(config);
  const diffs: Difference[] = [];
  for (const field of ['maxEntryMicro', 'dailyRequests'] as const) {
    if (stored[field] !== expected[field]) diffs.push({ field, stored: stored[field], expected: expected[field] });
  }
  const spend = stored.dailySpendMicro;
  if (!isCount(spend) || spend < expected.maxEntryMicro) {
    diffs.push({ field: 'dailySpendMicro', stored: spend, expected: `an integer of at least ${expected.maxEntryMicro}` });
  }
  return diffs;
}
