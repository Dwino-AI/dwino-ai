import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/content_models.freezed.dart';
part '../../../generated/core/data/models/content_models.g.dart';

/// `users/{uid}/companionResults/{id}`. At most 20 KB.
@freezed
abstract class CompanionResult with _$CompanionResult {
  const factory CompanionResult({
    @JsonKey(includeToJson: false) required String id,
    required String workspaceId,
    @JsonKey(unknownEnumValue: CompanionTool.unknown) required CompanionTool tool,

    /// A short description of the input (never the full text).
    @Default('') String input,

    /// The result, as JSON text.
    required String output,
    @JsonKey(unknownEnumValue: ProducedBy.unknown) required ProducedBy producedBy,
    String? modelId,
    int? score,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _CompanionResult;

  factory CompanionResult.fromJson(Map<String, Object?> json) => _$CompanionResultFromJson(json);
}

/// `sessionSummaries/{sid}`. Created once.
@freezed
abstract class SessionSummary with _$SessionSummary {
  const factory SessionSummary({
    /// The session id, which is also the document id.
    @JsonKey(includeToJson: false) required String id,
    required String ownerId,
    required String workspaceId,
    required String text,
    @Default([]) List<String> highlights,

    /// Sequence number of the last session event this summary covers. Null for a summary written before it existed.
    int? sourceSeq,
    required String createdBy,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _SessionSummary;

  factory SessionSummary.fromJson(Map<String, Object?> json) => _$SessionSummaryFromJson(json);
}
