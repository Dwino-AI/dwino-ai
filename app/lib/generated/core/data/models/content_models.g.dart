// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/content_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CompanionResult _$CompanionResultFromJson(Map<String, dynamic> json) =>
    _CompanionResult(
      id: json['id'] as String,
      workspaceId: json['workspaceId'] as String,
      tool: $enumDecode(
        _$CompanionToolEnumMap,
        json['tool'],
        unknownValue: CompanionTool.unknown,
      ),
      input: json['input'] as String? ?? '',
      output: json['output'] as String,
      producedBy: $enumDecode(
        _$ProducedByEnumMap,
        json['producedBy'],
        unknownValue: ProducedBy.unknown,
      ),
      modelId: json['modelId'] as String?,
      score: (json['score'] as num?)?.toInt(),
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
      updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
    );

Map<String, dynamic> _$CompanionResultToJson(_CompanionResult instance) =>
    <String, dynamic>{
      'workspaceId': instance.workspaceId,
      'tool': _$CompanionToolEnumMap[instance.tool]!,
      'input': instance.input,
      'output': instance.output,
      'producedBy': _$ProducedByEnumMap[instance.producedBy]!,
      'modelId': ?instance.modelId,
      'score': ?instance.score,
      'schemaVersion': instance.schemaVersion,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };

const _$CompanionToolEnumMap = {
  CompanionTool.summarize: 'summarize',
  CompanionTool.translate: 'translate',
  CompanionTool.quiz: 'quiz',
  CompanionTool.game: 'game',
  CompanionTool.unknown: 'unknown',
};

const _$ProducedByEnumMap = {
  ProducedBy.onDevice: 'on_device',
  ProducedBy.cloud: 'cloud',
  ProducedBy.unknown: 'unknown',
};

_SessionSummary _$SessionSummaryFromJson(Map<String, dynamic> json) =>
    _SessionSummary(
      id: json['id'] as String,
      ownerId: json['ownerId'] as String,
      workspaceId: json['workspaceId'] as String,
      text: json['text'] as String,
      highlights:
          (json['highlights'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      sourceSeq: (json['sourceSeq'] as num?)?.toInt(),
      createdBy: json['createdBy'] as String,
      createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
      updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
    );

Map<String, dynamic> _$SessionSummaryToJson(_SessionSummary instance) =>
    <String, dynamic>{
      'ownerId': instance.ownerId,
      'workspaceId': instance.workspaceId,
      'text': instance.text,
      'highlights': instance.highlights,
      'sourceSeq': ?instance.sourceSeq,
      'createdBy': instance.createdBy,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };
