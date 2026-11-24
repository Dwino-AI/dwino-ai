// Property 6: profile rules accept a valid birth month once (spec onboarding-age-and-on-device-model-fixes).
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { deleteField, doc, setDoc, updateDoc } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, asAdmin, db, profile, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

const path = `users/${OWNER}`;

async function create(data: Record<string, unknown>, ok: boolean) {
  await env.clearFirestore();
  const op = setDoc(doc(db(env, 'owner'), path), data);
  await (ok ? assertSucceeds(op) : assertFails(op));
}

describe('Property 6: birthMonth in the profile rules', () => {
  it('accepts exactly the integers 1 to 12 on create', async () => {
    await fc.assert(
      fc.asyncProperty(fc.integer({ min: -3, max: 16 }), async (m) => {
        await create(profile(OWNER, { birthMonth: m }), m >= 1 && m <= 12);
      }),
      { numRuns: 20 },
    );
  });

  it('rejects 0, 13 and 1.5', async () => {
    for (const m of [0, 13, 1.5]) await create(profile(OWNER, { birthMonth: m }), false);
  });

  it('rejects a birth month without a birth year', async () => {
    const data = profile(OWNER, { onboardingComplete: false });
    delete (data as Record<string, unknown>).birthYear;
    await create(data, false);
  });

  it('rejects onboardingComplete true without a birth month or without a birth year', async () => {
    const noMonth = profile(OWNER);
    delete (noMonth as Record<string, unknown>).birthMonth;
    await create(noMonth, false);
    const noYear = profile(OWNER);
    delete (noYear as Record<string, unknown>).birthYear;
    delete (noYear as Record<string, unknown>).birthMonth;
    await create(noYear, false);
    const incomplete = profile(OWNER, { onboardingComplete: false });
    delete (incomplete as Record<string, unknown>).birthMonth;
    await create(incomplete, true);
  });

  it('a stored birth month cannot change or be removed, a missing one is set once', async () => {
    await fc.assert(
      fc.asyncProperty(fc.integer({ min: 1, max: 12 }), async (m) => {
        await seed(env);
        const f = doc(db(env, 'owner'), path);
        await assertFails(updateDoc(f, { birthMonth: m === 6 ? 7 : m }));
        await assertFails(updateDoc(f, { birthMonth: deleteField() }));
        await asAdmin(env, (a) => updateDoc(doc(a, path), { birthMonth: deleteField(), onboardingComplete: false }));
        await assertSucceeds(updateDoc(f, { birthMonth: m }));
        await assertFails(updateDoc(f, { birthMonth: m === 12 ? 1 : m + 1 }));
      }),
      { numRuns: 8 },
    );
  });

  it('an update cannot complete onboarding while the birth month is missing', async () => {
    await seed(env);
    await asAdmin(env, (a) => updateDoc(doc(a, path), { birthMonth: deleteField(), onboardingComplete: false }));
    await assertFails(updateDoc(doc(db(env, 'owner'), path), { onboardingComplete: true }));
    await assertSucceeds(updateDoc(doc(db(env, 'owner'), path), { birthMonth: 5, onboardingComplete: true }));
  });
});
