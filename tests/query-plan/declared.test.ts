import { describe, expect, it } from 'vitest';
import { catalogue, declaredIndexes, findIndex, indexKey, requiredIndex, type CatalogueQuery } from './plan';
describe('declared indexes', () => {
  for (const q of catalogue.queries.filter((x) => !x.unfiltered)) {
    it(`${q.name} is served by a declared index`, () => {
      expect(findIndex(q), `no declared index for ${q.name}: ${JSON.stringify(requiredIndex(q))}`).toBeDefined();
    });
  }
  it('flags a query without a declared index', () => {
    const undeclared: CatalogueQuery = {
      name: 'x', source: 'x', path: 'sessions', scope: 'COLLECTION', eq: { title: 'a' }, orderBy: [['updatedAt', 'desc']],
    };
    expect(findIndex(undeclared)).toBeUndefined();
  });
  it('flags a query whose direction differs from the declared index', () => {
    const q: CatalogueQuery = { name: 'x', source: 'x', path: 'sessions', scope: 'COLLECTION', eq: { ownerId: 'u1' }, orderBy: [['updatedAt', 'desc']] };
    // Only an ascending ownerId+updatedAt index is declared for a single equality field.
    expect(findIndex(q)).toBeUndefined();
  });
  it('declares no index twice', () => {
    const keys = declaredIndexes.map((i) => `${i.collectionGroup}/${i.queryScope}/${indexKey(i.fields)}`);
    expect(new Set(keys).size).toBe(keys.length);
  });
});
