// Indexing and search on top of the Retrieval_Index (Requirement 33). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/search/index_chunker.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_index.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';

/// The embedder to use now, with the version of the vectors it makes, or null when semantic search is not available
/// (the capability probe or Self_Test failed, the Student has not opted in, or the model is not downloaded).
typedef SemanticSource = Future<({TextEmbedder embedder, String version})?> Function();

/// Results are the top 10 (Requirement 33.11).
const int kSearchResultLimit = 10;

/// Embeddings are made in batches of at most 16 documents' chunks (design A9).
const int kEmbedBatch = 16;

/// Who started a search. `user`: the person typed in a search UI (Student search, Teacher search). `agent`: a Tutor
/// tool call or another automatic search. Only a `user` search may show the once-per-device warning that semantic
/// search is unavailable (Requirement 2.17).
enum SearchOrigin { user, agent }

/// Called when a search ran as keyword search because no embedder was available, so the app can decide whether the
/// reason is a missing WebGPU adapter and whether to warn. It must not throw.
typedef KeywordFallbackHook = Future<void> Function(SearchOrigin origin);

class RetrievalService {
  final RetrievalIndex index;
  final SemanticSource semantic;
  final IndexChunker chunker;
  final KeywordFallbackHook? onKeywordFallback;

  RetrievalService({
    required this.index,
    required this.semantic,
    this.chunker = const IndexChunker(),
    this.onKeywordFallback,
  });

  /// Chunks [doc] and replaces its entries. The chunks get vectors when the embedder is available; when it fails
  /// the document is still indexed for keyword search and the vectors are filled in later by [fillMissingVectors].
  Future<void> upsert(IndexDocument doc) async {
    final chunks = chunker.split(doc.text);
    if (chunks.isEmpty) {
      await index.removeDocument(doc.docId);
      return;
    }
    // An unchanged text keeps its chunks and vectors, so a session that was only renamed or whose `updatedAt` moved
    // is never embedded again (Requirement 33.4).
    final existing = await index.chunkTexts(doc.docId);
    if (existing.length == chunks.length &&
        [for (var i = 0; i < chunks.length; i++) existing[i] == chunks[i]].every((b) => b)) {
      await index.updateDocumentMeta(doc);
      return;
    }
    final source = await _source();
    List<Float32List>? vectors;
    if (source != null) {
      try {
        vectors = await _embedAll(source.embedder, chunks);
      } catch (_) {
        vectors = null;
      }
    }
    await index.replaceDocument(doc, chunks, vectors: vectors, modelVersion: vectors == null ? null : source!.version);
  }

  Future<void> remove(String docId) => index.removeDocument(docId);

  /// Adds vectors to chunks that have none for the current model, in batches, until none are left or the embedder
  /// stops being available. Returns how many chunks it filled. Safe to run in the background.
  Future<int> fillMissingVectors({bool Function()? shouldStop}) async {
    var filled = 0;
    while (!(shouldStop?.call() ?? false)) {
      final source = await _source();
      if (source == null) break;
      final pending = await index.chunksWithoutVectors(source.version, limit: kEmbedBatch);
      if (pending.isEmpty) break;
      final Map<int, Float32List> made = {};
      try {
        for (final chunk in pending) {
          made[chunk.chunkId] = await source.embedder.embed(chunk.text);
        }
      } catch (_) {
        break;
      }
      await index.setVectors(made, source.version);
      filled += made.length;
    }
    return filled;
  }

  /// Semantic results where available, else keyword results. When semantic search finds nothing because no vector
  /// exists yet, the keyword results are returned instead.
  Future<SearchResults> search(
    String query, {
    required SearchOrigin origin,
    SearchFilter filter = SearchFilter.none,
    int limit = kSearchResultLimit,
  }) async {
    final text = query.trim();
    if (text.isEmpty) return const SearchResults([], MatchKind.keyword);
    final source = await _source();
    if (source == null) {
      try {
        await onKeywordFallback?.call(origin);
      } catch (_) {
        // The notice is optional; the search goes on.
      }
    }
    if (source != null) {
      try {
        final vector = await source.embedder.embed(text);
        final hits = await index.searchSemantic(vector, modelVersion: source.version, filter: filter, limit: limit);
        if (hits.isNotEmpty) return SearchResults(hits, MatchKind.semantic);
      } catch (_) {
        // Fall back to keyword search.
      }
    }
    return SearchResults(await index.searchKeyword(text, filter: filter, limit: limit), MatchKind.keyword);
  }

  Future<({TextEmbedder embedder, String version})?> _source() async {
    try {
      final source = await semantic();
      // A source that is missing now (probes still running, model not installed) never drops stored vectors; only a
      // different model version does.
      if (source == null) return null;
      await index.adoptEmbeddingModel(source.version);
      return source;
    } catch (_) {
      return null;
    }
  }

  Future<List<Float32List>> _embedAll(TextEmbedder embedder, List<String> chunks) async {
    final out = <Float32List>[];
    for (var i = 0; i < chunks.length; i += kEmbedBatch) {
      final end = i + kEmbedBatch < chunks.length ? i + kEmbedBatch : chunks.length;
      for (final chunk in chunks.sublist(i, end)) {
        out.add(await embedder.embed(chunk));
      }
    }
    return out;
  }
}
