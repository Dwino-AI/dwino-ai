import 'dart:io';

import 'package:dwino_ai/core/search/index_chunker.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/search/sync/index_sync_engine.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../helpers/fake_sync_source.dart';

const _workspaces = ['p-u1', 'w-a', 'w-b'];

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('scope_property_test');
    index = await SqliteRetrievalIndex.open('p40', directory: dir.path);
  });
  tearDownAll(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  // Feature: dwino-ai-platform, Property 40: Index scope and removal (Student scope)
  property('Feature: dwino-ai-platform, Property 40: Index scope and removal', () {
    final doc = combine3(integer(min: 0, max: 9), integer(min: 0, max: 2), integer(min: 1, max: 1500));
    final members = list(integer(min: 1, max: 2), maxLength: 2); // Workspaces besides the personal one
    forAll(combine4(list(doc, maxLength: 10), list(integer(min: 0, max: 9), maxLength: 5), members, members), (
      v,
    ) async {
      final (docs, deleted, firstMembers, laterMembers) = v;
      await index.clearAll();
      Set<String> allowedFrom(List<int> extra) => {'p-u1', for (final i in extra) _workspaces[i]};
      var allowed = allowedFrom(firstMembers);

      // Text only: the sources hand over strings, never bytes. Long texts are split into chunks of at most 800.
      final byId = <int, (int, int)>{for (final (id, ws, length) in docs) id: (ws, length)};
      final sessions = FakeSyncSource('sessions');
      final tombstones = FakeSyncSource('tombstones');
      final texts = <String, String>{};
      var minute = 1;
      for (final MapEntry(key: id, value: (ws, length)) in byId.entries) {
        final text = List.filled(length, 'alpha').join(' ').substring(0, length);
        texts['d$id'] = text;
        sessions.add(fakeChange('d$id', text, workspace: _workspaces[ws], minute: minute++ % 50));
      }
      for (final id in deleted.toSet()) {
        tombstones.add(SyncChange(updatedAt: DateTime.utc(2026, 1, 1, 1, id), remove: ['d$id']));
      }
      final service = RetrievalService(index: index, semantic: () async => null);
      final engine = IndexSyncEngine(
        index: index,
        service: service,
        sources: [sessions, tombstones],
        allowedWorkspaces: () => allowed,
      );

      await engine.applyMemberships(allowed);
      await engine.syncAll();
      // Memberships end (or come back): the entries follow, and a later full read does not bring them back.
      allowed = allowedFrom(laterMembers);
      await engine.applyMemberships(allowed);
      await engine.syncAll();

      const chunker = IndexChunker();
      final deletedIds = {for (final id in deleted) 'd$id'};
      final present = <String>{};
      for (final MapEntry(:key, :value) in texts.entries) {
        final chunks = await index.chunkTexts(key);
        if (chunks.isNotEmpty) present.add(key);
        final source = byId[int.parse(key.substring(1))]!;
        final inScope = allowed.contains(_workspaces[source.$1]);
        final tombstoned = deletedIds.contains(key);
        expect(chunks.isNotEmpty, inScope && !tombstoned, reason: '$key scope=$inScope tombstoned=$tombstoned');
        if (chunks.isNotEmpty) {
          expect(chunks, chunker.split(value), reason: 'only the text of the document is indexed');
          expect(chunks.every((c) => c.length <= kIndexChunkMaxChars), isTrue);
        }
      }
      // Nothing else is in the index: every entry belongs to a known document.
      final total = [for (final k in present) (await index.chunkTexts(k)).length].fold(0, (a, b) => a + b);
      expect(await index.chunkCount(), total);
    });
  });
}
