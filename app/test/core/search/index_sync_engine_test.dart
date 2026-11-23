import 'dart:io';

import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/search/sync/index_sync_engine.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:math';

import '../../helpers/fake_sync_source.dart';

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;
  late RetrievalService service;
  late FakeSyncSource sessions;
  late FakeSyncSource tombstones;
  Set<String>? allowed;
  var now = DateTime.utc(2026, 2, 1);

  IndexSyncEngine engine({int pageSize = 3}) => IndexSyncEngine(
    index: index,
    service: service,
    sources: [sessions, tombstones],
    pageSize: pageSize,
    allowedWorkspaces: () => allowed,
    now: () => now,
  );

  Future<Set<String>> indexed(String word) async => {for (final h in await index.searchKeyword(word)) h.docId};

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('index_sync_test');
    index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
    service = RetrievalService(index: index, semantic: () async => null);
    sessions = FakeSyncSource('sessions');
    tombstones = FakeSyncSource('tombstones');
    allowed = null;
    now = DateTime.utc(2026, 2, 1);
  });
  tearDown(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  test('syncs in pages of at most the page size and moves the checkpoint after each page', () async {
    for (var i = 1; i <= 7; i++) {
      sessions.add(fakeChange('d$i', 'alpha topic$i', minute: i));
    }
    await engine().syncAll();
    expect(await indexed('alpha'), {for (var i = 1; i <= 7; i++) 'd$i'});
    expect(await index.checkpoint('sessions'), DateTime.utc(2026, 1, 1, 0, 7));
    // A full page's checkpoint stops one timestamp early (see safeCheckpoint), so each page re-reads one document.
    expect(sessions.fetches, 4);
  });

  test('a failure in the middle of a page keeps the old checkpoint, and the next run converges', () async {
    for (var i = 1; i <= 5; i++) {
      sessions.add(fakeChange('d$i', 'alpha', minute: i));
    }
    final failing = IndexSyncEngine(
      index: index,
      service: _FailingService(service, failOn: 'sessions/d5'),
      sources: [sessions],
      pageSize: 3,
    );
    // d5's text is replaced by a failing upsert in the second page.
    sessions.changes[4] = SyncChange(
      updatedAt: sessions.changes[4].updatedAt,
      upsert: fakeDoc('sessions/d5', 'alpha', minute: 5),
    );
    await expectLater(failing.syncAll(), throwsStateError);
    expect(await index.checkpoint('sessions'), DateTime.utc(2026, 1, 1, 0, 2), reason: 'first page done, second not');
    await engine().syncAll();
    expect(await index.checkpoint('sessions'), DateTime.utc(2026, 1, 1, 0, 5));
    expect(await indexed('alpha'), {'d1', 'd2', 'd3', 'd4', 'sessions/d5'});
  });

  test('documents that share the timestamp of the end of a full page are not skipped', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    sessions.add(fakeChange('b', 'alpha', minute: 2));
    sessions.add(fakeChange('c', 'alpha', minute: 2));
    sessions.add(fakeChange('d', 'alpha', minute: 2)); // the page of 3 ends inside this group
    await engine().syncAll();
    expect(await indexed('alpha'), {'a', 'b', 'c', 'd'});
  });

  test('more documents with one timestamp than a page holds are all indexed', () async {
    for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) {
      sessions.add(fakeChange(id, 'alpha', minute: 1));
    }
    sessions.add(fakeChange('h', 'alpha', minute: 2));
    await engine().syncAll();
    expect(await indexed('alpha'), {'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'});
    expect(await index.checkpoint('sessions'), DateTime.utc(2026, 1, 1, 0, 2));
  });

  test('a second sync reads only what changed after the checkpoint', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    await engine().syncAll();
    sessions.fetches = 0;
    sessions.add(fakeChange('b', 'beta', minute: 2));
    await engine().syncAll();
    expect(await indexed('beta'), {'b'});
    expect(sessions.fetches, 1);
  });

  test('tombstones remove entries, and a document of a workspace that is not a membership is not indexed', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    sessions.add(fakeChange('x', 'alpha', workspace: 'p-other', minute: 2));
    allowed = {'p-u1'};
    await engine().syncAll();
    expect(await indexed('alpha'), {'a'});
    tombstones.add(SyncChange(updatedAt: DateTime.utc(2026, 1, 1, 0, 3), remove: const ['a']));
    await engine().syncAll();
    expect(await indexed('alpha'), isEmpty);
  });

  test('a text that became empty removes the entry', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    await engine().syncAll();
    sessions.add(SyncChange(updatedAt: DateTime.utc(2026, 1, 1, 0, 2), remove: const ['a']));
    await engine().syncAll();
    expect(await indexed('alpha'), isEmpty);
  });

  test('foreground listeners apply changes and move the checkpoint', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    final e = engine();
    await e.syncAll();
    await e.attachListeners(onError: (_) {});
    sessions.live.add([fakeChange('b', 'gamma', minute: 5)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await indexed('gamma'), {'b'});
    expect(await index.checkpoint('sessions'), DateTime.utc(2026, 1, 1, 0, 5));
    await e.detachListeners();
  });

  test('a membership that ends removes its entries and clears the checkpoints so a rejoin is indexed again', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    sessions.add(fakeChange('t', 'alpha', workspace: 'w-teacher', minute: 2));
    final e = engine();
    await e.syncAll();
    expect(await indexed('alpha'), {'a', 't'});
    await e.applyMemberships({'p-u1'});
    expect(await indexed('alpha'), {'a'});
    expect(await index.checkpoint('sessions'), isNull);
    await e.applyMemberships({}); // unknown memberships change nothing
    expect(await indexed('alpha'), {'a'});
  });

  test('a workspace joined after its documents were skipped is indexed from the start', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    sessions.add(fakeChange('t', 'alpha', workspace: 'w-teacher', minute: 2));
    allowed = {'p-u1'};
    final e = engine();
    await e.applyMemberships(allowed!);
    await e.syncAll();
    expect(await indexed('alpha'), {'a'});
    allowed = {'p-u1', 'w-teacher'};
    await e.applyMemberships(allowed!);
    await e.syncAll();
    expect(await indexed('alpha'), {'a', 't'});
  });

  test('an index that was not fully synced for longer than the tombstone lifetime is rebuilt', () async {
    sessions.add(fakeChange('a', 'alpha', minute: 1));
    await engine().syncAll();
    await index.replaceDocument(fakeDoc('stale', 'alpha'), ['alpha stale']); // a deletion whose tombstone was purged
    now = now.add(kMaxIndexAge + const Duration(days: 1));
    await engine().syncAll();
    expect(await indexed('alpha'), {'a'});
  });

  group('IndexSyncRunner', () {
    test('retries with growing backoff after failures and then attaches the listeners', () async {
      sessions.add(fakeChange('a', 'alpha', minute: 1));
      sessions.failNextFetch = StateError('offline');
      final delays = <Duration>[];
      final runner = IndexSyncRunner(engine: engine(), random: _MaxRandom(), sleep: (d) async => delays.add(d));
      await runner.start();
      expect(delays, [const Duration(seconds: 1)]);
      expect(await indexed('alpha'), {'a'});
      expect(runner.isRunning, isTrue);
      await runner.stop();
      expect(runner.isRunning, isFalse);
    });

    test('backoff never exceeds five minutes', () {
      expect(Backoff.background.maxDelay(0), const Duration(seconds: 1));
      expect(Backoff.background.maxDelay(20), const Duration(minutes: 5));
    });

    test('stop ends the retry loop', () async {
      sessions.failNextFetch = StateError('offline');
      late IndexSyncRunner runner;
      runner = IndexSyncRunner(
        engine: engine(),
        sleep: (_) async {
          await runner.stop();
        },
      );
      await runner.start();
      expect(runner.isRunning, isFalse);
    });
  });
}

class _MaxRandom implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  bool nextBool() => true;
  @override
  double nextDouble() => 1;
}

/// A service whose upsert of one document fails once.
class _FailingService extends RetrievalService {
  final RetrievalService inner;
  final String failOn;
  bool failed = false;
  _FailingService(this.inner, {required this.failOn}) : super(index: inner.index, semantic: inner.semantic);

  @override
  Future<void> upsert(IndexDocument doc) async {
    if (doc.docId == failOn && !failed) {
      failed = true;
      throw StateError('boom');
    }
    return inner.upsert(doc);
  }
}
