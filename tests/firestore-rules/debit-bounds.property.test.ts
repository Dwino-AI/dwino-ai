// Property 53, rules half (task 10.9): the Security_Rules accept a balance decrease exactly when a matching ledger
// entry within the maximum entry exists. The client half (the computed debit stays within the balance and the
// overrun cap) is tested in Dart: app/test/core/credits/debit_bounds_property_test.dart.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, serverTimestamp, writeBatch } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { LIMITS, OTHER, WS, db, ledgerDebit, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

type EntryMode = 'none' | 'exact' | 'amount_off' | 'balance_off' | 'other_actor' | 'wrong_id' | 'credit_type';

const scenario = fc.record({
  balance: fc.integer({ min: 0, max: 6_000_000 }),
  decrease: fc.integer({ min: -500_000, max: 7_000_000 }),
  mode: fc.constantFrom<EntryMode>('none', 'exact', 'exact', 'exact', 'amount_off', 'balance_off', 'other_actor', 'wrong_id', 'credit_type'),
});

/** What the rules must decide, from the requirement alone (Requirement 52.9). */
function expected(s: { balance: number; decrease: number; mode: EntryMode }) {
  const after = s.balance - s.decrease;
  return s.decrease > 0 && s.decrease <= LIMITS.maxEntryMicro && after >= 0 && s.mode === 'exact';
}

describe('Feature: dwino-ai-platform, Property 53: Debits respect the bounds (rules)', () => {
  it('a balance decrease is accepted exactly when a matching, bounded ledger entry accompanies it', async () => {
    let accepted = 0;
    let rejected = 0;
    await fc.assert(
      fc.asyncProperty(scenario, async (s) => {
        await seed(env, { balance: s.balance });
        const f = db(env, 'owner');
        const after = s.balance - s.decrease;
        const batch = writeBatch(f);
        const entryId = 'rp:settle';
        const entry = ledgerDebit('rp', Math.abs(s.decrease), Math.max(after, 0));
        switch (s.mode) {
          case 'none':
            break;
          case 'exact':
            // A non-positive "decrease" has no valid entry (the amount must be negative), so write what an attacker would.
            batch.set(doc(f, `workspaces/${WS}/ledger/${entryId}`), { ...entry, amountMicro: -s.decrease, balanceAfterMicro: after });
            break;
          case 'amount_off':
            batch.set(doc(f, `workspaces/${WS}/ledger/${entryId}`), { ...entry, amountMicro: -(s.decrease + 1), balanceAfterMicro: after });
            break;
          case 'balance_off':
            batch.set(doc(f, `workspaces/${WS}/ledger/${entryId}`), { ...entry, amountMicro: -s.decrease, balanceAfterMicro: after + 1 });
            break;
          case 'other_actor':
            batch.set(doc(f, `workspaces/${WS}/ledger/${entryId}`), { ...entry, amountMicro: -s.decrease, balanceAfterMicro: after, actorId: OTHER });
            break;
          case 'wrong_id':
            batch.set(doc(f, `workspaces/${WS}/ledger/other:settle`), { ...entry, amountMicro: -s.decrease, balanceAfterMicro: after });
            break;
          case 'credit_type':
            batch.set(doc(f, `workspaces/${WS}/ledger/${entryId}`), { ...entry, type: 'grant', amountMicro: -s.decrease, balanceAfterMicro: after });
            break;
        }
        batch.update(doc(f, `workspaces/${WS}/balance/current`), { availableMicro: after, lastEntryId: entryId, updatedAt: serverTimestamp() });
        if (expected(s)) {
          accepted++;
          await assertSucceeds(batch.commit());
        } else {
          rejected++;
          await assertFails(batch.commit());
        }
      }),
      { numRuns: 60 },
    );
    // Both outcomes were exercised.
    if (accepted === 0 || rejected === 0) throw new Error(`vacuous run: accepted=${accepted} rejected=${rejected}`);
  }, 240_000);
});
