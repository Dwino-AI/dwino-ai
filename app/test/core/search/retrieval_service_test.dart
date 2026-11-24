import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/search/embedder_self_test.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:flutter_test/flutter_test.dart';

/// Maps a few words to axes, so similar texts are close.
class FakeEmbedder implements TextEmbedder {
  int calls = 0;
  bool failing = false;
  @override
  Future<Float32List> embed(String text) async {
    calls++;
    if (failing) throw StateError('boom');
    final t = text.toLowerCase();
    return Float32List.fromList([t.contains('cat') || t.contains('kitten') ? 1 : 0, t.contains('tax') ? 1 : 0, 0.01]);
  }

  @override
  Future<void> dispose() async {}
}

IndexDocument doc(String id, String text) => IndexDocument(
  docId: id,
  kind: IndexKind.observation,
  workspaceId: 'p-u1',
  ownerId: 'u1',
  date: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
  text: text,
);

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;
  late FakeEmbedder embedder;
  var available = true;
  late RetrievalService service;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('retrieval_service_test');
    index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
    embedder = FakeEmbedder();
    available = true;
    service = RetrievalService(
      index: index,
      semantic: () async => available ? (embedder: embedder, version: 'm1') : null,
    );
  });
  tearDown(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  test('without an embedder the documents are indexed and found by keyword', () async {
    available = false;
    await service.upsert(doc('a', 'The kitten sleeps.'));
    final results = await service.search('kitten', origin: SearchOrigin.user);
    expect(results.match, MatchKind.keyword);
    expect(results.hits.map((h) => h.docId), ['a']);
    expect(embedder.calls, 0);
  });

  test('with an embedder the query finds a document by meaning', () async {
    await service.upsert(doc('a', 'A cat naps.'));
    await service.upsert(doc('b', 'Income tax rules.'));
    final results = await service.search('kitten', origin: SearchOrigin.user);
    expect(results.match, MatchKind.semantic);
    expect(results.hits.first.docId, 'a');
  });

  test('vectors are filled in later when the model arrives, for existing chunks only', () async {
    available = false;
    await service.upsert(doc('a', 'A cat naps.'));
    expect((await service.search('kitten', origin: SearchOrigin.user)).match, MatchKind.keyword);
    available = true;
    expect(await service.fillMissingVectors(), 1);
    expect(await service.fillMissingVectors(), 0);
    expect((await service.search('kitten', origin: SearchOrigin.user)).match, MatchKind.semantic);
  });

  test('an embedder that fails never loses the document and search falls back to keyword', () async {
    embedder.failing = true;
    await service.upsert(doc('a', 'A kitten naps.'));
    final results = await service.search('kitten', origin: SearchOrigin.user);
    expect(results.match, MatchKind.keyword);
    expect(results.hits, hasLength(1));
  });

  test('semantic search with no vectors yet falls back to keyword results', () async {
    available = false;
    await service.upsert(doc('a', 'A kitten naps.'));
    available = true;
    final results = await service.search('kitten', origin: SearchOrigin.user);
    expect(results.match, MatchKind.keyword);
    expect(results.hits, hasLength(1));
  });

  test('an unavailable embedder does not drop the stored vectors, a new model version does', () async {
    await service.upsert(doc('a', 'A cat naps.'));
    available = false;
    await service.search('cat', origin: SearchOrigin.user);
    expect(await index.vectorCount('m1'), 1);
    final next = RetrievalService(index: index, semantic: () async => (embedder: embedder, version: 'm2'));
    await next.search('cat', origin: SearchOrigin.user);
    expect(await index.vectorCount('m1'), 0);
  });

  test('an empty document is removed from the index', () async {
    await service.upsert(doc('a', 'Something.'));
    await service.upsert(doc('a', '   '));
    expect(await index.chunkCount(), 0);
  });

  group('embedder Self_Test', () {
    test('passes for an embedder that separates similar and different strings', () async {
      final test = EmbedderSelfTest(open: () async => _Sem());
      expect(test.feature, Feature.retrieval);
      expect((await test.run()).passed, isTrue);
    });
    test('rejects zero vectors (WebKit) and a missing model throws', () async {
      expect((await EmbedderSelfTest(open: () async => _Zero()).run()).passed, isFalse);
      expect(
        () => EmbedderSelfTest(open: () async => throw StateError('embedding_model_not_installed')).run(),
        throwsStateError,
      );
    });
  });

  test('model version combines the file id with the start of the checksum', () {
    expect(embeddingModelVersion('f', '0123456789abcdef'), 'f@0123456789ab');
  });

  test('the holder opens once and retries after a failed open', () async {
    var opens = 0;
    final holder = EmbedderHolder(() async {
      opens++;
      if (opens == 1) throw StateError('not installed');
      return FakeEmbedder();
    });
    await expectLater(holder.get(), throwsStateError);
    final a = await holder.get();
    expect(identical(a, await holder.get()), isTrue);
    expect(opens, 2);
  });
}

class _Sem implements TextEmbedder {
  @override
  Future<Float32List> embed(String text) async {
    if (text == kEmbedderTestStrings[0]) return Float32List.fromList([1, 0.2, 0]);
    if (text == kEmbedderTestStrings[1]) return Float32List.fromList([0.9, 0.3, 0.1]);
    return Float32List.fromList([0, 0.3, 1]);
  }

  @override
  Future<void> dispose() async {}
}

class _Zero implements TextEmbedder {
  @override
  Future<Float32List> embed(String text) async => Float32List(8);
  @override
  Future<void> dispose() async {}
}
