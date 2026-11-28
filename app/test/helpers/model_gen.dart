import 'dart:math';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';

/// Deterministic random model values from a seed. Properties draw the seed from kiri_check, so a failing case is
/// reproducible from its seed.
class ModelGen {
  final Random r;
  ModelGen(int seed) : r = Random(seed);

  bool get boolean => r.nextBool();
  int nonNegative([int max = 1000000]) => r.nextInt(max);

  /// Up to about 10^12, beyond 32 bits like real micro-credit balances.
  int get big => r.nextInt(1 << 30) * 1000 + r.nextInt(1000);
  T pick<T>(List<T> values) => values[r.nextInt(values.length)];
  T? maybe<T>(T Function() make) => r.nextBool() ? make() : null;

  String get str {
    const alphabet = 'abcXYZ 019-_.é☃{}"\'\\';
    final runes = alphabet.runes.toList();
    return String.fromCharCodes([for (var i = 0; i < r.nextInt(24); i++) runes[r.nextInt(runes.length)]]);
  }

  String get id => 'id${r.nextInt(1 << 30)}';

  /// UTC time with microsecond precision, the precision a Firestore Timestamp keeps.
  DateTime get time =>
      DateTime.fromMicrosecondsSinceEpoch(r.nextInt(1 << 31) * 1000000 + r.nextInt(1000000), isUtc: true);

  Uint8List get blob => Uint8List.fromList([for (var i = 0; i < r.nextInt(64); i++) r.nextInt(256)]);

  Map<String, String> get stringMap => {for (var i = 0; i < r.nextInt(4); i++) 'k$i': str};

  Map<String, Object?> get jsonMap => {
    'a': nonNegative(),
    'b': str,
    'c': [nonNegative(), str],
    'd': {'e': boolean},
  };

  UserProfile userProfile() => UserProfile(
    uid: id,
    displayName: str,
    avatar: maybe(() => blob),
    birthYear: maybe(() => 1990 + r.nextInt(30)),
    locale: maybe(() => pick(['en', 'fr'])),
    inferencePreference: pick([InferencePreference.cloudOnly, InferencePreference.onDeviceWithCloudFallback]),
    onboardingComplete: boolean,
    lastActiveWorkspaceId: maybe(() => id),
    deletionPending: maybe(() => true),
    schemaVersion: 1,
    createdAt: time,
    updatedAt: time,
  );

  ConsentRecord consentRecord() => ConsentRecord(
    id: id,
    type: pick([
      ConsentType.terms,
      ConsentType.privacy,
      ConsentType.parental,
      ConsentType.analytics,
      ConsentType.crashReports,
    ]),
    version: str,
    grantedBy: pick([GrantedBy.self, GrantedBy.parent]),
    grantedAt: time,
    withdrawnAt: maybe(() => time),
    guardianName: maybe(() => str),
    guardianEmail: maybe(() => str),
  );

  StudentMemory studentMemory() => StudentMemory(text: str, updatedAt: time);

  Tombstone tombstone() => Tombstone(id: id, collection: str, docId: id, updatedAt: time, purgeAt: time);

  Workspace workspace() => Workspace(
    id: id,
    type: pick([WorkspaceType.personal, WorkspaceType.teacher]),
    ownerId: id,
    name: str,
    status: pick([WorkspaceStatus.active, WorkspaceStatus.suspended, WorkspaceStatus.deleting]),
    shardCount: 1 + r.nextInt(8),
    createdAt: time,
    updatedAt: time,
  );

  Membership membership() => Membership(
    id: id,
    workspaceId: id,
    userId: id,
    role: pick([MembershipRole.owner, MembershipRole.student]),
    status: pick([MembershipStatus.active, MembershipStatus.removed]),
    joinedAt: time,
  );

  Balance balance() => Balance(availableMicro: big, lastEntryId: id, updatedAt: time);

  LimitsDocument limitsDocument() =>
      LimitsDocument(maxEntryMicro: big, dailyRequests: nonNegative(10000), dailySpendMicro: big);

  LedgerEntry ledgerEntry() => LedgerEntry(
    id: id,
    type: pick(LedgerEntryType.values.where((t) => t != LedgerEntryType.unknown).toList()),
    amountMicro: r.nextInt(1 << 30) - (1 << 29),
    balanceAfterMicro: big,
    reason: pick(LedgerReason.values.where((t) => t != LedgerReason.unknown).toList()),
    requestId: id,
    actorId: id,
    modelId: maybe(() => str),
    priceVersion: maybe(() => str),
    usage: maybe(() => {'textIn': nonNegative(), 'videoIn': nonNegative()}),
    sessionId: maybe(() => id),
    relatedEntryId: maybe(() => id),
    shortfallMicro: maybe(() => nonNegative()),
    createdAt: time,
  );

  DailyUsage dailyUsage() => DailyUsage(
    id: id,
    uid: id,
    day: nonNegative(30000),
    requests: nonNegative(500),
    spentMicro: nonNegative(1 << 30),
    expireAt: time,
  );

  Lease lease() => Lease(deviceId: id, expiresAt: time);

  TutorSession tutorSession() => TutorSession(
    id: id,
    workspaceId: id,
    ownerId: id,
    assignmentId: maybe(() => id),
    title: str,
    observation: str,
    models: stringMap,
    fallbacks: stringMap,
    configVersion: str,
    lastSeq: nonNegative(),
    checkpointSeq: nonNegative(),
    lease: maybe(lease),
    hasSummary: boolean,
    thumbnail: maybe(() => blob),
    createdAt: time,
    updatedAt: time,
  );

  CompanionResult companionResult() => CompanionResult(
    id: id,
    workspaceId: id,
    tool: pick([CompanionTool.summarize, CompanionTool.translate, CompanionTool.quiz, CompanionTool.game]),
    input: str,
    output: str,
    producedBy: pick([ProducedBy.onDevice, ProducedBy.cloud]),
    modelId: maybe(() => str),
    score: maybe(() => nonNegative(100)),
    createdAt: time,
    updatedAt: time,
  );

  SessionSummary sessionSummary() => SessionSummary(
    id: id,
    ownerId: id,
    workspaceId: id,
    text: str,
    highlights: [for (var i = 0; i < r.nextInt(4); i++) str],
    sourceSeq: maybe(() => nonNegative(1000)),
    createdBy: id,
    createdAt: time,
    updatedAt: time,
  );

  EventPayload payload([int? kind]) {
    switch (kind ?? r.nextInt(8)) {
      case 0:
        return EventPayload.studentTurn(
          durationMs: nonNegative(45000),
          tier: pick([EncoderTier.t0, EncoderTier.t1, EncoderTier.t2]),
          videoParts: 1 + r.nextInt(3),
          hasSpeech: boolean,
          boardRevision: nonNegative(),
          transcript: maybe(() => str),
          transcriptStatus: pick([
            TranscriptStatus.none,
            TranscriptStatus.pending,
            TranscriptStatus.done,
            TranscriptStatus.failed,
          ]),
          uploads: [
            for (var i = 0; i < r.nextInt(3); i++) UploadInfo(name: str, mime: 'image/png', sizeBytes: nonNegative()),
          ],
          interruptionContext: maybe(
            () => InterruptionContext(
              interruptedActionIndex: nonNegative(50),
              interruptedSpeechChunk: str,
              completedActions: [str, str],
              suspendedStepsRemaining: nonNegative(10),
            ),
          ),
        );
      case 1:
        return EventPayload.tutorReply(
          items: [jsonMap, jsonMap],
          responseKind: str,
          model: str,
          latencyMs: nonNegative(),
        );
      case 2:
        return EventPayload.speech(
          text: str,
          startMs: nonNegative(),
          durationMs: nonNegative(),
          actionIndex: maybe(() => nonNegative(50)),
        );
      case 3:
        return EventPayload.boardOps(ops: [jsonMap], fromRevision: nonNegative(), toRevision: nonNegative());
      case 4:
        return EventPayload.observation(before: maybe(() => str), after: str);
      case 5:
        return EventPayload.system(code: str);
      case 6:
        return EventPayload.turnVideo(part: r.nextInt(3), parts: 3, video: blob);
      default:
        return EventPayload.boardCheckpoint(part: r.nextInt(3), parts: 3, data: blob);
    }
  }

  SessionEvent sessionEvent([int? kind]) {
    final p = payload(kind);
    final seq = 1 + nonNegative(1000000);
    final heavy = p is TurnVideoPayload || p is BoardCheckpointPayload;
    final part = switch (p) {
      TurnVideoPayload(:final part) => part,
      BoardCheckpointPayload(:final part) => part,
      _ => 0,
    };
    return SessionEvent(
      id: heavy
          ? '${seq.toString().padLeft(10, '0')}-${part.toString().padLeft(2, '0')}'
          : seq.toString().padLeft(10, '0'),
      ownerId: id,
      deviceId: id,
      seq: seq,
      t: nonNegative(),
      createdAt: time,
      payload: p,
    );
  }
}
