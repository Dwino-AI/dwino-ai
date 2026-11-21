import 'dart:typed_data';

import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/firestore_account_deletion.dart';
import 'package:dwino_ai/core/services/firestore_data_export.dart';
import 'package:dwino_ai/core/services/firestore_provider.dart';
import 'package:dwino_ai/core/services/share_plus_archive_sharer.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/services/account_data_services.g.dart';

/// Where a deletion run is, for the progress screen.
enum DeletionPhase { marking, sessions, content, workspace, profile, authUser, done }

class DeletionProgress {
  final DeletionPhase phase;

  /// Documents deleted so far (numbers only, never names).
  final int deleted;
  const DeletionProgress(this.phase, this.deleted);
}

/// Resumable account deletion (Requirement 6). Implemented by task 10.4.
abstract interface class AccountDeletionService {
  /// Sets the marker if needed, deletes the user's documents in batches, then the Auth user last. Safe to run
  /// again after any failure. Returns when the account is gone.
  Stream<DeletionProgress> run({required String uid});

  /// Whether the marker is set, so a previous run has to finish.
  Future<bool> isPending(String uid);
}

/// A finished export, ready to share or download.
class ExportArchive {
  final String fileName;
  final Uint8List bytes;
  const ExportArchive({required this.fileName, required this.bytes});
}

/// On-device builder of the data export (Requirement 5.8). Implemented by task 10.4.
abstract interface class DataExportService {
  Future<ExportArchive> build({
    required String uid,
    required bool includeRecordings,
    void Function(int documents)? onProgress,
  });
}

/// Offers an archive through the platform share sheet or a browser download. Implemented by task 10.4.
abstract interface class ArchiveSharer {
  Future<void> share(ExportArchive archive);
}

@Riverpod(keepAlive: true)
AccountDeletionService accountDeletionService(Ref ref) => FirestoreAccountDeletionService(
  db: ref.watch(firestoreProvider),
  profiles: ref.watch(profileRepositoryProvider),
  sessions: ref.watch(sessionRepositoryProvider),
  // A user that is already gone (a repeated run) needs nothing.
  deleteAuthUser: () async => FirebaseAuth.instance.currentUser?.delete(),
);

@Riverpod(keepAlive: true)
DataExportService dataExportService(Ref ref) =>
    FirestoreDataExportService(db: ref.watch(firestoreProvider), events: ref.watch(eventRepositoryProvider));

@Riverpod(keepAlive: true)
ArchiveSharer archiveSharer(Ref ref) => const SharePlusArchiveSharer();
