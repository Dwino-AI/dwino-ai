// Runs against the Firestore emulator (npm run test:emulator).
import { getFirestore } from 'firebase-admin/firestore';
import { initializeApp } from 'firebase-admin/app';
import { beforeEach, describe, expect, it } from 'vitest';
import { approveRequest, creditsToMicro, grantCredits, listPending, netOfShortfall, rejectRequest, shortfallSinceLastGrant } from './grants.js';

if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('run with npm run test:emulator');
const app = initializeApp({ projectId: 'demo-dwino' }, 'grants-test');
const db = getFirestore(app, 'default');
const WS = 'p-u1';

async function clear() {
  await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/demo-dwino/databases/default/documents`, { method: 'DELETE' });
}
async function seed(balance = 0) {
  await db.doc(`workspaces/${WS}`).set({ type: 'personal', ownerId: 'u1', name: 'Ada' });
  await db.doc(`workspaces/${WS}/balance/current`).set({ availableMicro: balance, lastEntryId: '' });
}
const request = (attempt = 1, extra: Record<string, unknown> = {}) =>
  db.doc(`creditRequests/${WS}`).set({ workspaceId: WS, requesterId: 'u1', purpose: 'Homework', status: 'pending', attempt, updatedAt: new Date(), createdAt: new Date(), ...extra });
const balance = async () => (await db.doc(`workspaces/${WS}/balance/current`).get()).data()!.availableMicro as number;
const entries = async () => (await db.collection(`workspaces/${WS}/ledger`).get()).docs.map((d) => d.id).sort();

beforeEach(async () => {
  await clear();
  await seed();
});

describe('operator credit tooling', () => {
  it('lists pending requests oldest first', async () => {
    await db.doc('creditRequests/p-a').set({ status: 'pending', attempt: 1, updatedAt: new Date(2000), requesterId: 'a', purpose: 'x' });
    await db.doc('creditRequests/p-b').set({ status: 'pending', attempt: 2, updatedAt: new Date(1000), requesterId: 'b', purpose: 'y' });
    await db.doc('creditRequests/p-c').set({ status: 'rejected', attempt: 1, updatedAt: new Date(500), requesterId: 'c', purpose: 'z' });
    expect((await listPending(db)).map((r) => r.workspaceId)).toEqual(['p-b', 'p-a']);
  });

  it('an approval raises the balance, writes one grant entry and marks the request, once per attempt', async () => {
    await request(1);
    const first = await approveRequest(db, WS, 5_000_000, { expectedAttempt: 1 });
    expect(first.applied).toBe(true);
    const again = await approveRequest(db, WS, 5_000_000);
    expect(again.applied).toBe(false);
    expect(await balance()).toBe(5_000_000);
    expect(await entries()).toEqual([`cr-${WS}-1:grant`]);
    const r = (await db.doc(`creditRequests/${WS}`).get()).data()!;
    expect([r.status, r.grantedMicro]).toEqual(['approved', 5_000_000]);
    const entry = (await db.doc(`workspaces/${WS}/ledger/cr-${WS}-1:grant`).get()).data()!;
    expect([entry.type, entry.reason, entry.actorId, entry.amountMicro, entry.balanceAfterMicro]).toEqual(['grant', 'grant_request', 'operator', 5_000_000, 5_000_000]);
  });

  it('concurrent approvals of the same attempt grant once', async () => {
    await request(1);
    await Promise.allSettled([approveRequest(db, WS, 1_000_000), approveRequest(db, WS, 1_000_000), approveRequest(db, WS, 1_000_000)]);
    expect(await balance()).toBe(1_000_000);
    expect(await entries()).toHaveLength(1);
  });

  it('a resubmission gets its own grant, and a stale attempt is refused', async () => {
    await request(1);
    await approveRequest(db, WS, 1_000_000);
    await request(2);
    await expect(approveRequest(db, WS, 1_000_000, { expectedAttempt: 1 })).rejects.toThrow(/attempt 2/);
    await approveRequest(db, WS, 2_000_000, { expectedAttempt: 2 });
    expect(await balance()).toBe(3_000_000);
    expect(await entries()).toEqual([`cr-${WS}-1:grant`, `cr-${WS}-2:grant`]);
  });

  it('a rejection writes the status and the note and grants nothing', async () => {
    await request(1);
    expect((await rejectRequest(db, WS, { note: 'Tell us more' })).applied).toBe(true);
    expect((await rejectRequest(db, WS)).applied).toBe(false);
    await expect(approveRequest(db, WS, 1_000_000)).rejects.toThrow(/rejected/);
    const r = (await db.doc(`creditRequests/${WS}`).get()).data()!;
    expect([r.status, r.decisionNote]).toEqual(['rejected', 'Tell us more']);
    expect(await balance()).toBe(0);
  });

  it('grants outside a request use their reason and are idempotent by id', async () => {
    await grantCredits(db, { workspaceId: WS, amountMicro: 700_000, reason: 'grant_promo', grantId: 'spring-2026' });
    await grantCredits(db, { workspaceId: WS, amountMicro: 700_000, reason: 'grant_promo', grantId: 'spring-2026' });
    expect(await balance()).toBe(700_000);
    const e = (await db.doc(`workspaces/${WS}/ledger/op-spring-2026:grant`).get()).data()!;
    expect(e.reason).toBe('grant_promo');
    await expect(grantCredits(db, { workspaceId: WS, amountMicro: 1, reason: 'grant_request' as never, grantId: 'x' })).rejects.toThrow();
    await expect(grantCredits(db, { workspaceId: WS, amountMicro: 0, reason: 'grant_adjustment', grantId: 'y' })).rejects.toThrow();
  });

  it('parses credit amounts exactly', () => {
    expect(creditsToMicro('5')).toBe(5_000_000);
    expect(creditsToMicro('0.000001')).toBe(1);
    expect(creditsToMicro('12.5')).toBe(12_500_000);
    expect(() => creditsToMicro('1.0000001')).toThrow();
    expect(() => creditsToMicro('-1')).toThrow();
  });
  it('sums the shortfalls recorded since the latest grant, and nets them off a new amount', async () => {
    const entry = (id: string, at: number, data: Record<string, unknown>) =>
      db.doc(`workspaces/${WS}/ledger/${id}`).set({ createdAt: new Date(at), ...data });
    await entry('old:settle', 1000, { type: 'settle', shortfallMicro: 700 });
    await entry('g1:grant', 2000, { type: 'grant' });
    await entry('a:settle', 3000, { type: 'settle', shortfallMicro: 120 });
    await entry('b:settle', 4000, { type: 'settle' });
    await entry('c:settle', 5000, { type: 'settle', shortfallMicro: 30 });
    expect(await shortfallSinceLastGrant(db, WS)).toBe(150);
    expect(netOfShortfall(1_000, 150)).toBe(850);
    expect(netOfShortfall(100, 150)).toBe(1);
  });
});
