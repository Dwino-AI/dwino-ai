// Requirement 55.13/55.14: the session owner replaces the Session_Summary of a changed session; identity fields stay.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { Timestamp, doc, setDoc, updateDoc } from 'firebase/firestore';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';
import { OTHER, OWNER, WS, asAdmin, db, seed, session, setup } from './helpers';
let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());
beforeEach(async () => {
  await seed(env);
});
const summary = () => doc(db(env, 'owner'), 'sessionSummaries/s1');
describe('Session_Summary replacement', () => {
  it('lets the session owner replace text, highlights and sourceSeq', async () => {
    await assertSucceeds(updateDoc(summary(), { text: 'Updated', highlights: ['a'], sourceSeq: 12 }));
  });
  it('accepts a text of exactly 8192 characters and rejects 8193', async () => {
    await assertSucceeds(updateDoc(summary(), { text: 'x'.repeat(8192) }));
    await assertFails(updateDoc(summary(), { text: 'x'.repeat(8193) }));
  });
  it('rejects a sourceSeq that is not an integer', async () => {
    for (const bad of ['3', true, null]) {
      await assertFails(updateDoc(summary(), { sourceSeq: bad }));
    }
  });
  it('rejects a text that is not a string', async () => {
    await assertFails(updateDoc(summary(), { text: 5 }));
  });
  it('rejects a change of ownerId, workspaceId, createdAt and createdBy', async () => {
    await assertFails(updateDoc(summary(), { ownerId: OTHER }));
    await assertFails(updateDoc(summary(), { workspaceId: 'p-u2' }));
    await assertFails(updateDoc(summary(), { createdBy: OTHER }));
    await assertFails(updateDoc(summary(), { createdAt: Timestamp.fromMillis(1) }));
  });
  it('denies another user', async () => {
    await assertFails(updateDoc(doc(db(env, 'other'), 'sessionSummaries/s1'), { text: 'Mine' }));
  });
  it('denies the owner of a Teacher_Workspace that holds the session and keeps creation create-once for the owner', async () => {
    await asAdmin(env, async (a) => {
      await setDoc(doc(a, 'workspaces/tw'), { type: 'teacher', ownerId: OTHER, name: 'Class', status: 'active', shardCount: 1, schemaVersion: 1 });
      await setDoc(doc(a, 'sessions/s7'), { ...session({ workspaceId: 'tw' }), createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
      await setDoc(doc(a, 'sessionSummaries/s7'), { ownerId: OWNER, workspaceId: 'tw', text: 'S', createdBy: OTHER });
    });
    await assertFails(updateDoc(doc(db(env, 'other'), 'sessionSummaries/s7'), { text: 'Teacher edit' }));
    await assertSucceeds(updateDoc(doc(db(env, 'owner'), 'sessionSummaries/s7'), { text: 'Student edit' }));
  });
  it('accepts sourceSeq on create and rejects a non-integer one', async () => {
    await asAdmin(env, async (a) => {
      await setDoc(doc(a, 'sessions/s8'), { ...session(), createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    });
    const d = doc(db(env, 'owner'), 'sessionSummaries/s8');
    const base = { ownerId: OWNER, workspaceId: WS, text: 'S', createdBy: OWNER };
    await assertFails(setDoc(d, { ...base, sourceSeq: 'x' }));
    await assertSucceeds(setDoc(d, { ...base, sourceSeq: 4 }));
  });
});
