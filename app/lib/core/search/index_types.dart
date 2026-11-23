// Value types of the Retrieval_Index (Requirement 33, design A9). Pure Dart.
import 'dart:math' as math;
import 'dart:typed_data';

/// What a document is. Stored as `kind`; teacher scope (Phase 2d) reuses the same kinds.
enum IndexKind {
  observation('observation'),
  summary('summary'),
  companion('companion');

  final String code;
  const IndexKind(this.code);

  static IndexKind? fromCode(String code) {
    for (final k in values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

/// How a result was found (Requirement 33.11).
enum MatchKind { keyword, semantic }

/// One document of the user, before it is split into chunks. [docId] is unique across collections (the sync service
/// builds it from the collection and the document id).
class IndexDocument {
  final String docId;
  final IndexKind kind;
  final String workspaceId;
  final String ownerId;

  /// The date the Student sees and filters by (when the session or result was last worked on).
  final DateTime date;

  /// The Firestore `updatedAt` of the source document.
  final DateTime updatedAt;
  final String text;

  const IndexDocument({
    required this.docId,
    required this.kind,
    required this.workspaceId,
    required this.ownerId,
    required this.date,
    required this.updatedAt,
    required this.text,
  });
}

/// Filters applied in SQL for both search kinds (Property 22).
class SearchFilter {
  final String? workspaceId;
  final Set<IndexKind>? kinds;

  /// Inclusive bounds on the document date.
  final DateTime? from;
  final DateTime? to;

  const SearchFilter({this.workspaceId, this.kinds, this.from, this.to});

  static const SearchFilter none = SearchFilter();
}

class SearchHit {
  final String docId;
  final int chunkIndex;
  final String text;
  final IndexKind kind;
  final String workspaceId;
  final DateTime date;

  /// Higher is better, comparable only inside one result list.
  final double score;
  final MatchKind match;

  const SearchHit({
    required this.docId,
    required this.chunkIndex,
    required this.text,
    required this.kind,
    required this.workspaceId,
    required this.date,
    required this.score,
    required this.match,
  });
}

/// A chunk that has no vector for the current embedding model yet.
class PendingChunk {
  final int chunkId;
  final String text;
  const PendingChunk(this.chunkId, this.text);
}

/// The results of one search and the kind that produced them.
class SearchResults {
  final List<SearchHit> hits;
  final MatchKind match;
  const SearchResults(this.hits, this.match);
}

/// Float32 vector to bytes and back, for the `vectors` table (little endian on every platform).
Uint8List encodeVector(Float32List v) {
  final out = ByteData(v.length * 4);
  for (var i = 0; i < v.length; i++) {
    out.setFloat32(i * 4, v[i], Endian.little);
  }
  return out.buffer.asUint8List();
}

Float32List decodeVector(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final out = Float32List(bytes.length ~/ 4);
  for (var i = 0; i < out.length; i++) {
    out[i] = data.getFloat32(i * 4, Endian.little);
  }
  return out;
}

/// Cosine similarity; 0 when either vector is empty, all zero or the lengths differ.
double cosineSimilarity(List<double> a, List<double> b) {
  if (a.isEmpty || a.length != b.length) return 0;
  var dot = 0.0, na = 0.0, nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0 || nb == 0) return 0;
  return dot / (math.sqrt(na) * math.sqrt(nb));
}
