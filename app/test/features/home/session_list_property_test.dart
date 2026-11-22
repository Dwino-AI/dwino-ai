import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:dwino_ai/features/home/session_deletion.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_session_repository.dart';

/// Writes a session document directly, with a chosen `updatedAt`, so ordering can be generated.
Future<void> _seed(FakeFirebaseFirestore db, String id, {required String ws, required String owner, required int minute}) =>
    db.collection('sessions').doc(id).set({
      'workspaceId': ws,
      'ownerId': owner,
      'title': id,
      'observation': '',
      'lastSeq': 0,
      'checkpointSeq': 0,
      'schemaVersion': 1,
      'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1).add(Duration(minutes: minute))),
    });

Future<void> _seedEvents(FakeFirebaseFirestore db, String sessionId, int count) async {
  final events = db.collection('sessions/$sessionId/events');
  for (var i = 1; i <= count; i++) {
    await events.doc(i.toString().padLeft(10, '0')).set({'seq': i, 'heavy': false, 'kind': 'system'});
  }
}

void main() {
  // Feature: dwino-ai-platform, Property 47: Session list ordering and deletion
  property('Feature: dwino-ai-platform, Property 47: the list is newest first, in pages of at most 25', () {
    forAll(
      combine2(
        // minute offsets of the user's sessions in this workspace, possibly repeated
        list(integer(min: 0, max: 300), maxLength: 70),
        // sessions of other workspaces or other owners, which never appear
        list(combine2(boolean(), integer(min: 0, max: 300)), maxLength: 10),
      ),
      (v) async {
        final (mine, others) = v;
        final db = FakeFirebaseFirestore();
        final repo = FirestoreSessionRepository(FirestoreRefs(db), ServerClock());
        for (var i = 0; i < mine.length; i++) {
          await _seed(db, 'm$i', ws: 'p-u1', owner: 'u1', minute: mine[i]);
        }
        for (var i = 0; i < others.length; i++) {
          final (otherWorkspace, minute) = others[i];
          await _seed(db, 'o$i', ws: otherWorkspace ? 'p-u2' : 'p-u1', owner: otherWorkspace ? 'u2' : 'u3', minute: minute);
        }

        final seen = <String>[];
        final times = <DateTime>[];
        PageCursor? cursor;
        var pages = 0;
        do {
          final page = await repo.list('p-u1', 'u1', after: cursor);
          expect(page.items.length, lessThanOrEqualTo(25));
          if (page.hasMore) expect(page.items.length, 25);
          for (final item in page.items) {
            final s = item.valueOrNull!;
            expect(s.workspaceId, 'p-u1');
            expect(s.ownerId, 'u1');
            seen.add(s.id);
            times.add(s.updatedAt!);
          }
          cursor = page.next;
          pages++;
        } while (cursor != null && pages < 10);

        expect(seen.toSet(), {for (var i = 0; i < mine.length; i++) 'm$i'});
        expect(seen.length, mine.length); // no row twice across pages
        for (var i = 1; i < times.length; i++) {
          expect(times[i].isAfter(times[i - 1]), isFalse); // updatedAt descending
        }
      },
      maxExamples: 40,
    );
  });

  property('Feature: dwino-ai-platform, Property 47: deleting removes the session and every event for any count', () {
    forAll(integer(min: 0, max: 1300), (eventCount) async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreSessionRepository(FirestoreRefs(db), ServerClock());
      await _seed(db, 's', ws: 'p-u1', owner: 'u1', minute: 0);
      await _seed(db, 'keep', ws: 'p-u1', owner: 'u1', minute: 1);
      await _seedEvents(db, 's', eventCount);
      await _seedEvents(db, 'keep', 3);

      final progress = <int>[];
      await repo.delete('s', onProgress: progress.add);

      expect((await db.collection('sessions/s/events').get()).docs, isEmpty);
      expect((await db.collection('sessions').doc('s').get()).exists, isFalse);
      // Batches of at most 400, reported as a running total that ends at the event count.
      for (var i = 0; i < progress.length; i++) {
        final step = progress[i] - (i == 0 ? 0 : progress[i - 1]);
        expect(step, inInclusiveRange(1, FirestoreSessionRepository.deleteBatchSize));
      }
      expect(progress.isEmpty ? 0 : progress.last, eventCount);
      // Other sessions are untouched.
      expect((await db.collection('sessions/keep/events').get()).docs, hasLength(3));
      expect((await db.collection('sessions').doc('keep').get()).exists, isTrue);
    }, maxExamples: 25);
  });

  property('Feature: dwino-ai-platform, Property 47: an interrupted deletion resumes until no event remains', () {
    forAll(
      combine2(integer(min: 1, max: 2500), list(integer(min: 1, max: 6), minLength: 1, maxLength: 4)),
      (v) async {
        final (count, failures) = v;
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = FakeSessionRepository()..seed('s', events: count);
        final service = SessionDeletionService(repo, PendingDeletionStore(prefs, 'u1'));

        // The first attempt and each restart may be interrupted at some batch.
        repo.failDeleteAtBatch = failures.first;
        try {
          await service.delete('s');
        } catch (_) {}
        for (final batch in failures.skip(1)) {
          repo.failDeleteAtBatch = batch;
          await service.resumePending();
        }
        // Starts keep resuming until the deletion completes.
        for (var start = 0; start < 10 && service.store.read().isNotEmpty; start++) {
          repo.failDeleteAtBatch = null;
          await service.resumePending();
        }

        expect(repo.sessions.containsKey('s'), isFalse);
        expect(repo.eventCounts.containsKey('s'), isFalse);
        expect(service.store.read(), isEmpty);
      },
    );
  });
}
