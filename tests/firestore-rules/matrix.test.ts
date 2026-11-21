// Feature: dwino-ai-platform, Property 29: Authorization matrix (Release 1 subset)
// Every actor x resource x operation, each on freshly seeded data. The expected result is the specification matrix:
// the owner may do what the rules list for a Personal_Workspace owner, every other actor is denied, and only
// verified users read the Limits_Document.
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, deleteDoc, doc, getDoc, serverTimestamp, setDoc, updateDoc, type Firestore } from 'firebase/firestore';
import { afterAll, beforeAll, describe, it } from 'vitest';
import {
  type Actor,
  OWNER,
  WS,
  asAdmin,
  creditRequest,
  db,
  event,
  expectAllowed,
  ledgerDebit,
  profile,
  seed,
  session,
  setup,
  today,
} from './helpers';

type Op = 'read' | 'create' | 'update' | 'delete';
interface Resource {
  name: string;
  path: string;
  /** Payload for create; the document is removed first when it is seeded. */
  create: () => Record<string, unknown>;
  createPath?: string;
  update: () => Record<string, unknown>;
  /** The update replaces the whole document (credit request resubmission), keeping `createdAt`. */
  replace?: boolean;
  owner: Record<Op, boolean>;
  /** Verified users other than the owner (only the Limits_Document is readable). */
  others?: Partial<Record<Op, boolean>>;
}

const yes = (read: boolean, create: boolean, update: boolean, del: boolean) => ({ read, create, update, delete: del });

const resources: Resource[] = [
  { name: 'profile', path: `users/${OWNER}`, create: () => profile(OWNER), update: () => ({ displayName: 'Grace', updatedAt: serverTimestamp() }), owner: yes(true, true, true, false) },
  { name: 'consent', path: `users/${OWNER}/consents/c1`, createPath: `users/${OWNER}/consents/c2`, create: () => ({ type: 'privacy', version: '2026-01', grantedBy: 'self', grantedAt: serverTimestamp() }), update: () => ({ withdrawnAt: serverTimestamp() }), owner: yes(true, true, true, false) },
  { name: 'memory', path: `users/${OWNER}/memory/current`, create: () => ({ text: 'New', schemaVersion: 1 }), update: () => ({ text: 'Edited' }), owner: yes(true, true, true, true) },
  { name: 'companion result', path: `users/${OWNER}/companionResults/r1`, createPath: `users/${OWNER}/companionResults/r2`, create: () => ({ workspaceId: WS, tool: 'summarize', output: 'S', producedBy: 'on_device', schemaVersion: 1 }), update: () => ({ output: 'S2' }), owner: yes(true, true, true, true) },
  { name: 'tombstone', path: `users/${OWNER}/tombstones/t1`, createPath: `users/${OWNER}/tombstones/t2`, create: () => ({ collection: 'sessions', docId: 'y', purgeAt: Timestamp.now(), updatedAt: serverTimestamp() }), update: () => ({ docId: 'z' }), owner: yes(true, true, false, false) },
  { name: 'workspace', path: `workspaces/${WS}`, createPath: 'workspaces/p-someone', create: () => ({ type: 'personal', ownerId: OWNER, name: 'X', status: 'active', shardCount: 1, schemaVersion: 1 }), update: () => ({ name: 'Renamed' }), owner: yes(true, false, false, false) },
  { name: 'membership', path: `workspaces/${WS}/members/${OWNER}`, createPath: `workspaces/p-u2/members/${OWNER}`, create: () => ({ workspaceId: 'p-u2', userId: OWNER, role: 'owner', status: 'active' }), update: () => ({ role: 'student' }), owner: yes(true, false, false, false) },
  { name: 'balance', path: `workspaces/${WS}/balance/current`, createPath: `workspaces/${WS}/balance/shard1`, create: () => ({ availableMicro: 0, lastEntryId: '', schemaVersion: 1 }), update: () => ({ availableMicro: 99_000_000 }), owner: yes(true, false, false, false) },
  { name: 'ledger entry', path: `workspaces/${WS}/ledger/r0:settle`, createPath: `workspaces/${WS}/ledger/r9:settle`, create: () => ledgerDebit('r9', 1000, 0), update: () => ({ amountMicro: -1 }), owner: yes(true, true, false, false) },
  { name: 'reservation', path: `workspaces/${WS}/reservations/r1`, create: () => ({ status: 'open' }), update: () => ({ status: 'settled' }), owner: yes(false, false, false, false) },
  { name: 'usage', path: `workspaces/${WS}/usage/${today()}~${OWNER}`, create: () => ({ uid: OWNER, day: today(), requests: 1, spentMicro: 10, expireAt: Timestamp.now() }), update: () => ({ requests: 2, spentMicro: 20 }), owner: yes(true, true, true, false) },
  { name: 'session', path: 'sessions/s1', createPath: 'sessions/s2', create: () => session(), update: () => ({ title: 'Algebra', updatedAt: serverTimestamp() }), owner: yes(true, true, true, true) },
  { name: 'event', path: 'sessions/s1/events/0000000001', createPath: 'sessions/s1/events/0000000002', create: () => event(2), update: () => ({ transcript: 'hello', transcriptStatus: 'done' }), owner: yes(true, true, true, true) },
  { name: 'summary', path: 'sessionSummaries/s1', create: () => ({ ownerId: OWNER, workspaceId: WS, text: 'S', createdBy: OWNER }), update: () => ({ text: 'S2' }), owner: yes(true, true, false, true) },
  { name: 'credit request', path: `creditRequests/${WS}`, create: () => creditRequest(), update: () => creditRequest({ attempt: 2 }), replace: true, owner: yes(true, true, true, false) },
  { name: 'limits document', path: 'config/credits', create: () => ({ maxEntryMicro: 1 }), update: () => ({ maxEntryMicro: 9 }), owner: yes(true, false, false, false), others: { read: true } },
  { name: 'unlisted path', path: 'secrets/x', create: () => ({ a: 1 }), update: () => ({ a: 2 }), owner: yes(false, false, false, false) },
];

const actors: Actor[] = ['owner', 'google', 'other', 'unverified', 'anon'];
const ops: Op[] = ['read', 'create', 'update', 'delete'];

function expected(actor: Actor, r: Resource, op: Op): boolean {
  if (actor === 'owner' || actor === 'google') return r.owner[op];
  if (actor === 'other') return r.others?.[op] ?? false;
  return false;
}

async function run(f: Firestore, env: RulesTestEnvironment, r: Resource, op: Op) {
  switch (op) {
    case 'read':
      return getDoc(doc(f, r.path));
    case 'create': {
      const path = r.createPath ?? r.path;
      if (!r.createPath) await asAdmin(env, (a) => deleteDoc(doc(a, path)));
      return setDoc(doc(f, path), r.create());
    }
    case 'update': {
      if (r.replace) {
        const createdAt = await asAdmin(env, async (a) => (await getDoc(doc(a, r.path))).get('createdAt'));
        return setDoc(doc(f, r.path), { ...r.update(), createdAt });
      }
      const data = Object.fromEntries(Object.entries(r.update()).filter(([, v]) => v !== undefined));
      return updateDoc(doc(f, r.path), data);
    }
    case 'delete':
      return deleteDoc(doc(f, r.path));
  }
}

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

describe('Feature: dwino-ai-platform, Property 29: Authorization matrix', () => {
  for (const r of resources) {
    for (const actor of actors) {
      for (const op of ops) {
        const allow = expected(actor, r, op);
        it(`${actor} ${op} ${r.name} -> ${allow ? 'allow' : 'deny'}`, async () => {
          await seed(env);
          await expectAllowed(allow, run(db(env, actor), env, r, op));
        });
      }
    }
  }
});
