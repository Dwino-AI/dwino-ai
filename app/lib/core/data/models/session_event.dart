import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/blob_converters.dart';
import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/session_event.freezed.dart';
part '../../../generated/core/data/models/session_event.g.dart';

/// A file attached to a Student_Turn.
@freezed
abstract class UploadInfo with _$UploadInfo {
  const factory UploadInfo({required String name, required String mime, required int sizeBytes}) = _UploadInfo;

  factory UploadInfo.fromJson(Map<String, Object?> json) => _$UploadInfoFromJson(json);
}

/// What was playing when the Student interrupted the Tutor.
@freezed
abstract class InterruptionContext with _$InterruptionContext {
  const factory InterruptionContext({
    required int interruptedActionIndex,
    required String interruptedSpeechChunk,
    @Default([]) List<String> completedActions,
    @Default(0) int suspendedStepsRemaining,
  }) = _InterruptionContext;

  factory InterruptionContext.fromJson(Map<String, Object?> json) => _$InterruptionContextFromJson(json);
}

Object? _wholeMap(Map<dynamic, dynamic> map, String key) => Map<String, Object?>.from(map);

/// The kind-specific part of a Session_Event. Metadata kinds are small; `turn_video` and `board_checkpoint` are the
/// heavy kinds that hold a Blob and are never listened to.
///
/// A kind this build does not know decodes to [UnknownPayload], which keeps the raw map so an older app can show
/// the event read-only.
@Freezed(unionKey: 'kind', fallbackUnion: 'unknown')
sealed class EventPayload with _$EventPayload {
  const EventPayload._();

  @FreezedUnionValue('student_turn')
  const factory EventPayload.studentTurn({
    required int durationMs,
    @JsonKey(unknownEnumValue: EncoderTier.unknown) @Default(EncoderTier.t0) EncoderTier tier,
    @Default(1) int videoParts,
    @Default(true) bool hasSpeech,
    @Default(0) int boardRevision,
    String? transcript,
    @JsonKey(unknownEnumValue: TranscriptStatus.unknown)
    @Default(TranscriptStatus.none)
    TranscriptStatus transcriptStatus,
    @Default([]) List<UploadInfo> uploads,
    InterruptionContext? interruptionContext,
  }) = StudentTurnPayload;

  @FreezedUnionValue('tutor_reply')
  const factory EventPayload.tutorReply({
    /// Ordered text and tool-call items; typed by the Tutor loop (task 21).
    @Default([]) List<Map<String, Object?>> items,
    @Default('') String responseKind,
    @Default('') String model,
    @Default(0) int latencyMs,
  }) = TutorReplyPayload;

  @FreezedUnionValue('speech')
  const factory EventPayload.speech({
    required String text,
    required int startMs,
    required int durationMs,
    int? actionIndex,
  }) = SpeechPayload;

  @FreezedUnionValue('board_ops')
  const factory EventPayload.boardOps({
    @Default([]) List<Map<String, Object?>> ops,
    required int fromRevision,
    required int toRevision,
  }) = BoardOpsPayload;

  @FreezedUnionValue('observation')
  const factory EventPayload.observation({String? before, required String after}) = ObservationPayload;

  @FreezedUnionValue('system')
  const factory EventPayload.system({required String code}) = SystemPayload;

  @FreezedUnionValue('turn_video')
  const factory EventPayload.turnVideo({
    required int part,
    required int parts,
    @BlobConverter() required Uint8List video,
  }) = TurnVideoPayload;

  @FreezedUnionValue('board_checkpoint')
  const factory EventPayload.boardCheckpoint({
    required int part,
    required int parts,
    @BlobConverter() required Uint8List data,
  }) = BoardCheckpointPayload;

  const factory EventPayload.unknown({@JsonKey(readValue: _wholeMap) required Map<String, Object?> raw}) =
      UnknownPayload;

  factory EventPayload.fromJson(Map<String, Object?> json) => _$EventPayloadFromJson(json);

  /// Whether this kind carries a Blob (and is therefore excluded from metadata queries).
  bool get isHeavy => this is TurnVideoPayload || this is BoardCheckpointPayload;

  /// The wire value of `kind`.
  String get kind => switch (this) {
    StudentTurnPayload() => 'student_turn',
    TutorReplyPayload() => 'tutor_reply',
    SpeechPayload() => 'speech',
    BoardOpsPayload() => 'board_ops',
    ObservationPayload() => 'observation',
    SystemPayload() => 'system',
    TurnVideoPayload() => 'turn_video',
    BoardCheckpointPayload() => 'board_checkpoint',
    UnknownPayload(:final raw) => (raw['kind'] as String?) ?? 'unknown',
  };
}

/// `sessions/{sid}/events/{eid}`. The document is flat: these header fields next to the payload fields.
@freezed
abstract class SessionEvent with _$SessionEvent {
  const SessionEvent._();

  const factory SessionEvent({
    /// The document id (see EventId).
    required String id,
    required String ownerId,
    required String deviceId,
    required int seq,

    /// Milliseconds since the session started.
    required int t,
    @Default(1) int schema,
    DateTime? createdAt,
    required EventPayload payload,
  }) = _SessionEvent;

  bool get isHeavy => payload.isHeavy;

  /// The document id this event must be stored under: `{seq}` for metadata, `{seq}-{part}` for heavy parts.
  String get expectedId => switch (payload) {
    TurnVideoPayload(:final part) || BoardCheckpointPayload(:final part) => EventId.heavy(seq, part),
    _ => EventId.meta(seq),
  };

  /// Decodes a stored map. Unknown kinds become an [UnknownPayload].
  factory SessionEvent.fromJson(Map<String, Object?> json) {
    return SessionEvent(
      id: json['id'] as String? ?? '',
      ownerId: json['ownerId'] as String? ?? '',
      deviceId: json['deviceId'] as String? ?? '',
      seq: json['seq'] as int? ?? 0,
      t: json['t'] as int? ?? 0,
      schema: json['schema'] as int? ?? 1,
      createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
      payload: EventPayload.fromJson(json),
    );
  }

  /// The stored map. `createdAt` is the server timestamp sentinel while it is null (create).
  Map<String, Object?> toJson() {
    final p = payload;
    if (p is UnknownPayload) return Map.of(p.raw); // never rewritten, kept as read
    return {
      ...p.toJson(),
      'ownerId': ownerId,
      'deviceId': deviceId,
      'seq': seq,
      't': t,
      'schema': schema,
      'heavy': p.isHeavy,
      'createdAt': const ServerTimestampConverter().toJson(createdAt),
    };
  }
}
