import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/lease_logic.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_content_repositories.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_index_source_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_tombstones.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_workspace_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

SessionEvent metaEvent(int seq, {int kind = 2}) {
  final payload = switch (kind) {
    0 => EventPayload.studentTurn(durationMs: seq),
    _ => EventPayload.speech(text: 's$seq', startMs: 0, durationMs: 1),
  };
  return SessionEvent(id: EventId.meta(seq), ownerId: 'u', deviceId: 'd', seq: seq, t: seq, payload: payload);
}

SessionEvent videoEvent(int seq, int part, int parts, Uint8List bytes) => SessionEvent(
  id: EventId.heavy(seq, part),
  ownerId: 'u',
  deviceId: 'd',
  seq: seq,
  t: seq,
  payload: EventPayload.turnVideo(part: part, parts: parts, video: bytes),
);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRefs refs;
  late DateTime now;
  late ServerClock clock;

  setUp(() {
    db = FakeFirebaseFirestore();
    refs = FirestoreRefs(db);
    now = DateTime.utc(2026, 3, 1, 12);
    clock = ServerClock(deviceNow: () => now);
  });

  group('profile', () {
    test('create, read, and update only the given fields so unknown fields survive', () async {
      final repo = FirestoreProfileRepository(refs);
      await repo.create(const UserProfile(uid: 'u1', displayName: 'Ada'));
      await db.doc('users/u1').update({'futureField': 'keep me'});

      await repo.update('u1', displayName: 'Ada L', inferencePreference: InferencePreference.onDeviceWithCloudFallback);

      final raw = (await db.doc('users/u1').get()).data()!;
      expect(raw['futureField'], 'keep me');
      expect(raw['displayName'], 'Ada L');
      expect(raw['inferencePreference'], 'on_device_with_cloud_fallback');
      expect(raw.containsKey('birthYear'), isFalse);
      final read = (await repo.get('u1'))!.valueOrNull!;
      expect(read.inferencePreference, InferencePreference.onDeviceWithCloudFallback);
    });

    test('update sends the birth year and month only when given', () async {
      final repo = FirestoreProfileRepository(refs);
      await repo.create(const UserProfile(uid: 'u3', displayName: 'Ada'));
      await repo.update('u3', birthYear: 2010, birthMonth: 5);
      var raw = (await db.doc('users/u3').get()).data()!;
      expect((raw['birthYear'], raw['birthMonth']), (2010, 5));
      await repo.update('u3', displayName: 'Ada L');
      raw = (await db.doc('users/u3').get()).data()!;
      expect((raw['birthYear'], raw['birthMonth']), (2010, 5));
      expect((await repo.get('u3'))!.valueOrNull!.birthMonth, 5);
    });
    test('a profile written by a newer app version is read as Forward', () async {
      await db.doc('users/u2').set({'uid': 'u2', 'displayName': 'X', 'schemaVersion': 99});
      final loaded = await FirestoreProfileRepository(refs).get('u2');
      expect(loaded, isA<Forward<UserProfile>>());
    });

    test('markDeletionPending, consents and withdrawal', () async {
      final repo = FirestoreProfileRepository(refs);
      await repo.create(const UserProfile(uid: 'u3', displayName: 'Ada'));
      await repo.markDeletionPending('u3');
      expect((await db.doc('users/u3').get()).data()!['deletionPending'], true);

      final id = await repo.addConsent('u3', const ConsentRecord(id: '', type: ConsentType.terms, version: '2026-01'));
      expect((await repo.consents('u3')).single.version, '2026-01');
      await repo.withdrawConsent('u3', id);
      expect((await repo.consents('u3')).single.withdrawnAt, isNotNull);
    });
  });

  group('sessions', () {
    test('create records the lease, list orders by updatedAt descending in pages, rename keeps other fields', () async {
      final repo = FirestoreSessionRepository(refs, clock);
      final ids = <String>[];
      for (var i = 0; i < 5; i++) {
        ids.add(
          await repo.create(workspaceId: 'p-u', ownerId: 'u', title: 'S$i', deviceId: 'd', models: {'tutor_llm': 'm'}),
        );
        await Future<void>.delayed(const Duration(milliseconds: 2));
        // Distinct update times so the order is defined.
        await db.doc('sessions/${ids.last}').update({'updatedAt': Timestamp.fromDate(now.add(Duration(minutes: i)))});
      }
      await repo.create(workspaceId: 'p-other', ownerId: 'u', title: 'elsewhere', deviceId: 'd');

      final first = await repo.list('p-u', 'u', limit: 2);
      expect(first.items.map((s) => s.valueOrNull!.title), ['S4', 'S3']);
      expect(first.hasMore, isTrue);
      final second = await repo.list('p-u', 'u', after: first.next, limit: 2);
      expect(second.items.map((s) => s.valueOrNull!.title), ['S2', 'S1']);
      final third = await repo.list('p-u', 'u', after: second.next, limit: 2);
      expect(third.items.map((s) => s.valueOrNull!.title), ['S0']);
      expect(third.hasMore, isFalse);

      final created = (await repo.get(ids.first))!.valueOrNull!;
      expect(created.lease!.deviceId, 'd');
      expect(created.lease!.expiresAt, now.add(kLeaseTtl));
      expect(created.models, {'tutor_llm': 'm'});

      await repo.rename(ids.first, 'Renamed');
      final renamed = (await repo.get(ids.first))!.valueOrNull!;
      expect(renamed.title, 'Renamed');
      expect(renamed.models, {'tutor_llm': 'm'});
    });

    test('page sizes are clamped to 50', () {
      expect(clampPageSize(null), 25);
      expect(clampPageSize(500), 50);
      expect(clampPageSize(0), 1);
    });

    test('lease: acquire, held by another device, renew, takeover, release', () async {
      final repo = FirestoreSessionRepository(refs, clock);
      final id = await repo.create(workspaceId: 'p-u', ownerId: 'u', title: 'S', deviceId: 'A');

      await expectLater(repo.acquireLease(id, 'B'), throwsA(isA<LeaseHeldException>()));
      expect((await repo.acquireLease(id, 'A')).deviceId, 'A'); // own lease

      now = now.add(const Duration(seconds: 30));
      final renewed = await repo.renewLease(id, 'A');
      expect(renewed.expiresAt, now.add(kLeaseTtl));

      expect((await repo.takeOverLease(id, 'B')).deviceId, 'B');
      await expectLater(repo.renewLease(id, 'A'), throwsA(isA<LeaseHeldException>()));

      await repo.releaseLease(id, 'B');
      expect((await repo.acquireLease(id, 'A')).deviceId, 'A'); // released leases are free

      now = now.add(const Duration(minutes: 5)); // expiry frees it too
      expect((await repo.acquireLease(id, 'C')).deviceId, 'C');
    });

    test('lease renewal does not change updatedAt, so the list order is stable', () async {
      final repo = FirestoreSessionRepository(refs, clock);
      final id = await repo.create(workspaceId: 'p-u', ownerId: 'u', title: 'S', deviceId: 'A');
      final before = (await db.doc('sessions/$id').get()).data()!['updatedAt'];
      await repo.renewLease(id, 'A');
      expect((await db.doc('sessions/$id').get()).data()!['updatedAt'], before);
    });

    test('delete removes every event in batches of at most 400, then the session, and can be repeated', () async {
      final repo = FirestoreSessionRepository(refs, clock);
      final id = await repo.create(workspaceId: 'p-u', ownerId: 'u', title: 'S', deviceId: 'A');
      final events = refs.events(id);
      for (var i = 1; i <= 850; i++) {
        await events.doc(EventId.meta(i)).set(metaEvent(i));
      }
      final progress = <int>[];
      await repo.delete(id, onProgress: progress.add);
      expect(progress, [400, 800, 850]);
      expect((await db.collection('sessions/$id/events').get()).docs, isEmpty);
      expect((await db.doc('sessions/$id').get()).exists, isFalse);
      await repo.delete(id); // idempotent
      final tombstones = (await db.collection('users/u/tombstones').get()).docs;
      expect(tombstones.map((d) => (d.data()['collection'], d.data()['docId'])), [('sessions', id)]);
    });
  });
  group('index source', () {
    test('returns the documents of one owner after a timestamp, oldest first, limited, and tombstones too', () async {
      final repo = FirestoreIndexSourceRepository(refs);
      final sessions = FirestoreSessionRepository(refs, clock);
      final ids = <String>[];
      for (var i = 0; i < 3; i++) {
        final id = await sessions.create(workspaceId: 'p-u', ownerId: 'u', title: 'S$i', deviceId: 'A');
        await db.doc('sessions/$id').update({'updatedAt': Timestamp.fromDate(now.add(Duration(hours: i)))});
        ids.add(id);
      }
      final other = await sessions.create(workspaceId: 'p-v', ownerId: 'v', title: 'X', deviceId: 'B');
      await db.doc('sessions/$other').update({'updatedAt': Timestamp.fromDate(now.add(const Duration(hours: 5)))});
      final since = now.subtract(const Duration(minutes: 1));
      expect((await repo.sessionsChangedSince('u', since)).map((v) => (v as Current<TutorSession>).value.id), ids);
      expect((await repo.sessionsChangedSince('u', since, limit: 2)), hasLength(2));
      expect((await repo.sessionsChangedSince('u', now.add(const Duration(hours: 1)))), hasLength(1));
      expect(repo.watchSessionsChangedSince('u', now.add(const Duration(hours: 1))).first, completion(hasLength(1)));

      await refs.summaries
          .doc('s1')
          .set(const SessionSummary(id: 's1', ownerId: 'u', workspaceId: 'p-u', text: 't', createdBy: 'u'));
      await db.doc('sessionSummaries/s1').update({'updatedAt': Timestamp.fromDate(now)});
      expect((await repo.summariesChangedSince('u', since)).map((s) => s.id), ['s1']);
      expect(await repo.summariesChangedSince('v', since), isEmpty);

      await refs
          .tombstones('u')
          .doc('t1')
          .set(Tombstone(id: '', collection: 'sessions', docId: 'x', updatedAt: now, purgeAt: now));
      expect((await repo.tombstonesChangedSince('u', since)).map((t) => t.docId), ['x']);
      expect(await repo.tombstonesChangedSince('u', now), isEmpty);
    });
  });

  group('events', () {
    late String sessionId;
    late FirestoreEventRepository events;

    setUp(() async {
      sessionId = await FirestoreSessionRepository(
        refs,
        clock,
      ).create(workspaceId: 'p-u', ownerId: 'u', title: 'S', deviceId: 'd');
      events = FirestoreEventRepository(refs);
    });

    test('a student turn writes a metadata and a heavy event with the same sequence number in one batch', () async {
      await events.appendBatch(
        sessionId: sessionId,
        events: [
          metaEvent(1, kind: 0),
          videoEvent(1, 0, 1, Uint8List.fromList([1, 2, 3])),
        ],
      );
      final docs = (await db.collection('sessions/$sessionId/events').get()).docs.map((d) => d.id).toSet();
      expect(docs, {'0000000001', '0000000001-00'});
      expect((await db.doc('sessions/$sessionId').get()).data()!['lastSeq'], 1);
    });

    test('appending the same batch twice creates no duplicate documents', () async {
      final batch = [metaEvent(1), metaEvent(2)];
      await events.appendBatch(sessionId: sessionId, events: batch);
      await events.appendBatch(sessionId: sessionId, events: batch);
      expect((await db.collection('sessions/$sessionId/events').get()).docs.length, 2);
    });

    test('lastSeq and checkpointSeq move in the same batch as the events', () async {
      await events.appendBatch(
        sessionId: sessionId,
        events: [metaEvent(1), metaEvent(2), metaEvent(3)],
        checkpointSeq: 3,
      );
      final session = (await db.doc('sessions/$sessionId').get()).data()!;
      expect(session['lastSeq'], 3);
      expect(session['checkpointSeq'], 3);
      expect(await events.highestSeq(sessionId), 3);
    });

    test('rejects a wrong id and a batch that advances more than 20 sequence numbers', () async {
      final wrong = SessionEvent(
        id: 'nope',
        ownerId: 'u',
        deviceId: 'd',
        seq: 1,
        t: 0,
        payload: const EventPayload.system(code: 'x'),
      );
      await expectLater(events.appendBatch(sessionId: sessionId, events: [wrong]), throwsArgumentError);
      await expectLater(
        events.appendBatch(
          sessionId: sessionId,
          events: [for (var i = 1; i <= EventRepository.maxSeqAdvance + 1; i++) metaEvent(i)],
        ),
        throwsArgumentError,
      );
    });

    test('heavy payloads load on demand as the joined parts, and an incomplete payload is missing', () async {
      await events.appendBatch(
        sessionId: sessionId,
        events: [
          videoEvent(5, 0, 3, Uint8List.fromList([1, 2])),
          videoEvent(5, 1, 3, Uint8List.fromList([3])),
          videoEvent(5, 2, 3, Uint8List.fromList([4, 5])),
        ],
      );
      expect(await events.loadHeavy(sessionId, 5), Uint8List.fromList([1, 2, 3, 4, 5]));
      expect(await events.loadHeavy(sessionId, 6), isNull);
      await events.appendBatch(
        sessionId: sessionId,
        events: [
          videoEvent(7, 0, 2, Uint8List.fromList([1])),
        ],
      );
      expect(await events.loadHeavy(sessionId, 7), isNull);
    });

    test('updateTranscript changes only the transcript fields', () async {
      await events.appendBatch(sessionId: sessionId, events: [metaEvent(1, kind: 0)]);
      await events.updateTranscript(sessionId, 1, transcript: 'hello', status: TranscriptStatus.done);
      final stored = (await db.doc('sessions/$sessionId/events/${EventId.meta(1)}').get()).data()!;
      expect(stored['transcript'], 'hello');
      expect(stored['transcriptStatus'], 'done');
      expect(stored['durationMs'], 1);
    });

    test('lastStudentTurns returns the newest turns first', () async {
      await events.appendBatch(
        sessionId: sessionId,
        events: [metaEvent(1, kind: 0), metaEvent(2), metaEvent(3, kind: 0), metaEvent(4, kind: 0)],
      );
      expect((await events.lastStudentTurns(sessionId, 2)).map((e) => e.seq), [4, 3]);
    });

    test('conversationEvents returns the student turns and tutor replies after a sequence number, oldest first', () async {
      SessionEvent reply(int seq) => SessionEvent(
        id: EventId.meta(seq),
        ownerId: 'u',
        deviceId: 'd',
        seq: seq,
        t: seq,
        payload: const EventPayload.tutorReply(),
      );
      SessionEvent system(int seq) => SessionEvent(
        id: EventId.meta(seq),
        ownerId: 'u',
        deviceId: 'd',
        seq: seq,
        t: seq,
        payload: const EventPayload.system(code: 'x'),
      );
      await events.appendBatch(
        sessionId: sessionId,
        events: [metaEvent(1, kind: 0), reply(2), system(3), metaEvent(4, kind: 0), reply(5)],
      );
      expect((await events.conversationEvents(sessionId)).map((e) => e.seq), [1, 2, 4, 5]);
      expect((await events.conversationEvents(sessionId, afterSeq: 2)).map((e) => e.seq), [4, 5]);
      expect(await events.conversationEvents(sessionId, afterSeq: 5), isEmpty);
    });
    // Feature: dwino-ai-platform, Property 25: Metadata queries never load heavy documents
    property('Feature: dwino-ai-platform, Property 25: Metadata pages hold only metadata events, ordered by sequence number, at most 50', () {
      forAll(combine2(list(boolean(), minLength: 1, maxLength: 130), integer(min: 1, max: 80)), (v) async {
        final (isHeavy, pageSize) = v;
        final fresh = FakeFirebaseFirestore();
        final freshRefs = FirestoreRefs(fresh);
        await fresh.doc('sessions/s').set({'lastSeq': 0});
        final repo = FirestoreEventRepository(freshRefs);
        final metaSeqs = <int>[];
        for (var i = 0; i < isHeavy.length; i++) {
          final seq = i + 1;
          if (isHeavy[i]) {
            await freshRefs.events('s').doc(EventId.heavy(seq, 0)).set(videoEvent(seq, 0, 1, Uint8List(4)));
          } else {
            await freshRefs.events('s').doc(EventId.meta(seq)).set(metaEvent(seq));
            metaSeqs.add(seq);
          }
        }
        final seen = <int>[];
        PageCursor? cursor;
        do {
          final page = await repo.metadataPage('s', after: cursor, limit: pageSize);
          expect(page.items.length, lessThanOrEqualTo(kMaxPageSize));
          expect(page.items.every((e) => !e.isHeavy), isTrue);
          seen.addAll(page.items.map((e) => e.seq));
          cursor = page.next;
        } while (cursor != null);
        expect(seen, metaSeqs);
      });
    });
  });

  group('credits, workspaces, memory, companion, summary', () {
    test('memberships by collection-group query and workspace reads', () async {
      await db.doc('workspaces/p-u1').set({'type': 'personal', 'ownerId': 'u1', 'name': 'Me', 'schemaVersion': 1});
      await db.doc('workspaces/p-u1/members/u1').set({
        'workspaceId': 'p-u1',
        'userId': 'u1',
        'role': 'owner',
        'status': 'active',
      });
      await db.doc('workspaces/p-u2/members/u2').set({
        'workspaceId': 'p-u2',
        'userId': 'u2',
        'role': 'owner',
        'status': 'active',
      });
      final repo = FirestoreWorkspaceRepository(refs);
      expect((await repo.memberships('u1')).single.workspaceId, 'p-u1');
      expect((await repo.workspace('p-u1'))!.type, WorkspaceType.personal);
      expect(await repo.workspace('missing'), isNull);
    });

    test('balance, usage, limits and the ledger page of the member own actions', () async {
      await db.doc('workspaces/w/balance/current').set({
        'availableMicro': 5000000,
        'lastEntryId': 'e',
        'schemaVersion': 1,
      });
      await db.doc('config/credits').set({'maxEntryMicro': 2, 'dailyRequests': 3, 'dailySpendMicro': 4});
      await db.doc('workspaces/w/usage/20000~u').set({
        'uid': 'u',
        'day': 20000,
        'requests': 2,
        'spentMicro': 9,
        'expireAt': Timestamp.fromDate(now),
      });
      for (var i = 0; i < 3; i++) {
        await db.doc('workspaces/w/ledger/r$i:settle').set({
          'type': 'settle',
          'amountMicro': -10,
          'balanceAfterMicro': 100,
          'reason': 'tutor_turn',
          'requestId': 'r$i',
          'actorId': i == 2 ? 'other' : 'u',
          'createdAt': Timestamp.fromDate(now.add(Duration(minutes: i))),
        });
      }
      final repo = FirestoreCreditsRepository(refs);
      expect((await repo.balance('w'))!.availableMicro, 5000000);
      expect((await repo.limits())!.dailyRequests, 3);
      expect((await repo.usage('w', day: 20000, uid: 'u'))!.requests, 2);
      final page = await repo.ledger('w', 'u');
      expect(page.items.map((e) => e.requestId), ['r1', 'r0']);
    });

    test('memory save and clear', () async {
      final repo = FirestoreMemoryRepository(refs);
      await repo.save('u', 'likes diagrams');
      expect((await repo.get('u'))!.text, 'likes diagrams');
      await repo.clear('u');
      expect(await repo.get('u'), isNull);
    });

    test('companion delete writes a tombstone and the index source returns newer results oldest first', () async {
      final repo = FirestoreCompanionRepository(refs, now: () => now);
      final source = FirestoreIndexSourceRepository(refs);
      final a = await repo.save(
        'u',
        const CompanionResult(
          id: '',
          workspaceId: 'w',
          tool: CompanionTool.quiz,
          output: '{}',
          producedBy: ProducedBy.cloud,
        ),
      );
      await db.doc('users/u/companionResults/$a').update({'updatedAt': Timestamp.fromDate(now)});
      final b = await repo.save(
        'u',
        const CompanionResult(
          id: '',
          workspaceId: 'w',
          tool: CompanionTool.summarize,
          output: '{}',
          producedBy: ProducedBy.onDevice,
        ),
      );
      await db.doc('users/u/companionResults/$b').update({
        'updatedAt': Timestamp.fromDate(now.add(const Duration(hours: 1))),
      });

      expect(
        (await source.companionResultsChangedSince('u', now.subtract(const Duration(minutes: 1)))).map((r) => r.id),
        [a, b],
      );
      expect((await source.companionResultsChangedSince('u', now)).map((r) => r.id), [b]);
      expect((await repo.list('u', 'w')).items.map((r) => r.id), [b, a]);

      await repo.delete('u', a);
      final tombstones = (await db.collection('users/u/tombstones').get()).docs;
      expect(tombstones.single.data()['docId'], a);
      expect((tombstones.single.data()['purgeAt'] as Timestamp).toDate().toUtc(), now.add(kTombstoneTtl));
      expect((await db.doc('users/u/companionResults/$a').get()).exists, isFalse);
    });

    test('createOnce returns the existing summary when one was already created', () async {
      final repo = FirestoreSummaryRepository(refs);
      const first = SessionSummary(id: 's1', ownerId: 'u', workspaceId: 'p-u', text: 'first', createdBy: 'u');
      const second = SessionSummary(id: 's1', ownerId: 'u', workspaceId: 'p-u', text: 'second', createdBy: 'teacher');
      expect((await repo.createOnce(first)).text, 'first');
      expect((await repo.createOnce(second)).text, 'first');
      expect((await repo.get('s1'))!.text, 'first');
    });
    test('store creates then replaces the summary and sets hasSummary without moving the session updatedAt', () async {
      final repo = FirestoreSummaryRepository(refs);
      final stamp = Timestamp.fromDate(DateTime.utc(2026, 1, 1));
      await db.doc('sessions/s2').set({'ownerId': 'u', 'hasSummary': false, 'updatedAt': stamp});
      const first = SessionSummary(id: 's2', ownerId: 'u', workspaceId: 'p-u', text: 'first', sourceSeq: 4, createdBy: 'u');
      await repo.store(first, replace: false);
      expect((await repo.get('s2'))!.text, 'first');
      expect((await repo.get('s2'))!.sourceSeq, 4);
      expect((await db.doc('sessions/s2').get()).data()!['hasSummary'], isTrue);
      expect((await db.doc('sessions/s2').get()).data()!['updatedAt'], stamp);
      const second = SessionSummary(
        id: 's2',
        ownerId: 'u',
        workspaceId: 'p-u',
        text: 'second',
        highlights: ['h'],
        sourceSeq: 9,
        createdBy: 'ignored',
      );
      await repo.store(second, replace: true);
      final after = (await repo.get('s2'))!;
      expect(after.text, 'second');
      expect(after.highlights, ['h']);
      expect(after.sourceSeq, 9);
      expect(after.createdBy, 'u');
      expect((await db.doc('sessions/s2').get()).data()!['updatedAt'], stamp);
    });
  });
}
