// Every paged repository query of Release 1 runs against many documents: the default page is 25, no page is larger
// than 50, a walk through the pages returns every document once in order, and the index source never returns more than
// it is asked for (Requirements 15, 20, 33.3). The declared indexes are checked against the same queries by
// `tests/query-plan` (every query in `queries.json` runs in the Firestore emulator and must have its index).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_content_repositories.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_index_source_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = 130;

/// Walks every page with [read] and returns the ids in the order they came, checking each page's size.
Future<List<String>> walk(
  Future<Page<String>> Function(PageCursor? after, int? limit) read, {
  int? limit,
  required int expectedMax,
}) async {
  final seen = <String>[];
  PageCursor? cursor;
  var pages = 0;
  do {
    final page = await read(cursor, limit);
    expect(page.items.length, lessThanOrEqualTo(expectedMax), reason: 'page ${pages + 1}');
    expect(page.items, isNotEmpty);
    seen.addAll(page.items);
    cursor = page.next;
    pages++;
  } while (cursor != null && pages < 50);
  return seen;
}

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRefs refs;
  final base = DateTime.utc(2026, 3, 1);
  Timestamp at(int i) => Timestamp.fromDate(base.add(Duration(minutes: i)));

  setUp(() {
    db = FakeFirebaseFirestore();
    refs = FirestoreRefs(db);
  });

  test('sessions list: pages of 25 by default, at most 50, newest first, none lost or repeated', () async {
    final repo = FirestoreSessionRepository(refs, ServerClock(deviceNow: () => base));
    for (var i = 0; i < _total; i++) {
      await db.doc('sessions/s${i.toString().padLeft(3, '0')}').set({
        'workspaceId': 'p-u',
        'ownerId': 'u',
        'title': 't$i',
        'schemaVersion': 1,
        'createdAt': at(i),
        'updatedAt': at(i),
      });
    }
    await db.doc('sessions/other').set({
      'workspaceId': 'p-v',
      'ownerId': 'v',
      'title': 'x',
      'schemaVersion': 1,
      'createdAt': at(0),
      'updatedAt': at(0),
    });
    Future<Page<String>> read(PageCursor? after, int? limit) async {
      final page = await repo.list('p-u', 'u', after: after, limit: limit);
      return Page(items: [for (final s in page.items) s.valueOrNull!.id], next: page.next);
    }

    final first = await read(null, null);
    expect(first.items, hasLength(25), reason: 'the default page');
    expect((await read(null, 500)).items, hasLength(50), reason: 'the largest page');
    final all = await walk(read, expectedMax: 25);
    expect(all, hasLength(_total));
    expect(all.toSet(), hasLength(_total));
    expect(all.first, 's${(_total - 1).toString().padLeft(3, '0')}');
    expect(all.last, 's000');
    expect((await walk(read, limit: 1000, expectedMax: 50)), hasLength(_total));
  });

  test('events metadata: pages of at most 50 by sequence number, never a heavy event', () async {
    final repo = FirestoreEventRepository(refs);
    for (var i = 1; i <= _total; i++) {
      await refs
          .events('s1')
          .doc(EventId.meta(i))
          .set(
            SessionEvent(
              id: EventId.meta(i),
              ownerId: 'u',
              deviceId: 'd',
              seq: i,
              t: i,
              payload: EventPayload.speech(text: 's$i', startMs: 0, durationMs: 1),
            ),
          );
      if (i % 10 == 0) {
        await refs
            .events('s1')
            .doc(EventId.heavy(i, 0))
            .set(
              SessionEvent(
                id: EventId.heavy(i, 0),
                ownerId: 'u',
                deviceId: 'd',
                seq: i,
                t: i,
                payload: EventPayload.turnVideo(part: 0, parts: 1, video: Uint8List(4)),
              ),
            );
      }
    }
    Future<Page<String>> read(PageCursor? after, int? limit) async {
      final page = await repo.metadataPage('s1', after: after, limit: limit);
      expect(page.items.every((e) => !e.isHeavy), isTrue);
      return Page(items: [for (final e in page.items) e.id], next: page.next);
    }

    final all = await walk(read, limit: 1000, expectedMax: kMaxPageSize);
    expect(all, [for (var i = 1; i <= _total; i++) EventId.meta(i)]);
    expect((await walk(read, expectedMax: kDefaultPageSize)), hasLength(_total));
  });

  test('ledger: pages of 25 of the member own entries, newest first', () async {
    final repo = FirestoreCreditsRepository(refs);
    for (var i = 0; i < _total; i++) {
      await db.doc('workspaces/w/ledger/r$i:settle').set({
        'type': 'settle',
        'amountMicro': -10,
        'balanceAfterMicro': 100,
        'reason': 'tutor_turn',
        'requestId': 'r$i',
        'actorId': i.isEven ? 'u' : 'other',
        'createdAt': at(i),
      });
    }
    Future<Page<String>> read(PageCursor? after, int? limit) async {
      final page = await repo.ledger('w', 'u', after: after, limit: limit);
      return Page(items: [for (final e in page.items) e.requestId], next: page.next);
    }

    final all = await walk(read, expectedMax: kDefaultPageSize);
    expect(all, hasLength(_total ~/ 2));
    expect(all.first, 'r${_total - 2}');
    expect(all.every((id) => int.parse(id.substring(1)).isEven), isTrue, reason: 'only the member own entries');
  });

  test('companion results: one Workspace, newest first, in pages', () async {
    final repo = FirestoreCompanionRepository(refs);
    for (var i = 0; i < 60; i++) {
      await db.doc('users/u/companionResults/c$i').set({
        'workspaceId': i < 40 ? 'p-u' : 'w2',
        'tool': 'quiz',
        'input': '',
        'output': '{}',
        'producedBy': 'cloud',
        'schemaVersion': 1,
        'createdAt': at(i),
        'updatedAt': at(i),
      });
    }
    Future<Page<String>> read(PageCursor? after, int? limit) async {
      final page = await repo.list('u', 'p-u', after: after, limit: limit);
      return Page(items: [for (final r in page.items) r.id], next: page.next);
    }

    final all = await walk(read, expectedMax: kDefaultPageSize);
    expect(all, [for (var i = 39; i >= 0; i--) 'c$i']);
  });

  test('index source: never more than asked, oldest first, the same for every collection', () async {
    final repo = FirestoreIndexSourceRepository(refs);
    for (var i = 0; i < _total; i++) {
      await db.doc('users/u/tombstones/t$i').set({
        'collection': 'sessions',
        'docId': 'd$i',
        'updatedAt': at(i),
        'purgeAt': at(i),
      });
      await db.doc('sessionSummaries/m$i').set({
        'ownerId': 'u',
        'workspaceId': 'p-u',
        'text': 't',
        'createdBy': 'u',
        'updatedAt': at(i),
      });
    }
    final since = base.subtract(const Duration(minutes: 1));
    for (final limit in [1, 25, 100]) {
      final tombstones = await repo.tombstonesChangedSince('u', since, limit: limit);
      final summaries = await repo.summariesChangedSince('u', since, limit: limit);
      expect(tombstones, hasLength(limit));
      expect(summaries, hasLength(limit));
      expect(tombstones.first.docId, 'd0');
      expect(summaries.first.id, 'm0');
    }
  });

  test('the query catalogue names real source files and agrees with the declared collections', () {
    final catalogue = jsonDecode(File('../tests/query-plan/queries.json').readAsStringSync()) as Map<String, Object?>;
    final queries = (catalogue['queries'] as List).cast<Map<String, Object?>>();
    expect(queries, isNotEmpty);
    for (final q in queries) {
      final source = q['source'] as String?;
      if (source == null) continue;
      // Operator queries (Admin SDK scripts) live outside the app, in `tools/`.
      final file = source.startsWith('tools/') ? File('../$source') : File('lib/$source');
      expect(file.existsSync(), isTrue, reason: '${q['name']} points at $source');
    }
    final names = queries.map((q) => q['name']).toList();
    expect(names.toSet(), hasLength(names.length), reason: 'query names are unique');
    final markers = (catalogue['sourceMarkers'] as Map<String, Object?>).keys;
    for (final file in markers) {
      expect(File('lib/$file').existsSync(), isTrue, reason: file);
    }
  });
}
