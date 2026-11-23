import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/core/search/index_chunker.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite_async/sqlite_async.dart';

IndexDocument doc(
  String id,
  String text, {
  IndexKind kind = IndexKind.observation,
  String ws = 'p-u1',
  DateTime? date,
}) => IndexDocument(
  docId: id,
  kind: kind,
  workspaceId: ws,
  ownerId: 'u1',
  date: date ?? DateTime.utc(2026, 1, 10),
  updatedAt: date ?? DateTime.utc(2026, 1, 10),
  text: text,
);

Float32List vec(List<double> v) => Float32List.fromList(v);

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('retrieval_index_test');
    index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
  });
  tearDown(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  group('keyword search (FTS5, bm25)', () {
    test('ranks the better match first and returns one hit per document', () async {
      await index.replaceDocument(doc('a', 'Quadratic equations and the discriminant'), [
        'Quadratic equations and the discriminant',
        'The discriminant of a quadratic tells the number of roots',
      ]);
      await index.replaceDocument(doc('b', 'Photosynthesis in plants'), ['Photosynthesis in plants']);
      final hits = await index.searchKeyword('quadratic discriminant');
      expect(hits.map((h) => h.docId), ['a']);
      expect(hits.single.match, MatchKind.keyword);
    });

    test('operators in the query are plain words, and a prefix matches', () async {
      await index.replaceDocument(doc('a', 'Newton laws of motion'), ['Newton laws of motion']);
      expect(await index.searchKeyword('NEWT'), hasLength(1));
      expect(await index.searchKeyword('"" AND OR NOT * ('), isEmpty);
      expect(await index.searchKeyword('   '), isEmpty);
    });

    test('filters by workspace, kind and date in SQL', () async {
      await index.replaceDocument(doc('a', 'energy', ws: 'w1', date: DateTime.utc(2026, 1, 1)), ['energy']);
      await index.replaceDocument(
        doc('b', 'energy', ws: 'w2', kind: IndexKind.summary, date: DateTime.utc(2026, 2, 1)),
        ['energy'],
      );
      await index.replaceDocument(doc('c', 'energy', ws: 'w1', date: DateTime.utc(2026, 3, 1)), ['energy']);
      Future<List<String>> ids(SearchFilter f) async =>
          [for (final h in await index.searchKeyword('energy', filter: f)) h.docId]..sort();
      expect(await ids(const SearchFilter(workspaceId: 'w1')), ['a', 'c']);
      expect(await ids(const SearchFilter(kinds: {IndexKind.summary})), ['b']);
      expect(await ids(SearchFilter(from: DateTime.utc(2026, 1, 15), to: DateTime.utc(2026, 2, 15))), ['b']);
      expect(await ids(const SearchFilter(kinds: {})), isEmpty);
    });
  });

  group('documents', () {
    test('replacing a document removes its old chunks from the text index', () async {
      await index.replaceDocument(doc('a', 'x'), ['alpha beta', 'gamma']);
      await index.replaceDocument(doc('a', 'x'), ['delta']);
      expect(await index.searchKeyword('alpha'), isEmpty);
      expect(await index.searchKeyword('delta'), hasLength(1));
      expect(await index.chunkCount(), 1);
    });

    test('removeDocument and removeDocuments', () async {
      await index.replaceDocument(doc('a', 'x', ws: 'w1'), ['one']);
      await index.replaceDocument(doc('b', 'x', ws: 'w2'), ['two']);
      await index.replaceDocument(doc('c', 'x', ws: 'w2', kind: IndexKind.companion), ['three']);
      await index.removeDocument('a');
      expect(await index.chunkCount(), 2);
      await index.removeDocuments(workspaceId: 'w2', kind: IndexKind.companion);
      expect(await index.chunkCount(), 1);
      await index.removeDocuments(workspaceId: 'w2');
      expect(await index.chunkCount(), 0);
      expect(() => index.removeDocuments(), throwsArgumentError);
    });

    test('documentsByDate lists newest first', () async {
      await index.replaceDocument(doc('old', 'x', date: DateTime.utc(2026, 1, 1)), ['a']);
      await index.replaceDocument(doc('new', 'x', date: DateTime.utc(2026, 3, 1)), ['b']);
      final hits = await index.documentsByDate(filter: SearchFilter(from: DateTime.utc(2025, 12, 1)));
      expect(hits.map((h) => h.docId), ['new', 'old']);
    });
  });

  group('vectors', () {
    test('semantic search ranks by cosine similarity, filters, and deletes vectors with their chunk', () async {
      await index.replaceDocument(
        doc('a', 'x'),
        ['cats'],
        vectors: [
          vec([1, 0]),
        ],
        modelVersion: 'm1',
      );
      await index.replaceDocument(
        doc('b', 'x', ws: 'w2'),
        ['dogs'],
        vectors: [
          vec([0.9, 0.1]),
        ],
        modelVersion: 'm1',
      );
      await index.replaceDocument(
        doc('c', 'x'),
        ['tax'],
        vectors: [
          vec([0, 1]),
        ],
        modelVersion: 'm1',
      );
      final hits = await index.searchSemantic(vec([1, 0]), modelVersion: 'm1');
      expect(hits.map((h) => h.docId), ['a', 'b', 'c']);
      expect(hits.first.match, MatchKind.semantic);
      final scoped = await index.searchSemantic(
        vec([1, 0]),
        modelVersion: 'm1',
        filter: const SearchFilter(workspaceId: 'w2'),
      );
      expect(scoped.map((h) => h.docId), ['b']);
      expect(await index.searchSemantic(vec([1, 0]), modelVersion: 'other'), isEmpty);
      await index.removeDocument('a');
      expect(await index.vectorCount('m1'), 2);
    });

    test('chunks without vectors are found and filled; setVectors ignores a chunk that no longer exists', () async {
      await index.replaceDocument(doc('a', 'x'), ['one', 'two']);
      final pending = await index.chunksWithoutVectors('m1');
      expect(pending.map((p) => p.text), ['one', 'two']);
      await index.setVectors({
        pending.first.chunkId: vec([1, 2]),
        9999: vec([3]),
      }, 'm1');
      expect(await index.vectorCount('m1'), 1);
      expect((await index.chunksWithoutVectors('m1')).map((p) => p.text), ['two']);
    });

    test('a different embedding model version drops only the vectors', () async {
      await index.replaceDocument(
        doc('a', 'x'),
        ['one'],
        vectors: [
          vec([1]),
        ],
        modelVersion: 'm1',
      );
      expect(await index.adoptEmbeddingModel('m1'), isTrue);
      expect(await index.adoptEmbeddingModel('m1'), isFalse);
      await index.replaceDocument(
        doc('a', 'x'),
        ['one'],
        vectors: [
          vec([1]),
        ],
        modelVersion: 'm1',
      );
      expect(await index.adoptEmbeddingModel('m2'), isTrue);
      expect(await index.vectorCount('m1'), 0);
      expect(await index.chunkCount(), 1);
      expect(await index.searchKeyword('one'), hasLength(1));
    });

    test('vectors round trip as little-endian float32', () {
      final v = vec([1.5, -2, 0.25]);
      expect(decodeVector(encodeVector(v)), v);
    });
  });

  group('meta', () {
    test('checkpoints persist per key and can be cleared', () async {
      final t = DateTime.utc(2026, 5, 5, 1, 2, 3, 4, 5);
      expect(await index.checkpoint('sessions|p-u1'), isNull);
      await index.setCheckpoint('sessions|p-u1', t);
      expect(await index.checkpoint('sessions|p-u1'), t);
      await index.adoptEmbeddingModel('m1');
      await index.clearCheckpoints();
      expect(await index.checkpoint('sessions|p-u1'), isNull);
    });

    test('data survives a reopen', () async {
      await index.replaceDocument(doc('a', 'x'), ['persisted']);
      await index.setCheckpoint('k', DateTime.utc(2026));
      await index.close();
      index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
      expect(index.wasReset, isFalse);
      expect(await index.searchKeyword('persisted'), hasLength(1));
      expect(await index.checkpoint('k'), DateTime.utc(2026));
    });

    test('a different stored schema version resets the index', () async {
      final db = SqliteDatabase(path: '${dir.path}/other.db');
      await db.initialize();
      final first = await SqliteRetrievalIndex.withDatabase(db);
      expect(first.wasReset, isFalse);
      await first.replaceDocument(doc('a', 'x'), ['old data']);
      await db.execute("UPDATE meta SET value = '0' WHERE key = 'schemaVersion'");
      final second = await SqliteRetrievalIndex.withDatabase(db);
      expect(second.wasReset, isTrue);
      expect(await second.chunkCount(), 0);
      expect(await second.searchKeyword('old'), isEmpty);
      await db.close();
    });

    test('destroy removes the data and the files', () async {
      await index.replaceDocument(doc('a', 'x'), ['gone']);
      await index.destroy();
      expect(dir.listSync().where((e) => e.path.contains('.db')), isEmpty);
      index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
      expect(await index.chunkCount(), 0);
    });
  });

  group('IndexChunker', () {
    const chunker = IndexChunker();
    test('keeps short text whole and merges small paragraphs', () {
      expect(chunker.split('Hello world.'), ['Hello world.']);
      expect(chunker.split('One.\n\nTwo.\n\n\nThree.'), ['One. Two. Three.']);
      expect(chunker.split('  \n\n '), isEmpty);
    });
    test('splits long text at sentences and never exceeds the limit', () {
      final text = List.generate(60, (i) => 'Sentence number $i has some words in it.').join(' ');
      final chunks = chunker.split(text);
      expect(chunks.length, greaterThan(1));
      expect(chunks.every((c) => c.length <= kIndexChunkMaxChars), isTrue);
      expect(chunks.every((c) => c.endsWith('.')), isTrue);
      expect(chunks.join(' '), text);
    });
    test('cuts a single huge word run by length', () {
      final chunks = chunker.split('x' * 2000);
      expect(chunks.map((c) => c.length), [800, 800, 400]);
    });
  });
}
