import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

/// A [PageCursor] that wraps the last document of a page.
class FirestoreCursor implements PageCursor {
  final DocumentSnapshot<Object?> snapshot;
  const FirestoreCursor(this.snapshot);
}

/// Runs [query] for one page: applies the cursor, reads one extra document to know whether another page exists, and
/// maps the documents. [limit] is clamped to 1..50.
Future<Page<R>> readPage<T, R>(
  Query<T> query, {
  PageCursor? after,
  int? limit,
  required R Function(QueryDocumentSnapshot<T> doc) map,
}) async {
  final size = clampPageSize(limit);
  var q = query;
  if (after is FirestoreCursor) q = q.startAfterDocument(after.snapshot);
  final snapshot = await q.limit(size + 1).get();
  final docs = snapshot.docs;
  final hasMore = docs.length > size;
  final pageDocs = hasMore ? docs.sublist(0, size) : docs;
  return Page(items: [for (final d in pageDocs) map(d)], next: hasMore ? FirestoreCursor(pageDocs.last) : null);
}

GetOptions sourceOptions(bool fromServer) => GetOptions(source: fromServer ? Source.server : Source.serverAndCache);
