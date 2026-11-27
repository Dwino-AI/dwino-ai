// Spooky UI style (spec spooky-ui-style, tasks 1.1 and 1.2): the optional `uiStyle` field of the profile.
// Only 'standard' and 'spooky' are accepted, on create and update; only the owner writes it.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc } from 'firebase/firestore';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, db, profile, seed, setup } from './helpers';
let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());
const path = `users/${OWNER}`;
describe('Profile uiStyle', () => {
  for (const style of ['standard', 'spooky']) {
    it(`'${style}' is accepted on create`, async () => {
      await env.clearFirestore();
      await assertSucceeds(setDoc(doc(db(env, 'owner'), path), profile(OWNER, { uiStyle: style })));
    });
    it(`'${style}' is accepted on update`, async () => {
      await seed(env);
      await assertSucceeds(updateDoc(doc(db(env, 'owner'), path), { uiStyle: style }));
    });
  }
  it('a profile without uiStyle is still accepted', async () => {
    await env.clearFirestore();
    await assertSucceeds(setDoc(doc(db(env, 'owner'), path), profile(OWNER)));
  });
  it('an unknown string is rejected on create and update', async () => {
    for (const bad of ['neon', '', 'Spooky', 'SPOOKY', ' spooky']) {
      await env.clearFirestore();
      await assertFails(setDoc(doc(db(env, 'owner'), path), profile(OWNER, { uiStyle: bad })));
      await seed(env);
      await assertFails(updateDoc(doc(db(env, 'owner'), path), { uiStyle: bad }));
    }
  });
  it('a value that is not a string is rejected on create and update', async () => {
    for (const bad of [1, true, null, ['spooky'], { v: 'spooky' }]) {
      await env.clearFirestore();
      await assertFails(setDoc(doc(db(env, 'owner'), path), profile(OWNER, { uiStyle: bad })));
      await seed(env);
      await assertFails(updateDoc(doc(db(env, 'owner'), path), { uiStyle: bad }));
    }
  });
  it('another user cannot write it, and a signed-out client cannot either', async () => {
    await seed(env);
    await assertFails(updateDoc(doc(db(env, 'other'), path), { uiStyle: 'spooky' }));
    await assertFails(updateDoc(doc(db(env, 'anon'), path), { uiStyle: 'spooky' }));
  });
});
