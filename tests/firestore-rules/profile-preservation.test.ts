// Preservation (spec onboarding-age-and-on-device-model-fixes, task 2): the profile rules as they are before
// birthMonth exists. Create, update and the display name limits (1 to 80) must keep working after the fix.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, db, profile, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

describe('Preservation: profile rules', () => {
  it('the owner can create a profile and update only the changed fields', async () => {
    await env.clearFirestore();
    const f = db(env, 'owner');
    await assertSucceeds(setDoc(doc(f, `users/${OWNER}`), profile(OWNER)));
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}`), { displayName: 'Grace' }));
  });

  it('a display name of 1 to 80 characters is accepted on create and update, 0 and 81 are refused', async () => {
    await fc.assert(
      fc.asyncProperty(fc.integer({ min: 0, max: 100 }), async (len) => {
        const name = 'x'.repeat(len);
        const ok = len >= 1 && len <= 80;
        await env.clearFirestore();
        const create = setDoc(doc(db(env, 'owner'), `users/${OWNER}`), profile(OWNER, { displayName: name }));
        await (ok ? assertSucceeds(create) : assertFails(create));
        await seed(env);
        const update = updateDoc(doc(db(env, 'owner'), `users/${OWNER}`), { displayName: name });
        await (ok ? assertSucceeds(update) : assertFails(update));
      }),
      { numRuns: 12 },
    );
  });

  it('a stored birth year cannot change', async () => {
    await seed(env);
    await assertFails(updateDoc(doc(db(env, 'owner'), `users/${OWNER}`), { birthYear: 1999 }));
  });
});
