// Property 65: Credit request lifecycle (task 10.14). Client actions go through the Security_Rules (the
// requester's own SDK), operator actions through the grant tooling (Admin SDK), against one emulator.
import { readFileSync } from 'node:fs';
import { assertFails, initializeTestEnvironment, type RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore as adminFirestore } from 'firebase-admin/firestore';
import { doc, getDoc, serverTimestamp, setDoc, updateDoc, writeBatch, type Firestore } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { approveRequest, grantCredits, rejectRequest } from './grants.js';

const UID = 'u1';
const WS = `p-${UID}`;
let env: RulesTestEnvironment;
// The client SDK of @firebase/rules-unit-testing uses the `(default)` database, so the Admin SDK uses it too here.
const admin = adminFirestore(initializeApp({ projectId: 'demo-dwino' }, 'p65'));

beforeAll(async () => {
  const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':');
  env = await initializeTestEnvironment({
    projectId: 'demo-dwino',
    firestore: { rules: readFileSync(new URL('../../../firestore.rules', import.meta.url), 'utf8'), host, port: Number(port) },
  });
});
afterAll(async () => env?.cleanup());

const client = (): Firestore =>
  env.authenticatedContext(UID, { email_verified: true, firebase: { sign_in_provider: 'password', identities: {} } }).firestore() as unknown as Firestore;

async function reset() {
  await env.clearFirestore();
  await admin.doc(`users/${UID}`).set({ uid: UID, displayName: 'Ada', birthYear: 2000, birthMonth: 1, onboardingComplete: true, schemaVersion: 1, createdAt: new Date() });
  await admin.doc('config/credits').set({ maxEntryMicro: 2_000_000, dailyRequests: 5, dailySpendMicro: 5_000_000 });
  await admin.doc(`workspaces/${WS}`).set({ type: 'personal', ownerId: UID, name: 'Ada', status: 'active', shardCount: 1, schemaVersion: 1 });
  await admin.doc(`workspaces/${WS}/members/${UID}`).set({ workspaceId: WS, userId: UID, role: 'owner', status: 'active' });
  await admin.doc(`workspaces/${WS}/balance/current`).set({ availableMicro: 0, lastEntryId: '', schemaVersion: 1 });
}

/** The app's submit (FirestoreCreditRequestRepository.submit) through the client SDK. */
async function submit(f: Firestore): Promise<boolean> {
  const ref = doc(f, `creditRequests/${WS}`);
  const snap = await getDoc(ref);
  const base = { workspaceId: WS, requesterId: UID, purpose: 'Homework', status: 'pending', schemaVersion: 1, updatedAt: serverTimestamp() };
  try {
    if (!snap.exists()) await setDoc(ref, { ...base, attempt: 1, createdAt: serverTimestamp() });
    else await setDoc(ref, { ...base, attempt: (snap.data().attempt as number) + 1, createdAt: snap.data().createdAt });
    return true;
  } catch {
    return false;
  }
}

type Op =
  | { kind: 'submit' }
  | { kind: 'approve'; amount: number; repeat: boolean }
  | { kind: 'reject' }
  | { kind: 'promo'; amount: number; id: number }
  | { kind: 'forge'; what: 'approve' | 'grantField' | 'raiseBalance' | 'grantEntry' | 'attemptJump' | 'pendingOverwrite' };

const op: fc.Arbitrary<Op> = fc.oneof(
  { weight: 3, arbitrary: fc.constant({ kind: 'submit' as const }) },
  { weight: 3, arbitrary: fc.record({ kind: fc.constant('approve' as const), amount: fc.integer({ min: 1, max: 3_000_000 }), repeat: fc.boolean() }) },
  { weight: 2, arbitrary: fc.constant({ kind: 'reject' as const }) },
  { weight: 1, arbitrary: fc.record({ kind: fc.constant('promo' as const), amount: fc.integer({ min: 1, max: 1_000_000 }), id: fc.integer({ min: 0, max: 2 }) }) },
  {
    weight: 2,
    arbitrary: fc.record({
      kind: fc.constant('forge' as const),
      what: fc.constantFrom('approve' as const, 'grantField' as const, 'raiseBalance' as const, 'grantEntry' as const, 'attemptJump' as const, 'pendingOverwrite' as const),
    }),
  },
);

async function forge(f: Firestore, what: Extract<Op, { kind: 'forge' }>['what']) {
  const ref = doc(f, `creditRequests/${WS}`);
  const current = (await getDoc(ref)).data();
  switch (what) {
    case 'approve':
      return assertFails(updateDoc(ref, { status: 'approved' }));
    case 'grantField':
      return assertFails(updateDoc(ref, { grantedMicro: 9, decisionNote: 'x' }));
    case 'raiseBalance':
      return assertFails(updateDoc(doc(f, `workspaces/${WS}/balance/current`), { availableMicro: 99_000_000 }));
    case 'grantEntry':
      return assertFails(
        writeBatch(f)
          .set(doc(f, `workspaces/${WS}/ledger/x:grant`), { type: 'grant', amountMicro: 5, balanceAfterMicro: 5, reason: 'grant_request', requestId: 'x', actorId: UID, createdAt: serverTimestamp() })
          .update(doc(f, `workspaces/${WS}/balance/current`), { availableMicro: 5, lastEntryId: 'x:grant' })
          .commit(),
      );
    case 'attemptJump':
      if (!current || current.status === 'pending') return;
      return assertFails(setDoc(ref, { ...current, status: 'pending', attempt: current.attempt + 2, updatedAt: serverTimestamp() }));
    case 'pendingOverwrite':
      if (!current || current.status !== 'pending') return;
      return assertFails(setDoc(ref, { ...current, attempt: current.attempt + 1, updatedAt: serverTimestamp() }));
  }
}

describe('Feature: dwino-ai-platform, Property 65: Credit request lifecycle', () => {
  it('holds for submissions, decisions, repeated grant runs and forged client writes', async () => {
    let approvals = 0;
    let resubmissions = 0;
    await fc.assert(
      fc.asyncProperty(fc.array(op, { minLength: 1, maxLength: 12 }), async (ops) => {
        await reset();
        const f = client();
        let expectedBalance = 0;
        let expectedAttempt = 0;
        let status: string | undefined;
        const approvedAttempts = new Set<number>();
        const promos = new Set<number>();
        for (const o of ops) {
          if (o.kind === 'submit') {
            const ok = await submit(f);
            // Accepted exactly when there is no request yet or the last one was decided.
            expect(ok).toBe(status === undefined || status !== 'pending');
            if (ok) {
              if (expectedAttempt > 0) resubmissions++;
              expectedAttempt++;
              status = 'pending';
            }
          } else if (o.kind === 'approve') {
            const runs = o.repeat ? 2 : 1;
            for (let i = 0; i < runs; i++) {
              try {
                const r = await approveRequest(admin, WS, o.amount);
                if (r.applied) {
                  expect(approvedAttempts.has(r.attempt)).toBe(false);
                  approvedAttempts.add(r.attempt);
                  expectedBalance += o.amount;
                  approvals++;
                  status = 'approved';
                }
              } catch {
                expect(status === 'pending').toBe(false); // only a pending request can be approved
              }
            }
          } else if (o.kind === 'reject') {
            try {
              const r = await rejectRequest(admin, WS, { note: 'More detail' });
              if (r.applied) status = 'rejected';
            } catch {
              expect(status === 'pending').toBe(false);
            }
          } else if (o.kind === 'promo') {
            const r = await grantCredits(admin, { workspaceId: WS, amountMicro: o.amount, reason: 'grant_promo', grantId: `p${o.id}` });
            expect(r.applied).toBe(!promos.has(o.id));
            if (r.applied) expectedBalance += o.amount;
            promos.add(o.id);
          } else {
            await forge(f, o.what);
          }
          // Invariants after every step.
          const request = (await admin.doc(`creditRequests/${WS}`).get()).data();
          expect(request?.status).toBe(status);
          if (request) expect(request.attempt).toBe(expectedAttempt);
          const balance = (await admin.doc(`workspaces/${WS}/balance/current`).get()).data()!.availableMicro;
          expect(balance).toBe(expectedBalance);
          const ledger = (await admin.collection(`workspaces/${WS}/ledger`).get()).docs;
          const requestGrants = ledger.filter((d) => d.data().reason === 'grant_request');
          expect(requestGrants.map((d) => d.id).sort()).toEqual([...approvedAttempts].sort().map((a) => `cr-${WS}-${a}:grant`));
          expect(ledger.every((d) => d.data().actorId === 'operator')).toBe(true); // no client-created grant entry
          expect(ledger.reduce((s, d) => s + (d.data().amountMicro as number), 0)).toBe(balance);
        }
      }),
      { numRuns: 25 },
    );
    expect(approvals).toBeGreaterThan(3);
    expect(resubmissions).toBeGreaterThan(0);
  }, 300_000);
});
