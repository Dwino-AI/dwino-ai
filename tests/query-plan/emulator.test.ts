import { collection, collectionGroup, getDocs, limit, orderBy, query, where, type Query } from 'firebase/firestore';
import { initializeTestEnvironment, type RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { catalogue, type CatalogueQuery } from './plan';
let env: RulesTestEnvironment;
beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-dwino',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});
afterAll(async () => env?.cleanup());
function build(db: ReturnType<ReturnType<RulesTestEnvironment['unauthenticatedContext']>['firestore']>, q: CatalogueQuery): Query {
  let result: Query = q.scope === 'COLLECTION_GROUP' ? collectionGroup(db as never, q.path) : collection(db as never, q.path);
  const constraints = [
    ...Object.entries(q.eq ?? {}).map(([f, v]) => where(f, '==', v)),
    ...(q.range ? [where(q.range.field, q.range.op, q.range.value)] : []),
    ...(q.orderBy ?? []).map(([f, d]) => orderBy(f, d)),
    limit(5),
  ];
  result = query(result, ...constraints);
  return result;
}
describe('every repository query runs in the emulator', () => {
  for (const q of catalogue.queries) {
    it(q.name, async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const snapshot = await getDocs(build(ctx.firestore(), q));
        expect(snapshot.size).toBeGreaterThanOrEqual(0);
      });
    });
  }
});
