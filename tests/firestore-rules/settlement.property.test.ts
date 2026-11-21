// Property 51: Client settlement conserves credits (task 10.7, Requirements 10 and 52).
// The Client_Settlement of the app (`ClientCreditService.settle`, Dart) is ported here as `clientSettle` and run
// against the emulator WITH the Security_Rules, with repeated, concurrent and interleaved settlements from two
// devices of one user and operator grants in between. The Dart side is tested with the same plan function in
// `test/core/credits`.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp,
  collection,
  doc,
  getDocs,
  runTransaction,
  serverTimestamp,
  setDoc,
  type Firestore,
} from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { LIMITS, OWNER, WS, asAdmin, db, profile, setup, today } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

interface Settlement {
  requestId: string;
  cost: number;
  maxCost: number;
}
interface Result {
  charged: number;
  balanceAfter: number;
  alreadySettled: boolean;
}
const OVERRUN_PCT = 25;

/** `planSettlement` of the Dart client: the cost limited to the balance, the overrun cap, the entry maximum and the daily spend. */
function plan(s: Settlement, balance: number, usage: { requests: number; spentMicro: number } | undefined) {
  const overrunLimit = Math.ceil((s.maxCost * (100 + OVERRUN_PCT)) / 100);
  let charged = Math.max(0, Math.min(s.cost, overrunLimit, balance, LIMITS.maxEntryMicro));
  const room = LIMITS.dailySpendMicro - (usage?.spentMicro ?? 0);
  charged = Math.max(0, Math.min(charged, room));
  const countUsage = charged > 0 && (usage?.requests ?? 0) + 1 <= LIMITS.dailyRequests;
  return { charged, countUsage };
}

/** The Client_Settlement transaction of the app. */
async function clientSettle(f: Firestore, s: Settlement): Promise<Result> {
  const entryId = `${s.requestId}:settle`;
  const entryRef = doc(f, `workspaces/${WS}/ledger/${entryId}`);
  const balanceRef = doc(f, `workspaces/${WS}/balance/current`);
  const usageRef = doc(f, `workspaces/${WS}/usage/${today()}~${OWNER}`);
  return runTransaction(f, async (tx) => {
    const existing = await tx.get(entryRef);
    if (existing.exists()) {
      const e = existing.data();
      return { charged: -e.amountMicro, balanceAfter: e.balanceAfterMicro, alreadySettled: true };
    }
    const balance = (await tx.get(balanceRef)).data()?.availableMicro ?? 0;
    const usageSnap = await tx.get(usageRef);
    const usage = usageSnap.exists() ? (usageSnap.data() as { requests: number; spentMicro: number }) : undefined;
    const p = plan(s, balance, usage);
    if (p.charged === 0) return { charged: 0, balanceAfter: balance, alreadySettled: false };
    const after = balance - p.charged;
    tx.set(entryRef, {
      type: 'settle',
      amountMicro: -p.charged,
      balanceAfterMicro: after,
      reason: 'tutor_turn',
      requestId: s.requestId,
      actorId: OWNER,
      createdAt: serverTimestamp(),
    });
    tx.update(balanceRef, { availableMicro: after, lastEntryId: entryId, updatedAt: serverTimestamp() });
    if (p.countUsage) {
      if (!usage) {
        tx.set(usageRef, {
          uid: OWNER,
          day: today(),
          requests: 1,
          spentMicro: p.charged,
          expireAt: Timestamp.fromMillis(Date.now() + 90 * 86_400_000),
        });
      } else {
        tx.update(usageRef, { requests: usage.requests + 1, spentMicro: usage.spentMicro + p.charged });
      }
    }
    return { charged: p.charged, balanceAfter: after, alreadySettled: false };
  });
}

/** An operator grant (Admin SDK path: outside the rules). */
async function grant(n: number, amount: number) {
  await asAdmin(env, async (f) => {
    const balanceRef = doc(f, `workspaces/${WS}/balance/current`);
    await runTransaction(f, async (tx) => {
      const balance = (await tx.get(balanceRef)).data()!.availableMicro as number;
      tx.set(doc(f, `workspaces/${WS}/ledger/g${n}:grant`), {
        type: 'grant',
        amountMicro: amount,
        balanceAfterMicro: balance + amount,
        reason: 'grant_request',
        requestId: `g${n}`,
        actorId: 'operator',
        createdAt: Timestamp.now(),
      });
      tx.update(balanceRef, { availableMicro: balance + amount, lastEntryId: `g${n}:grant` });
    });
  });
}

async function resetWorkspace() {
  await env.clearFirestore();
  await asAdmin(env, async (f) => {
    await setDoc(doc(f, 'config/credits'), LIMITS);
    await setDoc(doc(f, `users/${OWNER}`), profile(OWNER));
    await setDoc(doc(f, `workspaces/${WS}`), { type: 'personal', ownerId: OWNER, name: 'Ada', status: 'active', shardCount: 1, schemaVersion: 1 });
    await setDoc(doc(f, `workspaces/${WS}/members/${OWNER}`), { workspaceId: WS, userId: OWNER, role: 'owner', status: 'active' });
    await setDoc(doc(f, `workspaces/${WS}/balance/current`), { availableMicro: 0, lastEntryId: '', schemaVersion: 1 });
  });
}

async function state() {
  return asAdmin(env, async (f) => {
    const balance = (await getDocs(collection(f, `workspaces/${WS}/balance`))).docs[0].data().availableMicro as number;
    const entries = (await getDocs(collection(f, `workspaces/${WS}/ledger`))).docs.map((d) => ({ id: d.id, ...d.data() }) as { id: string; type: string; amountMicro: number; requestId: string });
    return { balance, entries };
  });
}

type Command =
  | { kind: 'grant'; amount: number }
  | { kind: 'settle'; device: 0 | 1; id: number; cost: number; max: number }
  | { kind: 'pair'; a: { id: number; cost: number; max: number }; b: { id: number; cost: number; max: number } };

const settlement = fc.record({ id: fc.integer({ min: 0, max: 4 }), cost: fc.integer({ min: 0, max: 3_000_000 }), max: fc.integer({ min: 0, max: 2_000_000 }) });
const command: fc.Arbitrary<Command> = fc.oneof(
  fc.record({ kind: fc.constant('grant' as const), amount: fc.integer({ min: 1, max: 4_000_000 }) }),
  fc.record({ kind: fc.constant('settle' as const), device: fc.constantFrom<0 | 1>(0, 1), id: fc.integer({ min: 0, max: 4 }), cost: fc.integer({ min: 0, max: 3_000_000 }), max: fc.integer({ min: 0, max: 2_000_000 }) }),
  fc.record({ kind: fc.constant('pair' as const), a: settlement, b: settlement }),
);

describe('Feature: dwino-ai-platform, Property 51: Client settlement conserves credits', () => {
  it('holds for repeated, concurrent and interleaved settlements', async () => {
    let grants = 0;
    let charges = 0; // Guards against a vacuous run: debits must actually happen.
    let repeats = 0;
    await fc.assert(
      fc.asyncProperty(fc.array(command, { minLength: 1, maxLength: 12 }), async (commands) => {
        await resetWorkspace();
        const devices = [db(env, 'owner'), db(env, 'owner')];
        const first = new Map<string, Result>(); // the first result per Request_Id
        let granted = 0;
        const run = async (device: Firestore, c: { id: number; cost: number; max: number }) => {
          const requestId = `r${c.id}`;
          let result: Result;
          try {
            result = await clientSettle(device, { requestId, cost: c.cost, maxCost: c.max });
          } catch {
            return; // A contended or rejected attempt writes nothing; the invariants below still have to hold.
          }
          if (result.charged > 0 && !result.alreadySettled) charges++;
          const earlier = first.get(requestId);
          if (earlier && earlier.charged > 0) {
            // A repeated settlement of a charged Request_Id returns the first result and changes nothing.
            repeats++;
            expect(result.alreadySettled).toBe(true);
            expect(result.charged).toBe(earlier.charged);
          }
          if (!earlier || earlier.charged === 0) first.set(requestId, result);
        };
        for (const c of commands) {
          if (c.kind === 'grant') {
            await grant(grants++, c.amount);
            granted += c.amount;
          } else if (c.kind === 'settle') {
            await run(devices[c.device], c);
          } else {
            await Promise.all([run(devices[0], c.a), run(devices[1], c.b)]);
          }
          const { balance, entries } = await state();
          const debits = entries.filter((e) => e.type === 'settle');
          // The balance never goes below zero.
          expect(balance).toBeGreaterThanOrEqual(0);
          // Each Request_Id produces at most one debit entry.
          expect(new Set(debits.map((e) => e.requestId)).size).toBe(debits.length);
          // Grants minus debits equal the balance after every step.
          const granted2 = entries.filter((e) => e.type === 'grant').reduce((s, e) => s + e.amountMicro, 0);
          expect(granted2).toBe(granted);
          expect(granted2 + debits.reduce((s, e) => s + e.amountMicro, 0)).toBe(balance);
        }
      }),
      { numRuns: 25 },
    );
    expect(charges).toBeGreaterThan(10);
    expect(repeats).toBeGreaterThan(0);
  }, 240_000);
});
