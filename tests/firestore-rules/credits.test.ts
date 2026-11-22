// Emulator tests of every credit transition of the public beta (task 9.6, Requirements 17 and 52).
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
  type Firestore,
} from 'firebase/firestore';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  LIMITS,
  OTHER,
  OWNER,
  START_BALANCE,
  WS,
  asAdmin,
  creditRequest,
  db,
  ledgerDebit,
  profile,
  seed,
  setup,
  today,
} from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

const balanceRef = (f: Firestore, ws = WS) => doc(f, `workspaces/${ws}/balance/current`);
const usageRef = (f: Firestore, uid = OWNER) => doc(f, `workspaces/${WS}/usage/${today()}~${uid}`);

/** The Client_Settlement: ledger entry, balance and usage in one batch. */
function settle(f: Firestore, requestId: string, amount: number, from: number, usage: { requests: number; spentMicro: number }) {
  const after = from - amount;
  const id = `${requestId}:settle`;
  return writeBatch(f)
    .set(doc(f, `workspaces/${WS}/ledger/${id}`), ledgerDebit(requestId, amount, after))
    .update(balanceRef(f), { availableMicro: after, lastEntryId: id, updatedAt: serverTimestamp() })
    .update(usageRef(f), { requests: usage.requests + 1, spentMicro: usage.spentMicro + amount })
    .commit();
}

describe('balance creation', () => {
  it('a Personal_Workspace is created once after onboarding, with a zero balance only', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await asAdmin(env, async (a) => {
      for (const p of [`workspaces/${WS}/balance/current`, `workspaces/${WS}/members/${OWNER}`, `workspaces/${WS}`]) {
        await deleteDoc(doc(a, p));
      }
    });
    const ws = { type: 'personal', ownerId: OWNER, name: 'Ada', status: 'active', shardCount: 1, schemaVersion: 1 };
    const member = { workspaceId: WS, userId: OWNER, role: 'owner', status: 'active' };
    const batch = (available: number) =>
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}`), ws)
        .set(doc(f, `workspaces/${WS}/members/${OWNER}`), member)
        .set(balanceRef(f), { availableMicro: available, lastEntryId: '', schemaVersion: 1 })
        .commit();
    await assertFails(batch(5_000_000));
    await assertSucceeds(batch(0));
    // A second run is an update of existing documents and is rejected; the app checks first.
    await assertFails(batch(0));
  });

  it('a workspace cannot be created before onboarding completes or while deletion is pending', async () => {
    for (const change of [{ onboardingComplete: false }, { deletionPending: true }]) {
      await seed(env);
      await asAdmin(env, async (a) => {
        await deleteDoc(doc(a, `workspaces/${WS}`));
        await updateDoc(doc(a, `users/${OWNER}`), change);
      });
      const f = db(env, 'owner');
      await assertFails(
        setDoc(doc(f, `workspaces/${WS}`), { type: 'personal', ownerId: OWNER, name: 'A', status: 'active', shardCount: 1, schemaVersion: 1 }),
      );
    }
  });

  it('no client path raises a balance', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertFails(updateDoc(balanceRef(f), { availableMicro: START_BALANCE + 1 }));
    // Not even with a grant entry: grants are operator writes.
    const grant = { ...ledgerDebit('g1', 0, START_BALANCE + 5), type: 'grant', amountMicro: 5, reason: 'grant_request' };
    await assertFails(setDoc(doc(f, `workspaces/${WS}/ledger/g1:grant`), grant));
    await assertFails(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/g1:grant`), grant)
        .update(balanceRef(f), { availableMicro: START_BALANCE + 5, lastEntryId: 'g1:grant' })
        .commit(),
    );
  });
});

describe('debits', () => {
  it('a decrease with a matching entry is accepted, and the same request id cannot be replayed', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertSucceeds(settle(f, 'r1', 1000, START_BALANCE, { requests: 1, spentMicro: 1 }));
    expect((await asAdmin(env, (a) => getDoc(balanceRef(a)))).get('availableMicro')).toBe(START_BALANCE - 1000);
    await assertFails(settle(f, 'r1', 1000, START_BALANCE - 1000, { requests: 2, spentMicro: 1001 }));
  });

  it('a settled turn bundle carries its parts, within the size bound, and still counts one request', async () => {
    await seed(env);
    const f = db(env, 'owner');
    const parts = [
      { reason: 'tutor_turn', amountMicro: 600, modelId: 'm' },
      { reason: 'tts', amountMicro: 400, modelId: 't' },
    ];
    const entry = { ...ledgerDebit('turn1', 1000, START_BALANCE - 1000), parts };
    await assertSucceeds(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/turn1:settle`), entry)
        .update(balanceRef(f), { availableMicro: START_BALANCE - 1000, lastEntryId: 'turn1:settle', updatedAt: serverTimestamp() })
        .update(usageRef(f), { requests: 2, spentMicro: 1001 })
        .commit(),
    );
    const tooMany = { ...ledgerDebit('turn2', 10, START_BALANCE - 1010), parts: Array.from({ length: 41 }, () => parts[0]) };
    await assertFails(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/turn2:settle`), tooMany)
        .update(balanceRef(f), { availableMicro: START_BALANCE - 1010, lastEntryId: 'turn2:settle', updatedAt: serverTimestamp() })
        .update(usageRef(f), { requests: 3, spentMicro: 1011 })
        .commit(),
    );
    const notAList = { ...ledgerDebit('turn3', 10, START_BALANCE - 1010), parts: 'x' };
    await assertFails(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/turn3:settle`), notAList)
        .update(balanceRef(f), { availableMicro: START_BALANCE - 1010, lastEntryId: 'turn3:settle', updatedAt: serverTimestamp() })
        .update(usageRef(f), { requests: 3, spentMicro: 1011 })
        .commit(),
    );
  });
  it('a decrease without an entry, with a mismatched amount, by another actor or below zero is rejected', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertFails(updateDoc(balanceRef(f), { availableMicro: START_BALANCE - 10 }));
    await assertFails(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/r2:settle`), ledgerDebit('r2', 5, START_BALANCE - 5))
        .update(balanceRef(f), { availableMicro: START_BALANCE - 10, lastEntryId: 'r2:settle' })
        .commit(),
    );
    await assertFails(
      writeBatch(f)
        .set(doc(f, `workspaces/${WS}/ledger/r3:settle`), ledgerDebit('r3', 10, START_BALANCE - 10, OTHER))
        .update(balanceRef(f), { availableMicro: START_BALANCE - 10, lastEntryId: 'r3:settle' })
        .commit(),
    );
    await seed(env, { balance: 500 });
    await assertFails(settle(db(env, 'owner'), 'r4', 600, 500, { requests: 1, spentMicro: 1 }));
  });

  it('an entry larger than the maximum entry is rejected', async () => {
    await seed(env);
    await assertFails(settle(db(env, 'owner'), 'r5', LIMITS.maxEntryMicro + 1, START_BALANCE, { requests: 1, spentMicro: 1 }));
  });

  it('the daily request and spend caps hold', async () => {
    await seed(env);
    const f = db(env, 'owner');
    let balance = START_BALANCE;
    let usage = { requests: 1, spentMicro: 1 };
    for (let i = 0; i < LIMITS.dailyRequests - 1; i++) {
      await assertSucceeds(settle(f, `c${i}`, 10, balance, usage));
      balance -= 10;
      usage = { requests: usage.requests + 1, spentMicro: usage.spentMicro + 10 };
    }
    await assertFails(settle(f, 'over', 10, balance, usage));

    await seed(env);
    await asAdmin(env, (a) => updateDoc(usageRef(a), { spentMicro: LIMITS.dailySpendMicro - 100 }));
    await assertFails(settle(db(env, 'owner'), 'spend', 200, START_BALANCE, { requests: 1, spentMicro: LIMITS.dailySpendMicro - 100 }));
  });

  it('two devices settling at once never lose an update and never debit twice', async () => {
    await seed(env);
    await asAdmin(env, (a) => deleteDoc(usageRef(a)));
    const devices = [db(env, 'owner'), db(env, 'owner')];
    const run = (f: Firestore, rid: string, amount: number) =>
      runTransaction(f, async (tx) => {
        const entry = doc(f, `workspaces/${WS}/ledger/${rid}:settle`);
        if ((await tx.get(entry)).exists()) return;
        const b = (await tx.get(balanceRef(f))).get('availableMicro') as number;
        const u = await tx.get(usageRef(f));
        tx.set(entry, ledgerDebit(rid, amount, b - amount));
        tx.update(balanceRef(f), { availableMicro: b - amount, lastEntryId: `${rid}:settle` });
        if (u.exists()) {
          tx.update(usageRef(f), { requests: u.get('requests') + 1, spentMicro: u.get('spentMicro') + amount });
        } else {
          tx.set(usageRef(f), { uid: OWNER, day: today(), requests: 1, spentMicro: amount, expireAt: new Date() });
        }
      });
    // The emulator rejects a transaction that contends on the same documents instead of retrying it (rule reads
    // under its locks fail). The app keeps a rejected settlement and replays it, so the test does the same.
    const results = await Promise.allSettled([run(devices[0], 'a', 100), run(devices[1], 'b', 200)]);
    for (const [i, r] of results.entries()) {
      if (r.status === 'rejected') await run(devices[i], i === 0 ? 'a' : 'b', i === 0 ? 100 : 200);
    }
    // Replaying an already settled request changes nothing.
    await run(devices[0], 'a', 100);
    const b = await asAdmin(env, (a) => getDoc(balanceRef(a)));
    expect(b.get('availableMicro')).toBe(START_BALANCE - 300);
    const u = await asAdmin(env, (a) => getDoc(usageRef(a)));
    expect(u.get('requests')).toBe(2);
  });
});

describe('credit requests', () => {
  const ref = (f: Firestore) => doc(f, `creditRequests/${WS}`);

  it('a request is created only as pending with attempt 1', async () => {
    await seed(env);
    await asAdmin(env, (a) => deleteDoc(ref(a)));
    const f = db(env, 'owner');
    await assertFails(setDoc(ref(f), creditRequest({ status: 'approved' })));
    await assertFails(setDoc(ref(f), creditRequest({ attempt: 2 })));
    await assertFails(setDoc(ref(f), creditRequest({ grantedMicro: 5 })));
    await assertSucceeds(setDoc(ref(f), creditRequest()));
  });

  it('a resubmission is allowed only after a decision, as a clean pending document with attempt + 1', async () => {
    await seed(env);
    const f = db(env, 'owner');
    const createdAt = (await asAdmin(env, (a) => getDoc(ref(a)))).get('createdAt');
    await assertFails(setDoc(ref(f), { ...creditRequest({ attempt: 3 }), createdAt }));
    await assertFails(setDoc(ref(f), { ...creditRequest({ attempt: 2 }), createdAt, decisionNote: 'kept' }));
    await assertSucceeds(setDoc(ref(f), { ...creditRequest({ attempt: 2 }), createdAt }));
    // Now pending again: no second resubmission and no client decision.
    await assertFails(setDoc(ref(f), { ...creditRequest({ attempt: 3 }), createdAt }));
    await assertFails(updateDoc(ref(f), { status: 'approved' }));
    await assertFails(updateDoc(ref(f), { grantedMicro: 1_000_000 }));
  });

  it('only a user who may request credits can create one', async () => {
    await seed(env);
    await asAdmin(env, async (a) => {
      await deleteDoc(ref(a));
      await setDoc(doc(a, `users/${OWNER}`), profile(OWNER, { onboardingComplete: false }));
    });
    await assertFails(setDoc(ref(db(env, 'owner')), creditRequest()));
    await assertFails(setDoc(doc(db(env, 'other'), `creditRequests/${WS}`), creditRequest({ requesterId: OTHER })));
  });
});

describe('account deletion', () => {
  it('deletionPending only moves from false to true, and deletes need the marker', async () => {
    await seed(env);
    const f = db(env, 'owner');
    await assertFails(deleteDoc(doc(f, `users/${OWNER}`)));
    await assertFails(deleteDoc(doc(f, `workspaces/${WS}/ledger/r0:settle`)));
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}`), { deletionPending: true }));
    await assertFails(updateDoc(doc(f, `users/${OWNER}`), { deletionPending: false }));
    // While deletion is pending no debit is accepted.
    await assertFails(settle(f, 'late', 10, START_BALANCE, { requests: 1, spentMicro: 1 }));
    for (const p of [
      `workspaces/${WS}/ledger/r0:settle`,
      `workspaces/${WS}/usage/${today()}~${OWNER}`,
      `workspaces/${WS}/balance/current`,
      `workspaces/${WS}/members/${OWNER}`,
      `workspaces/${WS}`,
      `users/${OWNER}/consents/c1`,
      `users/${OWNER}/tombstones/t1`,
      `creditRequests/${WS}`,
      `users/${OWNER}`,
    ]) {
      await assertSucceeds(deleteDoc(doc(f, p)));
    }
  });
});
