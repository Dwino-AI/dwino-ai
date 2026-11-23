import 'dart:io';

import 'package:dwino_ai/core/search/index_chunker.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/search/sync/index_sync_engine.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../helpers/fake_sync_source.dart';

/// A service whose upsert fails once at each of the given call numbers (counted across attempts).
class _FlakyService extends RetrievalService {
  final Set<int> failAt;
  int calls = 0;
  _FlakyService({required super.index, required super.semantic, required this.failAt});

  @override
  Future<void> upsert(IndexDocument doc) async {
    final n = calls++;
    if (failAt.contains(n)) throw StateError('injected failure $n');
    return super.upsert(doc);
  }
}

const _words = ['alpha', 'beta', 'gamma', 'delta', 'omega'];

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('sync_property_test');
    index = await SqliteRetrievalIndex.open('p39', directory: dir.path);
  });
  tearDownAll(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  // Feature: dwino-ai-platform, Property 39: Incremental sync checkpoint safety
  property('Feature: dwino-ai-platform, Property 39: Incremental sync checkpoint safety', () {
    final doc = combine3(
      integer(min: 0, max: 11),
      integer(min: 1, max: 6),
      list(integer(min: 0, max: 4), minLength: 1, maxLength: 3),
    );
    forAll(combine3(list(doc, maxLength: 14), integer(min: 1, max: 5), list(integer(min: 0, max: 25), maxLength: 4)), (
      v,
    ) async {
      final (docs, pageSize, failures) = v;
      await index.clearAll();
      // One version per id (the last), with ties in `updatedAt` on purpose.
      final byId = <int, (int, List<int>)>{for (final (id, minute, ws) in docs) id: (minute, ws)};
      final source = FakeSyncSource('sessions');
      final texts = <String, String>{};
      for (final MapEntry(key: id, value: (minute, ws)) in byId.entries) {
        final text = ws.map((w) => _words[w]).join(' ');
        texts['d$id'] = text;
        source.add(fakeChange('d$id', text, minute: minute));
      }
      final embedder = CountingEmbedder();
      final service = _FlakyService(
        index: index,
        semantic: () async => (embedder: embedder, version: 'm1'),
        failAt: failures.toSet(),
      );
      final engine = IndexSyncEngine(index: index, service: service, sources: [source], pageSize: pageSize);

      Future<void> expectSafeCheckpoint(DateTime? before) async {
        final cp = await index.checkpoint('sessions');
        if (cp == null) return;
        if (before != null) expect(cp.isBefore(before), isFalse, reason: 'a checkpoint never moves back');
        // Everything at or before the checkpoint is in the index: nothing can be skipped.
        for (final c in source.changes) {
          if (!c.updatedAt.isAfter(cp)) {
            expect(await index.chunkTexts(c.upsert!.docId), isNotEmpty, reason: '${c.upsert!.docId} <= checkpoint');
          }
        }
      }

      var done = false;
      DateTime? previous;
      for (var attempt = 0; attempt < 40 && !done; attempt++) {
        try {
          await engine.syncAll();
          done = true;
        } on StateError {
          // A failure keeps the index usable and the checkpoint safe.
        }
        await expectSafeCheckpoint(previous);
        previous = await index.checkpoint('sessions');
      }
      expect(done, isTrue, reason: 'the sync converges once failures stop');
      // No page is larger than the page size (at most 100), except when more documents share one timestamp than a
      // page holds: then the page doubles until that group fits.
      final groups = <int, int>{};
      for (final (minute, _) in byId.values) {
        groups[minute] = (groups[minute] ?? 0) + 1;
      }
      final largestGroup = groups.values.fold(0, (a, b) => a > b ? a : b);
      var allowed = pageSize;
      while (allowed <= largestGroup) {
        allowed *= 2;
      }
      expect(source.maxLimit, lessThanOrEqualTo(allowed));
      if (largestGroup < pageSize) expect(source.maxLimit, lessThanOrEqualTo(pageSize));
      expect(pageSize, lessThanOrEqualTo(kSyncPageSize));

      // The index equals the one a failure-free run builds.
      const chunker = IndexChunker();
      for (final MapEntry(:key, :value) in texts.entries) {
        expect(await index.chunkTexts(key), chunker.split(value));
      }
      expect(await index.chunkCount(), texts.length);

      service.failAt.clear();
      // A second sync changes nothing and embeds nothing; new documents are the only ones embedded.
      embedder.calls = 0;
      await engine.syncAll();
      expect(embedder.calls, 0, reason: 'unchanged documents are never embedded again');
      for (var i = 0; i < 3; i++) {
        source.add(fakeChange('new$i', 'fresh ${_words[i]} text', minute: 7 + i));
      }
      await engine.syncAll();
      expect(embedder.calls, 3, reason: 'only the documents changed after the checkpoint are embedded');
    });
  });
}
