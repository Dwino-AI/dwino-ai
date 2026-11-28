// Feature: dwino-ai-platform, Property 31: Rules reject malformed writes
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { deleteDoc, doc, setDoc } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, WS, asAdmin, bytes, creditRequest, db, profile, seed, session, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

interface Target {
  name: string;
  path: string;
  valid: () => Record<string, unknown>;
  /** Fields the rules require. */
  required: string[];
  /** Fields with a checked type, and a value of the wrong type for each. */
  typed: Record<string, unknown>;
  /** Fields with a size limit, and an oversized value. */
  sized: Record<string, unknown>;
}

const big = (n: number) => 'x'.repeat(n);

const targets: Target[] = [
  {
    name: 'profile create',
    path: `users/${OWNER}`,
    valid: () => profile(OWNER),
    required: ['uid', 'displayName', 'schemaVersion', 'createdAt'],
    typed: { displayName: 42, birthYear: '2000', birthMonth: '6', onboardingComplete: 'yes', inferencePreference: 'turbo', uiStyle: 'neon', schemaVersion: '1' },
    sized: { displayName: big(81), avatar: bytes(30_721) },
  },
  {
    name: 'session create',
    path: 'sessions/s9',
    valid: () => session(),
    required: ['workspaceId', 'ownerId', 'title', 'observation', 'lastSeq', 'checkpointSeq', 'createdAt'],
    typed: { title: 7, lastSeq: '0', models: 'm', hasSummary: 'no', observation: 1 },
    sized: { title: big(121), observation: big(1201) },
  },
  {
    name: 'session summary create',
    path: 'sessionSummaries/s1',
    valid: () => ({ ownerId: OWNER, workspaceId: WS, text: 'S', highlights: ['h'], sourceSeq: 3, createdBy: OWNER }),
    required: ['ownerId', 'workspaceId', 'text'],
    typed: { text: 5, sourceSeq: 'x' },
    sized: { text: big(8193) },
  },
  {
    name: 'credit request create',
    path: `creditRequests/${WS}`,
    valid: () => creditRequest(),
    required: ['workspaceId', 'requesterId', 'purpose', 'status', 'attempt', 'createdAt', 'updatedAt'],
    typed: { purpose: 5, attempt: '1', status: 'approved' },
    sized: { purpose: big(501), organization: big(121) },
  },
  {
    name: 'companion result create',
    path: `users/${OWNER}/companionResults/r9`,
    valid: () => ({ workspaceId: WS, tool: 'quiz', output: 'Q', producedBy: 'cloud', schemaVersion: 1 }),
    required: ['workspaceId', 'tool', 'output', 'producedBy', 'schemaVersion'],
    typed: { output: 3, tool: 'hack', producedBy: 'server', input: 9 },
    sized: { output: big(20_481) },
  },
];

const mutation = fc.oneof(
  fc.constant({ kind: 'missing' as const }),
  fc.constant({ kind: 'type' as const }),
  fc.constant({ kind: 'unknown' as const }),
  fc.constant({ kind: 'size' as const }),
);

describe('Feature: dwino-ai-platform, Property 31: Rules reject malformed writes', () => {
  for (const t of targets) {
    it(`${t.name}: the valid document is accepted`, async () => {
      await seed(env);
      await asAdmin(env, (a) => deleteDoc(doc(a, t.path)));
      await assertSucceeds(setDoc(doc(db(env, 'owner'), t.path), t.valid()));
    });

    it(`${t.name}: missing, mistyped, unknown and oversized fields are rejected`, async () => {
      await fc.assert(
        fc.asyncProperty(mutation, fc.nat(), fc.string({ minLength: 1, maxLength: 8 }), async (m, pick, name) => {
          await seed(env);
          await asAdmin(env, (a) => deleteDoc(doc(a, t.path)));
          const data = t.valid();
          const choose = <T>(xs: T[]) => xs[pick % xs.length];
          switch (m.kind) {
            case 'missing':
              delete data[choose(t.required)];
              break;
            case 'type': {
              const field = choose(Object.keys(t.typed));
              data[field] = t.typed[field];
              break;
            }
            case 'unknown':
              data[`zz_${name.replace(/[^a-z]/gi, 'a')}`] = 1;
              break;
            case 'size': {
              const field = choose(Object.keys(t.sized));
              data[field] = t.sized[field];
              break;
            }
          }
          await assertFails(setDoc(doc(db(env, 'owner'), t.path), data));
        }),
        { numRuns: 25 },
      );
    });
  }
});
