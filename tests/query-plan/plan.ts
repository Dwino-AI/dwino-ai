import { readFileSync } from 'node:fs';
export type Order = [string, 'asc' | 'desc'];
export interface CatalogueQuery {
  name: string;
  source: string;
  path: string;
  scope: 'COLLECTION' | 'COLLECTION_GROUP';
  eq?: Record<string, string | number | boolean>;
  range?: { field: string; op: '>' | '>=' | '<' | '<='; value: number };
  orderBy?: Order[];
  /** A plain read of a whole collection: it needs no index. */
  unfiltered?: boolean;
}
export interface DeclaredIndex {
  collectionGroup: string;
  queryScope: 'COLLECTION' | 'COLLECTION_GROUP';
  fields: { fieldPath: string; order?: 'ASCENDING' | 'DESCENDING'; arrayConfig?: string }[];
}
export const catalogue: { queries: CatalogueQuery[]; sourceMarkers: Record<string, number> } = JSON.parse(
  readFileSync(new URL('./queries.json', import.meta.url), 'utf8'),
);
export const declaredIndexes: DeclaredIndex[] = JSON.parse(
  readFileSync(new URL('../../firestore.indexes.json', import.meta.url), 'utf8'),
).indexes;
/** The collection id a query reads (the last path segment). */
export const collectionOf = (q: CatalogueQuery) => q.path.split('/').pop()!;
/** The index fields a query needs: equality fields (any order), then the effective ordering. */
export function requiredIndex(q: CatalogueQuery): { equality: string[]; ordering: Order[] } {
  const orderBy = q.orderBy ?? [];
  const ordering: Order[] = [...orderBy];
  // A range filter orders the results by its field first.
  if (q.range && orderBy[0]?.[0] !== q.range.field) ordering.unshift([q.range.field, 'asc']);
  const ordered = new Set(ordering.map(([f]) => f));
  const equality = Object.keys(q.eq ?? {}).filter((f) => !ordered.has(f)).sort();
  return { equality, ordering };
}
/** The declared index that serves [q], or undefined. */
export function findIndex(q: CatalogueQuery, indexes: DeclaredIndex[] = declaredIndexes): DeclaredIndex | undefined {
  if (q.unfiltered) return undefined;
  const { equality, ordering } = requiredIndex(q);
  return indexes.find((index) => {
    if (index.collectionGroup !== collectionOf(q) || index.queryScope !== q.scope) return false;
    if (index.fields.length !== equality.length + ordering.length) return false;
    const head = index.fields.slice(0, equality.length).map((f) => f.fieldPath).sort();
    if (head.join() !== equality.join()) return false;
    return ordering.every(([field, dir], i) => {
      const f = index.fields[equality.length + i];
      return f.fieldPath === field && (f.order ?? 'ASCENDING') === (dir === 'asc' ? 'ASCENDING' : 'DESCENDING');
    });
  });
}
/** Normalised text of an index as Query Explain reports it, for example `heavy ASC, seq ASC`. */
export function indexKey(fields: { fieldPath: string; order?: string }[]): string {
  return fields.map((f) => `${f.fieldPath} ${(f.order ?? 'ASCENDING') === 'ASCENDING' ? 'ASC' : 'DESC'}`).join(', ');
}
