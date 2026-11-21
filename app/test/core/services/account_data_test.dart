import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/services/export_json.dart';
import 'package:dwino_ai/core/services/firestore_account_deletion.dart';
import 'package:dwino_ai/core/services/firestore_data_export.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';

Future<void> seedUser(FakeFirebaseFirestore db, String uid, {int sessions = 2}) async {
  await db.doc('users/$uid').set({'uid': uid, 'displayName': 'Ada', 'onboardingComplete': true});
  await db.doc('users/$uid/consents/c1').set({'type': 'terms', 'version': '1'});
  await db.doc('users/$uid/memory/current').set({'text': 'likes fractions'});
  await db.doc('users/$uid/companionResults/r1').set({'workspaceId': 'p-$uid', 'output': 'x'});
  await db.doc('users/$uid/tombstones/t1').set({'collection': 'x', 'docId': 'y'});
  await db.doc('workspaces/p-$uid').set({'ownerId': uid, 'type': 'personal'});
  await db.doc('workspaces/p-$uid/members/$uid').set({'userId': uid, 'role': 'owner'});
  await db.doc('workspaces/p-$uid/balance/current').set({'availableMicro': 5});
  for (var i = 0; i < 3; i++) {
    await db.doc('workspaces/p-$uid/ledger/e$i:settle').set({'amountMicro': -1});
  }
  await db.doc('workspaces/p-$uid/usage/1~$uid').set({'uid': uid});
  await db.doc('creditRequests/p-$uid').set({'requesterId': uid});
  for (var s = 0; s < sessions; s++) {
    await db.doc('sessions/$uid-s$s').set({
      'ownerId': uid,
      'workspaceId': 'p-$uid',
      'title': 'T$s',
      'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000 + s),
    });
    for (var e = 1; e <= 3; e++) {
      await db.doc('sessions/$uid-s$s/events/${e.toString().padLeft(10, '0')}').set({
        'heavy': false,
        'seq': e,
        'kind': 'speech',
      });
    }
    await db.doc('sessionSummaries/$uid-s$s').set({
      'ownerId': uid,
      'text': 'sum',
      'updatedAt': Timestamp.fromMillisecondsSinceEpoch(5),
    });
  }
}

Future<int> countDocs(FakeFirebaseFirestore db, String uid) async {
  var n = 0;
  for (final path in [
    'users',
    'users/$uid/consents',
    'users/$uid/memory',
    'users/$uid/companionResults',
    'users/$uid/tombstones',
    'workspaces',
    'workspaces/p-$uid/members',
    'workspaces/p-$uid/balance',
    'workspaces/p-$uid/ledger',
    'workspaces/p-$uid/usage',
    'creditRequests',
    'sessions',
    'sessionSummaries',
  ]) {
    n += (await db.collection(path).get()).docs.length;
  }
  return n;
}

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRefs refs;
  late List<String> log;

  FirestoreAccountDeletionService service({Future<void> Function()? deleteAuth, int batch = 2}) =>
      FirestoreAccountDeletionService(
        db: db,
        profiles: FirestoreProfileRepository(refs),
        sessions: FirestoreSessionRepository(refs, ServerClock()),
        deleteAuthUser: deleteAuth ?? () async => log.add('auth'),
        batchSize: batch,
        sleep: (_) async {},
      );

  Future<int> onlyU2() async {
    final other = FakeFirebaseFirestore();
    await seedUser(other, 'u2');
    return countDocs(other, 'u1');
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    refs = FirestoreRefs(db);
    log = [];
    await seedUser(db, 'u1');
    await seedUser(db, 'u2'); // another user's documents are never touched
  });

  group('deletion', () {
    test('removes every document of the user, sets the marker first and deletes the Auth user last', () async {
      final phases = <DeletionPhase>[];
      await service().run(uid: 'u1').forEach((p) => phases.add(p.phase));
      expect(phases.first, DeletionPhase.marking);
      expect(phases.last, DeletionPhase.done);
      expect(phases.indexOf(DeletionPhase.authUser), phases.length - 2);
      expect(await countDocs(db, 'u1'), await onlyU2());
      expect((await db.doc('users/u1').get()).exists, isFalse);
      expect((await db.collection('sessions').where('ownerId', isEqualTo: 'u1').get()).docs, isEmpty);
      expect((await db.collection('sessions/u1-s0/events').get()).docs, isEmpty);
      expect((await db.doc('users/u2').get()).exists, isTrue);
      expect(log.last, 'auth');
    });
    test('sets deletionPending before deleting anything', () async {
      final stream = StreamIterator(service().run(uid: 'u1'));
      await stream.moveNext(); // marking
      await stream.moveNext(); // the marker step finished
      expect((await db.doc('users/u1').get()).data()?['deletionPending'], isTrue);
    });
    test('resumes after a failure and leaves nothing behind, and a second run is a no-op', () async {
      var failures = 0;
      final flaky = service(
        batch: 1,
        deleteAuth: () async {
          if (failures++ < 1) throw FirebaseAuthException(code: 'requires-recent-login');
          log.add('auth');
        },
      );
      await expectLater(flaky.run(uid: 'u1').drain<void>(), throwsA(isA<FirebaseAuthException>()));
      expect(log, isEmpty); // not deleted yet, and the screen asks for a recent sign-in
      await flaky.run(uid: 'u1').drain<void>();
      await flaky.run(uid: 'u1').drain<void>();
      expect(log, ['auth', 'auth']);
      expect(await countDocs(db, 'u1'), await onlyU2());
    });
    test('does not retry a step that needs the user', () async {
      var calls = 0;
      final s = service(
        deleteAuth: () async {
          calls++;
          throw FirebaseAuthException(code: 'requires-recent-login');
        },
      );
      await expectLater(s.run(uid: 'u1').drain<void>(), throwsA(isA<FirebaseAuthException>()));
      expect(calls, 1);
    });
    test('a user without a profile still gets the rest deleted', () async {
      await db.doc('users/u1').delete();
      await service().run(uid: 'u1').drain<void>();
      expect((await db.collection('sessions').where('ownerId', isEqualTo: 'u1').get()).docs, isEmpty);
    });
  });

  group('export', () {
    FirestoreDataExportService exporter() => FirestoreDataExportService(
      db: db,
      events: FirestoreEventRepository(refs),
      now: () => DateTime.utc(2026, 5, 4),
      pageSize: 2,
    );
    Map<String, ArchiveFile> files(ExportArchive a) => {
      for (final f in ZipDecoder().decodeBytes(a.bytes).files) f.name: f,
    };
    Object? json(ArchiveFile f) => jsonDecode(utf8.decode(f.content as List<int>));

    test('contains the user documents as JSON and nothing of other users', () async {
      final archive = await exporter().build(uid: 'u1', includeRecordings: false);
      expect(archive.fileName, 'dwino-ai-export-2026-05-04.zip');
      final f = files(archive);
      expect(
        f.keys,
        containsAll([
          'profile.json',
          'consents.json',
          'memory.json',
          'companion_results.json',
          'ledger.json',
          'session_summaries.json',
          'sessions.json',
          'sessions/u1-s0/events.json',
          'sessions/u1-s1/events.json',
        ]),
      );
      expect((json(f['profile.json']!) as Map)['displayName'], 'Ada');
      expect((json(f['ledger.json']!) as List), hasLength(3));
      expect((json(f['sessions.json']!) as List).map((s) => (s as Map)['ownerId']), everyElement('u1'));
      expect((json(f['sessions/u1-s0/events.json']!) as List), hasLength(3)); // paged across 2 pages
      expect(archive.bytes, isNot(contains(utf8.encode('u2')))); // compressed, so only a sanity check on structure
    });
    test('adds recordings only when asked', () async {
      await refs
          .events('u1-s0')
          .doc(EventId.heavy(1, 0))
          .set(
            SessionEvent(
              id: EventId.heavy(1, 0),
              ownerId: 'u1',
              deviceId: 'd',
              seq: 1,
              t: 1,
              payload: EventPayload.turnVideo(part: 0, parts: 1, video: Uint8List.fromList([1, 2, 3])),
            ),
          );
      expect(
        files(await exporter().build(uid: 'u1', includeRecordings: false)).keys
            .where((k) => k.startsWith('recordings/')),
        isEmpty,
      );
      final withVideo = files(await exporter().build(uid: 'u1', includeRecordings: true));
      expect(withVideo['recordings/u1-s0/1.video']?.content, [1, 2, 3]);
    });
  });

  test('export values become plain JSON', () {
    final value = exportValue({
      't': Timestamp.fromDate(DateTime.utc(2026)),
      'b': Blob(Uint8List.fromList([1, 2])),
      'l': [1, 'a'],
      'n': null,
    });
    expect(value, {
      't': '2026-01-01T00:00:00.000Z',
      'b': 'AQI=',
      'l': [1, 'a'],
      'n': null,
    });
    expect(() => jsonEncode(value), returnsNormally);
  });
}
