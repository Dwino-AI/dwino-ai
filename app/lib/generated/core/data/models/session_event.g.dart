// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/session_event.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UploadInfo _$UploadInfoFromJson(Map<String, dynamic> json) => _UploadInfo(
  name: json['name'] as String,
  mime: json['mime'] as String,
  sizeBytes: (json['sizeBytes'] as num).toInt(),
);

Map<String, dynamic> _$UploadInfoToJson(_UploadInfo instance) =>
    <String, dynamic>{
      'name': instance.name,
      'mime': instance.mime,
      'sizeBytes': instance.sizeBytes,
    };

_InterruptionContext _$InterruptionContextFromJson(Map<String, dynamic> json) =>
    _InterruptionContext(
      interruptedActionIndex: (json['interruptedActionIndex'] as num).toInt(),
      interruptedSpeechChunk: json['interruptedSpeechChunk'] as String,
      completedActions:
          (json['completedActions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      suspendedStepsRemaining:
          (json['suspendedStepsRemaining'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$InterruptionContextToJson(
  _InterruptionContext instance,
) => <String, dynamic>{
  'interruptedActionIndex': instance.interruptedActionIndex,
  'interruptedSpeechChunk': instance.interruptedSpeechChunk,
  'completedActions': instance.completedActions,
  'suspendedStepsRemaining': instance.suspendedStepsRemaining,
};

StudentTurnPayload _$StudentTurnPayloadFromJson(Map<String, dynamic> json) =>
    StudentTurnPayload(
      durationMs: (json['durationMs'] as num).toInt(),
      tier:
          $enumDecodeNullable(
            _$EncoderTierEnumMap,
            json['tier'],
            unknownValue: EncoderTier.unknown,
          ) ??
          EncoderTier.t0,
      videoParts: (json['videoParts'] as num?)?.toInt() ?? 1,
      hasSpeech: json['hasSpeech'] as bool? ?? true,
      boardRevision: (json['boardRevision'] as num?)?.toInt() ?? 0,
      transcript: json['transcript'] as String?,
      transcriptStatus:
          $enumDecodeNullable(
            _$TranscriptStatusEnumMap,
            json['transcriptStatus'],
            unknownValue: TranscriptStatus.unknown,
          ) ??
          TranscriptStatus.none,
      uploads:
          (json['uploads'] as List<dynamic>?)
              ?.map((e) => UploadInfo.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      interruptionContext: json['interruptionContext'] == null
          ? null
          : InterruptionContext.fromJson(
              json['interruptionContext'] as Map<String, dynamic>,
            ),
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$StudentTurnPayloadToJson(StudentTurnPayload instance) =>
    <String, dynamic>{
      'durationMs': instance.durationMs,
      'tier': _$EncoderTierEnumMap[instance.tier]!,
      'videoParts': instance.videoParts,
      'hasSpeech': instance.hasSpeech,
      'boardRevision': instance.boardRevision,
      'transcript': ?instance.transcript,
      'transcriptStatus': _$TranscriptStatusEnumMap[instance.transcriptStatus]!,
      'uploads': instance.uploads.map((e) => e.toJson()).toList(),
      'interruptionContext': ?instance.interruptionContext?.toJson(),
      'kind': instance.$type,
    };

const _$EncoderTierEnumMap = {
  EncoderTier.t0: 't0',
  EncoderTier.t1: 't1',
  EncoderTier.t2: 't2',
  EncoderTier.unknown: 'unknown',
};

const _$TranscriptStatusEnumMap = {
  TranscriptStatus.none: 'none',
  TranscriptStatus.pending: 'pending',
  TranscriptStatus.done: 'done',
  TranscriptStatus.failed: 'failed',
  TranscriptStatus.unknown: 'unknown',
};

TutorReplyPayload _$TutorReplyPayloadFromJson(Map<String, dynamic> json) =>
    TutorReplyPayload(
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          const [],
      responseKind: json['responseKind'] as String? ?? '',
      model: json['model'] as String? ?? '',
      latencyMs: (json['latencyMs'] as num?)?.toInt() ?? 0,
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$TutorReplyPayloadToJson(TutorReplyPayload instance) =>
    <String, dynamic>{
      'items': instance.items,
      'responseKind': instance.responseKind,
      'model': instance.model,
      'latencyMs': instance.latencyMs,
      'kind': instance.$type,
    };

SpeechPayload _$SpeechPayloadFromJson(Map<String, dynamic> json) =>
    SpeechPayload(
      text: json['text'] as String,
      startMs: (json['startMs'] as num).toInt(),
      durationMs: (json['durationMs'] as num).toInt(),
      actionIndex: (json['actionIndex'] as num?)?.toInt(),
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$SpeechPayloadToJson(SpeechPayload instance) =>
    <String, dynamic>{
      'text': instance.text,
      'startMs': instance.startMs,
      'durationMs': instance.durationMs,
      'actionIndex': ?instance.actionIndex,
      'kind': instance.$type,
    };

BoardOpsPayload _$BoardOpsPayloadFromJson(Map<String, dynamic> json) =>
    BoardOpsPayload(
      ops:
          (json['ops'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          const [],
      fromRevision: (json['fromRevision'] as num).toInt(),
      toRevision: (json['toRevision'] as num).toInt(),
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$BoardOpsPayloadToJson(BoardOpsPayload instance) =>
    <String, dynamic>{
      'ops': instance.ops,
      'fromRevision': instance.fromRevision,
      'toRevision': instance.toRevision,
      'kind': instance.$type,
    };

ObservationPayload _$ObservationPayloadFromJson(Map<String, dynamic> json) =>
    ObservationPayload(
      before: json['before'] as String?,
      after: json['after'] as String,
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$ObservationPayloadToJson(ObservationPayload instance) =>
    <String, dynamic>{
      'before': ?instance.before,
      'after': instance.after,
      'kind': instance.$type,
    };

SystemPayload _$SystemPayloadFromJson(Map<String, dynamic> json) =>
    SystemPayload(code: json['code'] as String, $type: json['kind'] as String?);

Map<String, dynamic> _$SystemPayloadToJson(SystemPayload instance) =>
    <String, dynamic>{'code': instance.code, 'kind': instance.$type};

TurnVideoPayload _$TurnVideoPayloadFromJson(Map<String, dynamic> json) =>
    TurnVideoPayload(
      part: (json['part'] as num).toInt(),
      parts: (json['parts'] as num).toInt(),
      video: const BlobConverter().fromJson(json['video']),
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$TurnVideoPayloadToJson(TurnVideoPayload instance) =>
    <String, dynamic>{
      'part': instance.part,
      'parts': instance.parts,
      'video': ?const BlobConverter().toJson(instance.video),
      'kind': instance.$type,
    };

BoardCheckpointPayload _$BoardCheckpointPayloadFromJson(
  Map<String, dynamic> json,
) => BoardCheckpointPayload(
  part: (json['part'] as num).toInt(),
  parts: (json['parts'] as num).toInt(),
  data: const BlobConverter().fromJson(json['data']),
  $type: json['kind'] as String?,
);

Map<String, dynamic> _$BoardCheckpointPayloadToJson(
  BoardCheckpointPayload instance,
) => <String, dynamic>{
  'part': instance.part,
  'parts': instance.parts,
  'data': ?const BlobConverter().toJson(instance.data),
  'kind': instance.$type,
};

UnknownPayload _$UnknownPayloadFromJson(Map<String, dynamic> json) =>
    UnknownPayload(
      raw: _wholeMap(json, 'raw') as Map<String, dynamic>,
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$UnknownPayloadToJson(UnknownPayload instance) =>
    <String, dynamic>{'raw': instance.raw, 'kind': instance.$type};
