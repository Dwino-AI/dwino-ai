import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_index_source_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_sync_status_repository.dart';
import 'package:dwino_ai/core/data/repositories/sync_status_repository.dart';
import 'package:dwino_ai/core/data/repositories/index_source_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_content_repositories.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_session_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_workspace_repository.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/core/data/repositories/summary_repository.dart';
import 'package:dwino_ai/core/data/repositories/workspace_repository.dart';
import 'package:dwino_ai/core/services/firestore_provider.dart';
import 'package:dwino_ai/core/services/server_clock_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/data/repositories/repository_providers.g.dart';

// Feature code obtains repositories only through these providers, so tests replace any of them with a fake.

@Riverpod(keepAlive: true)
FirestoreRefs firestoreRefs(Ref ref) => FirestoreRefs(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
ProfileRepository profileRepository(Ref ref) => FirestoreProfileRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
WorkspaceRepository workspaceRepository(Ref ref) => FirestoreWorkspaceRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
CreditsRepository creditsRepository(Ref ref) => FirestoreCreditsRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
CreditRequestRepository creditRequestRepository(Ref ref) =>
    FirestoreCreditRequestRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
SessionRepository sessionRepository(Ref ref) =>
    FirestoreSessionRepository(ref.watch(firestoreRefsProvider), ref.watch(serverClockProvider));

@Riverpod(keepAlive: true)
EventRepository eventRepository(Ref ref) => FirestoreEventRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
MemoryRepository memoryRepository(Ref ref) => FirestoreMemoryRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
CompanionRepository companionRepository(Ref ref) => FirestoreCompanionRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
SummaryRepository summaryRepository(Ref ref) => FirestoreSummaryRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
IndexSourceRepository indexSourceRepository(Ref ref) =>
    FirestoreIndexSourceRepository(ref.watch(firestoreRefsProvider));

@Riverpod(keepAlive: true)
SyncStatusRepository syncStatusRepository(Ref ref) =>
    FirestoreSyncStatusRepository(ref.watch(firestoreRefsProvider));
