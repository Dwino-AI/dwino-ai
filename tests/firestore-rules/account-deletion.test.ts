// Property 45, rules half (task 10.11): every step of FirestoreAccountDeletionService (Dart) is allowed by the
// Security_Rules once `deletionPending` is set, in any order of interruption, and nothing of another user is touched.
// `deleteAccount` is a port of the service's steps; the Dart property test runs the service itself.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails } from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
  where,
  writeBatch,
  type Firestore,
} from 'firebase/firestore';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OTHER, OWNER, WS, asAdmin, db, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

async function deleteCollection(f: Firestore, path: string, batchSize = 2) {
  for (;;) {
    const snap = await getDocs(query(collection(f, path), limit(batchSize)));
    if (snap.empty) return;
    const batch = writeBatch(f);
    snap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
}
async function deleteIfExists(f: Firestore, path: string) {
  const ref = doc(f, path);
  if ((await getDoc(ref)).exists()) await deleteDoc(ref);
}

/** The steps of the Dart service, in order. [stopAfter] simulates an interruption after that many steps. */
async function deleteAccount(f: Firestore, uid: string, stopAfter = Infinity) {
  const wid = `p-${uid}`;
  let profileExists = true;
  const steps: (() => Promise<void>)[] = [
    async () => {
      const profile = doc(f, `users/${uid}`);
      const snap = await getDoc(profile);
      profileExists = snap.exists();
      if (snap.exists() && snap.data().deletionPending !== true) await updateDoc(profile, { deletionPending: true, updatedAt: serverTimestamp() });
    },
    async () => {
      for (;;) {
        const sessions = await getDocs(query(collection(f, 'sessions'), where('ownerId', '==', uid), orderBy('updatedAt'), limit(25)));
        if (sessions.empty) break;
        for (const s of sessions.docs) {
          await deleteCollection(f, `sessions/${s.id}/events`);
          await deleteDoc(s.ref);
          await deleteIfExists(f, `sessionSummaries/${s.id}`);
        }
      }
      for (;;) {
        const sums = await getDocs(query(collection(f, 'sessionSummaries'), where('ownerId', '==', uid), orderBy('updatedAt'), limit(2)));
        if (sums.empty) break;
        const batch = writeBatch(f);
        sums.docs.forEach((d) => batch.delete(d.ref));
        await batch.commit();
      }
    },
    async () => {
      for (const name of ['memory', 'companionResults', 'tombstones', 'consents']) await deleteCollection(f, `users/${uid}/${name}`);
    },
    async () => {
      if (!profileExists) return;
      // The owner can list these only while the workspace document exists; a resumed run finds them refused.
      try {
        for (const name of ['ledger', 'usage', 'balance']) await deleteCollection(f, `workspaces/${wid}/${name}`);
      } catch (e) {
        if (!/permission|PERMISSION|insufficient/.test(String(e))) throw e;
      }
      await deleteIfExists(f, `creditRequests/${wid}`);
      await deleteDoc(doc(f, `workspaces/${wid}/members/${uid}`));
      await deleteDoc(doc(f, `workspaces/${wid}`));
    },
    async () => (profileExists ? deleteIfExists(f, `users/${uid}`) : undefined),
  ];
  for (const [i, step] of steps.entries()) {
    if (i >= stopAfter) return;
    await step();
  }
}

async function owned(uid: string): Promise<string[]> {
  return asAdmin(env, async (a) => {
    const out: string[] = [];
    const wid = `p-${uid}`;
    for (const path of [`users/${uid}/consents`, `users/${uid}/memory`, `users/${uid}/companionResults`, `users/${uid}/tombstones`, `workspaces/${wid}/members`, `workspaces/${wid}/balance`, `workspaces/${wid}/ledger`, `workspaces/${wid}/usage`]) {
      (await getDocs(collection(a, path))).docs.forEach((d) => out.push(d.ref.path));
    }
    for (const path of [`users/${uid}`, `workspaces/${wid}`, `creditRequests/${wid}`]) if ((await getDoc(doc(a, path))).exists()) out.push(path);
    for (const c of ['sessions', 'sessionSummaries']) {
      for (const d of (await getDocs(query(collection(a, c), where('ownerId', '==', uid)))).docs) {
        out.push(d.ref.path);
        (await getDocs(collection(a, `${d.ref.path}/events`))).docs.forEach((e) => out.push(e.ref.path));
      }
    }
    return out;
  });
}

describe('Feature: dwino-ai-platform, Property 45: Account deletion completeness (rules)', () => {
  it('every step is allowed after the marker, and the user keeps nothing', async () => {
    await seed(env);
    const before = await owned(OTHER);
    await deleteAccount(db(env, 'owner'), OWNER);
    expect(await owned(OWNER)).toEqual([]);
    expect(await owned(OTHER)).toEqual(before);
  });

  it('can be interrupted after any step and resumed, and a repeated run changes nothing', async () => {
    for (let stop = 1; stop <= 5; stop++) {
      await seed(env);
      const f = db(env, 'owner');
      await deleteAccount(f, OWNER, stop);
      await deleteAccount(f, OWNER); // the next start
      await deleteAccount(f, OWNER); // and once more
      expect(await owned(OWNER), `interrupted after ${stop}`).toEqual([]);
    }
  });

  it('works without a credit request, and after the profile is already gone', async () => {
    await seed(env);
    await asAdmin(env, async (a) => deleteDoc(doc(a, `creditRequests/${WS}`)));
    const f = db(env, 'owner');
    await deleteAccount(f, OWNER, 4);
    await asAdmin(env, async (a) => deleteDoc(doc(a, `users/${OWNER}`)));
    await deleteAccount(f, OWNER);
    expect(await owned(OWNER)).toEqual([]);
  });

  it('is refused before the marker is set', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertFails(deleteDoc(doc(f, `workspaces/${WS}/ledger/r0:settle`)));
    await assertFails(deleteDoc(doc(f, `users/${OWNER}`)));
  });

  it('a user who stopped before the profile existed can still remove the consent records', async () => {
    await seed(env);
    await asAdmin(env, async (a) => {
      await deleteDoc(doc(a, `users/${OWNER}`));
    });
    const f = db(env, 'owner');
    await deleteCollection(f, `users/${OWNER}/consents`);
    expect((await owned(OWNER)).filter((p) => p.includes('/consents/'))).toEqual([]);
    // With a profile, consent records can be deleted only after the marker.
    await seed(env);
    await assertFails(deleteDoc(doc(f, `users/${OWNER}/consents/c1`)));
  });
});
