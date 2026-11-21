import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/services/firestore_account_deletion.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// Fails its first [failures] deletions, to interrupt a run in the middle of the session step.
class _FlakySessions extends FirestoreSessionRepository {
  int failures;
  _FlakySessions(super.refs, super.clock, this.failures);
  @override
  Future<void> delete(String sessionId, {void Function(int deletedEvents)? onProgress}) async {
    if (failures > 0) {
      failures--;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    return super.delete(sessionId, onProgress: onProgress);
  }
}

class _Shape {
  final int sessions, events, summaries, results, ledger;
  final bool hasRequest, hasMemory, hasProfile, marked;
  const _Shape(
    this.sessions,
    this.events,
    this.summaries,
    this.results,
    this.ledger,
    this.hasRequest,
    this.hasMemory,
    this.hasProfile,
    this.marked,
  );
}

Future<void> _seed(FakeFirebaseFirestore db, String uid, _Shape s) async {
  final wid = 'p-$uid';
  if (s.hasProfile) {
    await db.doc('users/$uid').set({
      'uid': uid,
      'displayName': 'A',
      'onboardingComplete': true,
      if (s.marked) 'deletionPending': true,
    });
  }
  await db.doc('users/$uid/consents/c1').set({'type': 'terms'});
  await db.doc('users/$uid/tombstones/t1').set({'docId': 'x'});
  if (s.hasMemory) await db.doc('users/$uid/memory/current').set({'text': 't'});
  for (var i = 0; i < s.results; i++) {
    await db.doc('users/$uid/companionResults/r$i').set({'workspaceId': wid});
  }
  // The rules create the workspace only for a user with a profile, so a user without one has none.
  if (s.hasProfile) {
    await db.doc('workspaces/$wid').set({'ownerId': uid});
    await db.doc('workspaces/$wid/members/$uid').set({'userId': uid});
    await db.doc('workspaces/$wid/balance/current').set({'availableMicro': 1});
    await db.doc('workspaces/$wid/usage/1~$uid').set({'uid': uid});
    for (var i = 0; i < s.ledger; i++) {
      await db.doc('workspaces/$wid/ledger/e$i:settle').set({'amountMicro': -1});
    }
    if (s.hasRequest) await db.doc('creditRequests/$wid').set({'requesterId': uid});
  }
  for (var i = 0; i < s.sessions; i++) {
    await db.doc('sessions/$uid-s$i').set({
      'ownerId': uid,
      'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000 + i),
    });
    for (var e = 1; e <= s.events; e++) {
      await db.doc('sessions/$uid-s$i/events/${e.toString().padLeft(10, '0')}').set({'heavy': false, 'seq': e});
    }
  }
  for (var i = 0; i < s.summaries; i++) {
    await db.doc('sessionSummaries/$uid-s$i').set({
      'ownerId': uid,
      'updatedAt': Timestamp.fromMillisecondsSinceEpoch(5),
    });
  }
}

/// Every document that belongs to [uid], by path.
Future<Set<String>> _owned(FakeFirebaseFirestore db, String uid) async {
  final wid = 'p-$uid';
  final out = <String>{};
  for (final path in [
    'users/$uid/consents',
    'users/$uid/tombstones',
    'users/$uid/memory',
    'users/$uid/companionResults',
    'workspaces/$wid/members',
    'workspaces/$wid/balance',
    'workspaces/$wid/usage',
    'workspaces/$wid/ledger',
  ]) {
    out.addAll((await db.collection(path).get()).docs.map((d) => d.reference.path));
  }
  for (final path in ['users/$uid', 'workspaces/$wid', 'creditRequests/$wid']) {
    if ((await db.doc(path).get()).exists) out.add(path);
  }
  for (final c in ['sessions', 'sessionSummaries']) {
    for (final d in (await db.collection(c).where('ownerId', isEqualTo: uid).get()).docs) {
      out.add(d.reference.path);
      out.addAll((await d.reference.collection('events').get()).docs.map((e) => e.reference.path));
    }
  }
  return out;
}

void main() {
  // Feature: dwino-ai-platform, Property 45: Account deletion completeness
  property('Feature: dwino-ai-platform, Property 45: Account deletion completeness', () {
    final shape = combine4(
      combine4(integer(min: 0, max: 4), integer(min: 0, max: 5), integer(min: 0, max: 3), integer(min: 0, max: 5)),
      combine4(integer(min: 0, max: 6), boolean(), boolean(), boolean()),
      boolean(),
      combine3(integer(min: 0, max: 6), integer(min: 1, max: 3), integer(min: 1, max: 5)),
    );
    forAll(shape, (v) async {
      final (
        (sessions, events, summaries, results),
        (ledger, hasRequest, hasMemory, hasProfile),
        marked,
        (failures, batch, extraRuns),
      ) = v;
      final db = FakeFirebaseFirestore();
      final refs = FirestoreRefs(db);
      await _seed(
        db,
        'u1',
        _Shape(sessions, events, summaries, results, ledger, hasRequest, hasMemory, hasProfile, marked && hasProfile),
      );
      await _seed(db, 'u2', const _Shape(2, 2, 1, 1, 2, true, true, true, false));
      final other = await _owned(db, 'u2');
      var authDeletes = 0;
      var leftAtAuthDelete = -1;
      final service = FirestoreAccountDeletionService(
        db: db,
        profiles: FirestoreProfileRepository(refs),
        sessions: _FlakySessions(refs, ServerClock(), failures),
        deleteAuthUser: () async {
          authDeletes++;
          leftAtAuthDelete = (await _owned(db, 'u1')).length;
        },
        batchSize: batch,
        maxRetries: 1, // few retries, so an interruption reaches the caller and the app has to restart the run
        sleep: (_) async {},
      );
      // The app restarts the deletion at every start until it completes.
      var completed = false;
      for (var run = 0; run < failures + extraRuns + 2 && !completed; run++) {
        try {
          await service.run(uid: 'u1').drain<void>();
          completed = true;
        } on FirebaseException {
          // interrupted; the marker stays and the next start continues
        }
      }
      expect(completed, isTrue);
      expect(await _owned(db, 'u1'), isEmpty, reason: 'no document owned by the user is left');
      expect(await _owned(db, 'u2'), other, reason: 'another user is untouched');
      expect(authDeletes, 1, reason: 'the Auth user is deleted once, by the run that completed');
      expect(leftAtAuthDelete, 0, reason: 'and only after every document is gone');
      // Running again after completion is a no-op that still succeeds.
      await service.run(uid: 'u1').drain<void>();
      expect(await _owned(db, 'u1'), isEmpty);
    });
  });
}
