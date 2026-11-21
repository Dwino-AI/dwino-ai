// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/session_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Lease _$LeaseFromJson(Map<String, dynamic> json) => _Lease(
  deviceId: json['deviceId'] as String,
  expiresAt: const TimestampConverter().fromJson(json['expiresAt']),
);

Map<String, dynamic> _$LeaseToJson(_Lease instance) => <String, dynamic>{
  'deviceId': instance.deviceId,
  'expiresAt': ?const TimestampConverter().toJson(instance.expiresAt),
};

_TutorSession _$TutorSessionFromJson(Map<String, dynamic> json) =>
    _TutorSession(
      id: json['id'] as String,
      workspaceId: json['workspaceId'] as String,
      ownerId: json['ownerId'] as String,
      assignmentId: json['assignmentId'] as String?,
      title: json['title'] as String,
      observation: json['observation'] as String? ?? '',
      models:
          (json['models'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as String),
          ) ??
          const {},
      fallbacks:
          (json['fallbacks'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as String),
          ) ??
          const {},
      configVersion: json['configVersion'] as String? ?? '',
      lastSeq: (json['lastSeq'] as num?)?.toInt() ?? 0,
      checkpointSeq: (json['checkpointSeq'] as num?)?.toInt() ?? 0,
      lease: json['lease'] == null
          ? null
          : Lease.fromJson(json['lease'] as Map<String, dynamic>),
      hasSummary: json['hasSummary'] as bool? ?? false,
      thumbnail: const OptionalBlobConverter().fromJson(json['thumbnail']),
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
      updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
    );

Map<String, dynamic> _$TutorSessionToJson(_TutorSession instance) =>
    <String, dynamic>{
      'workspaceId': instance.workspaceId,
      'ownerId': instance.ownerId,
      'assignmentId': ?instance.assignmentId,
      'title': instance.title,
      'observation': instance.observation,
      'models': instance.models,
      'fallbacks': instance.fallbacks,
      'configVersion': instance.configVersion,
      'lastSeq': instance.lastSeq,
      'checkpointSeq': instance.checkpointSeq,
      'lease': ?instance.lease?.toJson(),
      'hasSummary': instance.hasSummary,
      'thumbnail': ?const OptionalBlobConverter().toJson(instance.thumbnail),
      'schemaVersion': instance.schemaVersion,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };
