import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/document_size.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';

/// Builds a typed collection reference. The document id is added to the map as `id`, models that need it read it,
/// and `toFirestore` checks the size limits in debug builds. This is the only place that knows how Firestore maps
/// to models.
CollectionReference<T> typedCollection<T>(
  CollectionReference<Map<String, dynamic>> raw, {
  required T Function(Map<String, Object?> json) fromJson,
  required Map<String, Object?> Function(T value) toJson,
}) => raw.withConverter<T>(
  fromFirestore: (snapshot, _) => fromJson({...?snapshot.data(), 'id': snapshot.id}),
  toFirestore: (value, _) => assertWithinDocumentLimits(toJson(value)),
);

/// Like [typedCollection] for documents that carry a `schemaVersion`: a version above [kSupportedSchemaVersion]
/// decodes to [Forward] and cannot be written back.
CollectionReference<Versioned<T>> versionedCollection<T>(
  CollectionReference<Map<String, dynamic>> raw, {
  required T Function(Map<String, Object?> json) fromJson,
  required Map<String, Object?> Function(T value) toJson,
}) => raw.withConverter<Versioned<T>>(
  fromFirestore: (snapshot, _) => Versioned.decode<T>({...?snapshot.data(), 'id': snapshot.id}, fromJson),
  toFirestore: (value, _) => switch (value) {
    Current<T>(:final value) => assertWithinDocumentLimits(toJson(value)),
    Forward<T>() => throw StateError('A document written by a newer app version is read-only'),
  },
);

/// Typed references to every collection of Release 1.
class FirestoreRefs {
  final FirebaseFirestore db;
  const FirestoreRefs(this.db);

  CollectionReference<Versioned<UserProfile>> get users => versionedCollection<UserProfile>(
    db.collection('users'),
    fromJson: UserProfile.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<ConsentRecord> consents(String uid) => typedCollection<ConsentRecord>(
    db.collection('users/$uid/consents'),
    fromJson: ConsentRecord.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<StudentMemory> memory(String uid) => typedCollection<StudentMemory>(
    db.collection('users/$uid/memory'),
    fromJson: StudentMemory.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<CompanionResult> companionResults(String uid) => typedCollection<CompanionResult>(
    db.collection('users/$uid/companionResults'),
    fromJson: CompanionResult.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<Tombstone> tombstones(String uid) => typedCollection<Tombstone>(
    db.collection('users/$uid/tombstones'),
    fromJson: Tombstone.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<Workspace> get workspaces =>
      typedCollection<Workspace>(db.collection('workspaces'), fromJson: Workspace.fromJson, toJson: (v) => v.toJson());

  CollectionReference<Membership> members(String workspaceId) => typedCollection<Membership>(
    db.collection('workspaces/$workspaceId/members'),
    fromJson: Membership.fromJson,
    toJson: (v) => v.toJson(),
  );

  /// All Memberships of all Workspaces (collection group); query it by `userId`.
  Query<Membership> get membersGroup => db
      .collectionGroup('members')
      .withConverter<Membership>(
        fromFirestore: (snapshot, _) => Membership.fromJson({...?snapshot.data(), 'id': snapshot.id}),
        toFirestore: (value, _) => value.toJson(),
      );

  CollectionReference<Balance> balance(String workspaceId) => typedCollection<Balance>(
    db.collection('workspaces/$workspaceId/balance'),
    fromJson: Balance.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<LedgerEntry> ledger(String workspaceId) => typedCollection<LedgerEntry>(
    db.collection('workspaces/$workspaceId/ledger'),
    fromJson: LedgerEntry.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<DailyUsage> usage(String workspaceId) => typedCollection<DailyUsage>(
    db.collection('workspaces/$workspaceId/usage'),
    fromJson: DailyUsage.fromJson,
    toJson: (v) => v.toJson(),
  );

  DocumentReference<LimitsDocument> get limits => typedCollection<LimitsDocument>(
    db.collection('config'),
    fromJson: LimitsDocument.fromJson,
    toJson: (v) => v.toJson(),
  ).doc('credits');

  CollectionReference<CreditRequest> get creditRequests => typedCollection<CreditRequest>(
    db.collection('creditRequests'),
    fromJson: CreditRequest.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<Versioned<TutorSession>> get sessions => versionedCollection<TutorSession>(
    db.collection('sessions'),
    fromJson: TutorSession.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<SessionEvent> events(String sessionId) => typedCollection<SessionEvent>(
    db.collection('sessions/$sessionId/events'),
    fromJson: SessionEvent.fromJson,
    toJson: (v) => v.toJson(),
  );

  CollectionReference<SessionSummary> get summaries => typedCollection<SessionSummary>(
    db.collection('sessionSummaries'),
    fromJson: SessionSummary.fromJson,
    toJson: (v) => v.toJson(),
  );
}
