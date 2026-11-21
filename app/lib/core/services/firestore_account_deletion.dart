// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;

/// Resumable, idempotent account deletion (Requirement 6, Property 45).
///
/// 1. Sets `deletionPending` (irreversible under the rules). From then the rules refuse AI debits and a second
///    Personal_Workspace, and every device that sees the marker resumes this deletion before any other screen.
/// 2. Deletes in batches of [batchSize]: sessions with their events, summaries, memory, companion results,
///    consents, tombstones, the Personal_Workspace subtree and the credit request, then the User_Profile. The rules
///    allow these deletes only while the marker is set, and the profile goes last among the documents because the
///    rules read it.
/// 3. Deletes the Auth user, after recent re-authentication. A `requires-recent-login` error is not retried: it
///    reaches the screen, which asks the user to sign in again and runs this again.
///
/// Every step lists what is left before it deletes, so running it again after any failure finishes the work and
/// never fails on a document that is already gone. A step is retried [maxRetries] times with backoff; after that
/// the error reaches the caller and the marker stays, so the next start continues. (The only gap is a crash
/// between the profile delete and the Auth delete: the Auth user then looks like a new sign-up and can delete
/// itself from the settings again.)
class FirestoreAccountDeletionService implements AccountDeletionService {
  final FirebaseFirestore _db;
  final ProfileRepository _profiles;
  final SessionRepository _sessions;
  final Future<void> Function() _deleteAuthUser;
  final int batchSize;
  final int maxRetries;
  final Backoff _backoff;
  final Future<void> Function(Duration) _sleep;
  final Random _random = Random();

  FirestoreAccountDeletionService({
    required FirebaseFirestore db,
    required ProfileRepository profiles,
    required SessionRepository sessions,
    required Future<void> Function() deleteAuthUser,
    this.batchSize = 400,
    this.maxRetries = 3,
    Backoff backoff = const Backoff(base: Duration(seconds: 1), cap: Duration(seconds: 15), maxAttempts: 1 << 30),
    Future<void> Function(Duration)? sleep,
  }) : _db = db,
       _profiles = profiles,
       _sessions = sessions,
       _deleteAuthUser = deleteAuthUser,
       _backoff = backoff,
       _sleep = sleep ?? Future<void>.delayed;

  static const _server = GetOptions(source: Source.server);

  @override
  Future<bool> isPending(String uid) async {
    final profile = await _profiles.get(uid, fromServer: true);
    return profile?.valueOrNull?.deletionPending == true;
  }

  @override
  Stream<DeletionProgress> run({required String uid}) async* {
    var deleted = 0;
    void count(int n) => deleted += n;
    final wid = Workspace.personalId(uid);
    // The profile is deleted last, so a missing profile means the workspace documents are gone too, and the rules
    // (which read the profile) would refuse a delete of them.
    var profileExists = true;
    final steps = <(DeletionPhase, Future<void> Function())>[
      (
        DeletionPhase.marking,
        () async {
          // Raw read: a profile written by a newer app version is still marked, and one that is already gone is not.
          final profile = await _db.doc('users/$uid').get(_server);
          profileExists = profile.exists;
          if (profile.exists && profile.data()?['deletionPending'] != true) await _profiles.markDeletionPending(uid);
        },
      ),
      (
        DeletionPhase.sessions,
        () async {
          await _deleteSessions(uid, count);
          await _deleteSummaries(uid, count);
        },
      ),
      (
        DeletionPhase.content,
        () async {
          for (final name in ['memory', 'companionResults', 'tombstones', 'consents']) {
            count(await _deleteCollection('users/$uid/$name'));
          }
        },
      ),
      (
        DeletionPhase.workspace,
        () async {
          if (!profileExists) return;
          // The rules let the owner list these collections only while the workspace document exists. A run that was
          // interrupted after the workspace document was deleted finds them refused; they were emptied before.
          for (final name in ['ledger', 'usage', 'balance']) {
            try {
              count(await _deleteCollection('workspaces/$wid/$name'));
            } on FirebaseException catch (e) {
              if (name != 'ledger' || e.code != 'permission-denied') rethrow;
              break;
            }
          }
          await _deleteIfExists('creditRequests/$wid');
          await _db.doc('workspaces/$wid/members/$uid').delete();
          await _db.doc('workspaces/$wid').delete();
        },
      ),
      (DeletionPhase.profile, () => profileExists ? _deleteIfExists('users/$uid') : Future<void>.value()),
    ];
    try {
      for (final (phase, body) in steps) {
        yield DeletionProgress(phase, deleted);
        await _retry(body);
      }
      yield DeletionProgress(DeletionPhase.authUser, deleted);
      await _deleteAuthUser(); // Not retried here; see the class comment.
      yield DeletionProgress(DeletionPhase.done, deleted);
    } catch (error, stack) {
      AppLog.error(LogCode.accountDeletionFailed, error: error, stackTrace: stack, fields: {'deleted': deleted});
      rethrow;
    }
  }

  /// Runs [action], retrying a failure up to [maxRetries] times with exponential backoff and jitter. An error that
  /// needs the user (a recent sign-in) is never retried.
  Future<void> _retry(Future<void> Function() action) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await action();
      } catch (error) {
        if (error is FirebaseAuthException && error.code == 'requires-recent-login') rethrow;
        if (attempt >= maxRetries) rethrow;
        await _sleep(_backoff.delay(attempt, _random));
      }
    }
  }

  /// Deletes the document at [path] when it exists. The rules for the credit request and the profile read the
  /// stored document, so deleting one that is already gone would be refused.
  Future<void> _deleteIfExists(String path) async {
    final doc = await _db.doc(path).get(_server);
    if (doc.exists) await doc.reference.delete();
  }

  /// Deletes every document of the collection at [path] in batches. Lists from the server so the local cache
  /// cannot hide documents. Returns how many it deleted.
  Future<int> _deleteCollection(String path) async {
    var total = 0;
    while (true) {
      final snapshot = await _db.collection(path).limit(batchSize).get(_server);
      if (snapshot.docs.isEmpty) return total;
      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      total += snapshot.docs.length;
    }
  }

  Future<void> _deleteSessions(String uid, void Function(int) count) async {
    while (true) {
      final snapshot = await _db
          .collection('sessions')
          .where('ownerId', isEqualTo: uid)
          .orderBy('updatedAt')
          .limit(25)
          .get(_server);
      if (snapshot.docs.isEmpty) return;
      for (final doc in snapshot.docs) {
        // Deletes the events in batches of 400, then the session (the lease is not needed).
        await _sessions.delete(doc.id, onProgress: (n) => count(n));
        // The summary has the id of its session; this also removes one that has no `updatedAt` to query by.
        await _deleteIfExists('sessionSummaries/${doc.id}');
        count(1);
      }
    }
  }

  Future<void> _deleteSummaries(String uid, void Function(int) count) async {
    while (true) {
      final snapshot = await _db
          .collection('sessionSummaries')
          .where('ownerId', isEqualTo: uid)
          .orderBy('updatedAt')
          .limit(batchSize)
          .get(_server);
      if (snapshot.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      count(snapshot.docs.length);
    }
  }
}
