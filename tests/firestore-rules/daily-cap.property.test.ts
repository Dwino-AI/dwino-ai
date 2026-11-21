// Property 44, rules half (task 10.10): the usage counters accept an update exactly while the daily request cap and
// the daily spend cap of the Limits_Document hold. The client half is in app/test/core/credits/daily_cap_property_test.dart.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, updateDoc } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { LIMITS, OWNER, WS, db, seed, setup, today } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

describe('Feature: dwino-ai-platform, Property 44: Daily cap enforcement (rules)', () => {
  it('counter updates are accepted exactly while both daily caps and the maximum entry hold', async () => {
    let accepted = 0;
    let rejected = 0;
    await fc.assert(
      fc.asyncProperty(fc.array(fc.integer({ min: 0, max: 2_600_000 }), { minLength: 1, maxLength: 9 }), async (deltas) => {
        await seed(env); // today's counters start at requests 1, spent 1
        const f = db(env, 'owner');
        const ref = doc(f, `workspaces/${WS}/usage/${today()}~${OWNER}`);
        let requests = 1;
        let spent = 1;
        for (const delta of deltas) {
          const ok = requests + 1 <= LIMITS.dailyRequests && spent + delta <= LIMITS.dailySpendMicro && delta <= LIMITS.maxEntryMicro;
          const write = updateDoc(ref, { requests: requests + 1, spentMicro: spent + delta });
          if (ok) {
            accepted++;
            await assertSucceeds(write);
            requests += 1;
            spent += delta;
          } else {
            rejected++;
            await assertFails(write);
          }
        }
      }),
      { numRuns: 30 },
    );
    if (accepted === 0 || rejected === 0) throw new Error(`vacuous run: accepted=${accepted} rejected=${rejected}`);
  }, 240_000);
});
