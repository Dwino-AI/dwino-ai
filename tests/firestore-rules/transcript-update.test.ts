// Transcripts of a Student_Turn are written by the owner after the session ended too, so without the write lease.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { Timestamp, doc, setDoc, updateDoc } from 'firebase/firestore';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';
import { asAdmin, db, event, seed, setup } from './helpers';
let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());
beforeEach(async () => {
  await seed(env);
  await asAdmin(env, async (a) => {
    // The lease has expired and another kind of event exists.
    await updateDoc(doc(a, 'sessions/s1'), { lease: { deviceId: 'd1', expiresAt: Timestamp.fromMillis(Date.now() - 60_000) } });
    await setDoc(doc(a, 'sessions/s1/events/0000000002'), { ...event(2, { kind: 'tutor_reply' }), createdAt: Timestamp.now() });
  });
});
const ev = (actor: 'owner' | 'other', id: string) => doc(db(env, actor), `sessions/s1/events/${id}`);
describe('transcript update without a lease', () => {
  it('lets the owner write the transcript and its status after the lease expired', async () => {
    await assertSucceeds(updateDoc(ev('owner', '0000000001'), { transcript: 'hello', transcriptStatus: 'done' }));
  });
  it('still limits the change to the transcript fields of a student turn', async () => {
    await assertFails(updateDoc(ev('owner', '0000000001'), { seq: 9 }));
    await assertFails(updateDoc(ev('owner', '0000000001'), { transcript: 'x', kind: 'tutor_reply' }));
    await assertFails(updateDoc(ev('owner', '0000000002'), { transcript: 'x', transcriptStatus: 'done' }));
  });
  it('denies another user', async () => {
    await assertFails(updateDoc(ev('other', '0000000001'), { transcript: 'x', transcriptStatus: 'done' }));
  });
});
