import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { Bytes, Timestamp, doc, serverTimestamp, setDoc, type Firestore } from 'firebase/firestore';

export const PROJECT = 'demo-dwino';
export const OWNER = 'u1';
export const OTHER = 'u2';
export const WS = `p-${OWNER}`;
export const OTHER_WS = `p-${OTHER}`;
export const DEVICE = 'd1';
export const LIMITS = { maxEntryMicro: 2_000_000, dailyRequests: 5, dailySpendMicro: 5_000_000 };
export const START_BALANCE = 10_000_000;

export async function setup(): Promise<RulesTestEnvironment> {
  return initializeTestEnvironment({
    projectId: PROJECT,
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
}

export type Actor = 'anon' | 'unverified' | 'owner' | 'other' | 'google';

/** Firestore of an actor. Google identities count as verified without the email claim. */
export function db(env: RulesTestEnvironment, actor: Actor): Firestore {
  switch (actor) {
    case 'anon':
      return env.unauthenticatedContext().firestore() as unknown as Firestore;
    case 'unverified':
      return env
        .authenticatedContext(OWNER, { email_verified: false, firebase: { sign_in_provider: 'password', identities: {} } })
        .firestore() as unknown as Firestore;
    case 'google':
      return env
        .authenticatedContext(OWNER, { firebase: { sign_in_provider: 'google.com', identities: {} } })
        .firestore() as unknown as Firestore;
    case 'owner':
      return env
        .authenticatedContext(OWNER, { email_verified: true, firebase: { sign_in_provider: 'password', identities: {} } })
        .firestore() as unknown as Firestore;
    case 'other':
      return env
        .authenticatedContext(OTHER, { email_verified: true, firebase: { sign_in_provider: 'password', identities: {} } })
        .firestore() as unknown as Firestore;
  }
}

export const today = () => Math.floor(Date.now() / 86_400_000);
export const far = () => Timestamp.fromMillis(Date.now() + 60_000);

export function profile(uid: string, extra: Record<string, unknown> = {}) {
  return {
    uid,
    displayName: 'Ada',
    birthYear: 2000,
    birthMonth: 6,
    inferencePreference: 'cloud_only',
    onboardingComplete: true,
    schemaVersion: 1,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  };
}

export function session(extra: Record<string, unknown> = {}) {
  return {
    workspaceId: WS,
    ownerId: OWNER,
    title: 'Fractions',
    observation: '',
    models: { tutor_llm: 'gemini-4-hydrogen' },
    fallbacks: {},
    configVersion: '1',
    lastSeq: 0,
    checkpointSeq: 0,
    lease: { deviceId: DEVICE, expiresAt: far() },
    hasSummary: false,
    schemaVersion: 1,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  };
}

export function event(seq: number, extra: Record<string, unknown> = {}) {
  return {
    ownerId: OWNER,
    deviceId: DEVICE,
    seq,
    t: 0,
    kind: 'student_turn',
    heavy: false,
    schema: 1,
    createdAt: serverTimestamp(),
    ...extra,
  };
}

export function ledgerDebit(requestId: string, amount: number, balanceAfter: number, actor = OWNER) {
  return {
    type: 'settle',
    amountMicro: -amount,
    balanceAfterMicro: balanceAfter,
    reason: 'tutor_turn',
    requestId,
    actorId: actor,
    createdAt: serverTimestamp(),
  };
}

export function creditRequest(extra: Record<string, unknown> = {}) {
  return {
    workspaceId: WS,
    requesterId: OWNER,
    purpose: 'Homework help',
    status: 'pending',
    attempt: 1,
    schemaVersion: 1,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  };
}

/** The state every test starts from: two onboarded users with Personal_Workspaces, one session and its data. */
export async function seed(env: RulesTestEnvironment, opts: { balance?: number } = {}) {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore() as unknown as Firestore;
    const w = (path: string, data: Record<string, unknown>) => setDoc(doc(f, path), data);
    await w('config/credits', LIMITS);
    for (const uid of [OWNER, OTHER]) {
      const ws = `p-${uid}`;
      await w(`users/${uid}`, profile(uid));
      await w(`workspaces/${ws}`, { type: 'personal', ownerId: uid, name: 'Ada', status: 'active', shardCount: 1, schemaVersion: 1 });
      await w(`workspaces/${ws}/members/${uid}`, { workspaceId: ws, userId: uid, role: 'owner', status: 'active' });
      await w(`workspaces/${ws}/balance/current`, { availableMicro: opts.balance ?? START_BALANCE, lastEntryId: '', schemaVersion: 1 });
    }
    await w(`users/${OWNER}/consents/c1`, { type: 'terms', version: '2026-01', grantedBy: 'self', grantedAt: Timestamp.now() });
    await w(`users/${OWNER}/memory/current`, { text: 'Likes geometry', schemaVersion: 1 });
    await w(`users/${OWNER}/companionResults/r1`, { workspaceId: WS, tool: 'quiz', output: 'Q', producedBy: 'cloud', schemaVersion: 1 });
    await w(`users/${OWNER}/tombstones/t1`, { collection: 'sessions', docId: 'x', purgeAt: Timestamp.now() });
    await w(`workspaces/${WS}/ledger/r0:settle`, { ...ledgerDebit('r0', 1, START_BALANCE), createdAt: Timestamp.now() });
    await w(`workspaces/${WS}/usage/${today()}~${OWNER}`, { uid: OWNER, day: today(), requests: 1, spentMicro: 1, expireAt: Timestamp.now() });
    await w('sessions/s1', { ...session(), createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await w('sessions/s1/events/0000000001', { ...event(1), createdAt: Timestamp.now() });
    await w('sessionSummaries/s1', { ownerId: OWNER, workspaceId: WS, text: 'Summary', createdBy: OWNER });
    await w(`creditRequests/${WS}`, { ...creditRequest(), status: 'rejected', decisionNote: 'Tell us more', createdAt: Timestamp.now() });
  });
}

export async function asAdmin<T>(env: RulesTestEnvironment, run: (f: Firestore) => Promise<T>): Promise<T> {
  let out!: T;
  await env.withSecurityRulesDisabled(async (ctx) => {
    out = await run(ctx.firestore() as unknown as Firestore);
  });
  return out;
}

export async function expectAllowed(allowed: boolean, op: Promise<unknown>) {
  if (allowed) await assertSucceeds(op);
  else await assertFails(op);
}

export const bytes = (n: number) => Bytes.fromUint8Array(new Uint8Array(n));
