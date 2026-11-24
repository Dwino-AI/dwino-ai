// Feature: dwino-ai-platform, Property 30: Role and immutable fields cannot change
import type { RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { Timestamp, doc, updateDoc } from 'firebase/firestore';
import fc from 'fast-check';
import { afterAll, beforeAll, describe, it } from 'vitest';
import { OWNER, asAdmin, db, seed, setup } from './helpers';

let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await setup();
});
afterAll(async () => env.cleanup());

const anyValue = fc.oneof(fc.string({ maxLength: 12 }), fc.integer(), fc.boolean(), fc.constant(null));

describe('Feature: dwino-ai-platform, Property 30: Immutable fields cannot change', () => {
  it('profile: uid, createdAt, an already set birthYear and birthMonth and deletionPending true to false', async () => {
    await fc.assert(
      fc.asyncProperty(
        fc.constantFrom('uid', 'createdAt', 'birthYear', 'birthMonth', 'deletionPending'),
        anyValue,
        async (field, value) => {
          await seed(env);
          if (field === 'deletionPending') {
            await asAdmin(env, (a) => updateDoc(doc(a, `users/${OWNER}`), { deletionPending: true }));
            value = false;
          }
          if (field === 'birthYear' && value === 2000) value = 1999;
          if (field === 'birthMonth' && value === 6) value = 7;
          if (field === 'createdAt') value = Timestamp.fromMillis(1);
          await assertFails(updateDoc(doc(db(env, 'owner'), `users/${OWNER}`), { [field]: value }));
        },
      ),
      { numRuns: 30 },
    );
  });

  it('session: ownerId, workspaceId, assignmentId, models, configVersion and createdAt', async () => {
    await fc.assert(
      fc.asyncProperty(
        fc.constantFrom('ownerId', 'workspaceId', 'assignmentId', 'models', 'configVersion', 'createdAt'),
        fc.string({ minLength: 1, maxLength: 10 }),
        async (field, raw) => {
          await seed(env);
          const value =
            field === 'models' ? { tutor_llm: `x${raw}` } : field === 'createdAt' ? Timestamp.fromMillis(1) : `${raw}-changed`;
          await assertFails(updateDoc(doc(db(env, 'owner'), 'sessions/s1'), { [field]: value }));
        },
      ),
      { numRuns: 30 },
    );
  });

  it('a birth year can be set once when missing, and deletionPending can go from false to true', async () => {
    await seed(env);
    await asAdmin(env, async (a) => {
      const { deleteField } = await import('firebase/firestore');
      await updateDoc(doc(a, `users/${OWNER}`), { birthYear: deleteField() });
    });
    const f = db(env, 'owner');
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}`), { birthYear: 2001 }));
    await assertFails(updateDoc(doc(f, `users/${OWNER}`), { birthYear: 2002 }));
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}`), { deletionPending: true }));
  });

  it('a missing birth month can be set once', async () => {
    await seed(env);
    await asAdmin(env, async (a) => {
      const { deleteField } = await import('firebase/firestore');
      await updateDoc(doc(a, `users/${OWNER}`), { birthMonth: deleteField(), onboardingComplete: false });
    });
    const f = db(env, 'owner');
    await assertSucceeds(updateDoc(doc(f, `users/${OWNER}`), { birthMonth: 3 }));
    await assertFails(updateDoc(doc(f, `users/${OWNER}`), { birthMonth: 4 }));
  });
});
