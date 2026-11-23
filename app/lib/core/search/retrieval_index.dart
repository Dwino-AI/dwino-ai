// The Retrieval_Index interface (design A9, Requirement 33). Pure Dart; the SQLite implementation sits next to it.
import 'dart:typed_data';

import 'package:dwino_ai/core/search/index_types.dart';

/// One persistent local index per signed-in user.
abstract interface class RetrievalIndex {
  /// True when opening found an index of another schema version (or none readable) and started a new one. The sync
  /// service then rebuilds from Firestore (Requirement 33.9).
  bool get wasReset;

  /// Where the data lives, for the capability report: `file` on native platforms, `web` in the browser (the worker picks OPFS, IndexedDB or memory).
  String get storage;

  /// Replaces every chunk of [doc] with [chunks]. [vectors], when given, has one vector per chunk, made by the model
  /// of [modelVersion]. Runs in one transaction, so a document is never half indexed.
  Future<void> replaceDocument(
    IndexDocument doc,
    List<String> chunks, {
    List<Float32List>? vectors,
    String? modelVersion,
  });

  Future<void> removeDocument(String docId);

  /// The chunk texts of a document in order (empty when it is not indexed), to skip re-indexing unchanged text.
  Future<List<String>> chunkTexts(String docId);

  /// Updates the date, `updatedAt`, Workspace and owner of the chunks of [doc] without touching text or vectors.
  Future<void> updateDocumentMeta(IndexDocument doc);

  /// Removes the entries of every Workspace that is not in [keep] and returns how many chunks it removed.
  Future<int> removeWorkspacesExcept(Set<String> keep);

  /// Removes the documents that match every given field (at least one is required). Used for a Membership that ends
  /// and for a collection that is rebuilt.
  Future<void> removeDocuments({String? workspaceId, String? ownerId, IndexKind? kind});

  /// FTS5 `MATCH` ranked by `bm25()`, filtered in SQL. One hit per document (its best chunk).
  Future<List<SearchHit>> searchKeyword(String query, {SearchFilter filter = SearchFilter.none, int limit = 10});

  /// Cosine ranking of the stored vectors of [modelVersion], filtered in SQL. One hit per document.
  Future<List<SearchHit>> searchSemantic(
    Float32List query, {
    required String modelVersion,
    SearchFilter filter = SearchFilter.none,
    int limit = 10,
  });

  /// Documents in the date range, newest first, for date-only queries.
  Future<List<SearchHit>> documentsByDate({SearchFilter filter = SearchFilter.none, int limit = 10});

  /// Chunks that have no vector for [modelVersion], oldest first.
  Future<List<PendingChunk>> chunksWithoutVectors(String modelVersion, {int limit = 16});

  Future<void> setVectors(Map<int, Float32List> vectors, String modelVersion);

  /// Makes [modelVersion] (null: no model) the version of the stored vectors. Drops every vector when it differs
  /// from the stored one and returns true then (Requirement 33.9).
  Future<bool> adoptEmbeddingModel(String? modelVersion);

  Future<int> chunkCount();
  Future<int> vectorCount(String modelVersion);

  /// The sync checkpoint (the newest `updatedAt` fully indexed) of [key], or null.
  Future<DateTime?> checkpoint(String key);
  Future<void> setCheckpoint(String key, DateTime value);
  Future<void> clearCheckpoints();

  /// Small named values that live and die with the index (for example the Workspaces it was last synced for).
  Future<String?> readNote(String key);
  Future<void> writeNote(String key, String value);

  /// Removes every document and every checkpoint, so the next sync rebuilds the index from Firestore.
  Future<void> clearAll();

  Future<void> close();

  /// Closes the index and removes its data: tables, checkpoints and the database file (sign-out, account deletion).
  Future<void> destroy();
}
