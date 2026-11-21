// Consent record types: usage analytics and crash reports are separate records (Requirements 5, 36.6).
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, db, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

const record = (type: string) => ({ type, version: '2026-01', grantedBy: 'self', grantedAt: serverTimestamp() });

describe('consent records', () => {
  it('accepts analytics and crash_reports as separate types and rejects unknown ones', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertSucceeds(setDoc(doc(f, `users/${OWNER}/consents/a`), record('analytics')));
    await assertSucceeds(setDoc(doc(f, `users/${OWNER}/consents/c`), record('crash_reports')));
    await assertFails(setDoc(doc(f, `users/${OWNER}/consents/x`), record('telemetry')));
  });
  it('each can be withdrawn on its own', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertSucceeds(setDoc(doc(f, `users/${OWNER}/consents/c`), record('crash_reports')));
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}/consents/c`), { withdrawnAt: serverTimestamp() }));
  });
});
