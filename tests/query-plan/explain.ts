// Nightly check against an Enterprise test database: runs Query Explain (plan only, nothing is executed) for every
// catalogue query and fails on a collection scan or an index that firestore.indexes.json does not declare.
// Needs application default credentials with datastore.databases.get and datastore.entities.list on the project.
// Usage: FIRESTORE_PROJECT=... FIRESTORE_DATABASE=... npx tsx explain.ts
import { Firestore, type Query } from '@google-cloud/firestore';
import { catalogue, collectionOf, declaredIndexes, indexKey, type CatalogueQuery } from './plan';
const projectId = process.env.FIRESTORE_PROJECT;
const databaseId = process.env.FIRESTORE_DATABASE;
if (!projectId || !databaseId) throw new Error('Set FIRESTORE_PROJECT and FIRESTORE_DATABASE');
const db = new Firestore({ projectId, databaseId });
function build(q: CatalogueQuery): Query {
  let result: Query = q.scope === 'COLLECTION_GROUP' ? db.collectionGroup(q.path) : db.collection(q.path);
  for (const [field, value] of Object.entries(q.eq ?? {})) result = result.where(field, '==', value);
  if (q.range) result = result.where(q.range.field, q.range.op, q.range.value);
  for (const [field, dir] of q.orderBy ?? []) result = result.orderBy(field, dir);
  return result.limit(5);
}
const declared = new Set(
  declaredIndexes.map((i) => `${i.collectionGroup}|${i.queryScope}|${indexKey(i.fields)}`),
);
const normalise = (properties: string) =>
  properties
    .replace(/^\(|\)$/g, '')
    .split(',')
    .map((p) => p.trim())
    .filter((p) => p && !p.startsWith('__name__'))
    .join(', ');
let failures = 0;
for (const q of catalogue.queries) {
  const { plan } = await build(q).explain({ analyze: false });
  const used = (plan?.planSummary?.indexesUsed ?? []) as { query_scope?: string; properties?: string }[];
  const problems: string[] = [];
  if (used.length === 0) problems.push('collection scan (no index used)');
  for (const index of used) {
    const key = normalise(index.properties ?? '');
    if (!key && !q.unfiltered) problems.push('collection scan (only the document name index)');
    else if (key && !declared.has(`${collectionOf(q)}|${index.query_scope === 'Collection Group' ? 'COLLECTION_GROUP' : 'COLLECTION'}|${key}`)) {
      problems.push(`undeclared index (${key})`);
    }
  }
  if (q.unfiltered) problems.length = 0; // Reading a whole collection is a scan by definition and is intended.
  console.log(`${problems.length ? 'FAIL' : 'ok  '} ${q.name}${problems.length ? ': ' + problems.join('; ') : ''}`);
  failures += problems.length ? 1 : 0;
}
if (failures) process.exit(1);
