// Requirement 37.2: the theme choice is stored in the User_Profile.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, db, profile, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

const path = `users/${OWNER}`;

describe('themePreference in the profile rules', () => {
  it('accepts system, light and dark on create and on update', async () => {
    for (const mode of ['system', 'light', 'dark']) {
      await env.clearFirestore();
      const f = doc(db(env, 'owner'), path);
      await assertSucceeds(setDoc(f, profile(OWNER, { themePreference: mode })));
      await assertSucceeds(updateDoc(f, { themePreference: mode === 'dark' ? 'light' : 'dark', updatedAt: serverTimestamp() }));
    }
  });

  it('rejects any other value', async () => {
    await env.clearFirestore();
    const f = doc(db(env, 'owner'), path);
    await assertFails(setDoc(f, profile(OWNER, { themePreference: 'neon' })));
    await assertSucceeds(setDoc(f, profile(OWNER)));
    for (const bad of ['neon', 'unknown', 1, true]) {
      await assertFails(updateDoc(f, { themePreference: bad, updatedAt: serverTimestamp() }));
    }
  });

  it('another user cannot change it', async () => {
    await env.clearFirestore();
    await assertSucceeds(setDoc(doc(db(env, 'owner'), path), profile(OWNER)));
    await assertFails(updateDoc(doc(db(env, 'other'), path), { themePreference: 'dark', updatedAt: serverTimestamp() }));
  });
});
