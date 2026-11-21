import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/blob_converters.dart';
import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/session_models.freezed.dart';
part '../../../generated/core/data/models/session_models.g.dart';

/// The writer lease of a session. `expiresAt` is in server time.
@freezed
abstract class Lease with _$Lease {
  const Lease._();

  const factory Lease({required String deviceId, @TimestampConverter() required DateTime expiresAt}) = _Lease;

  factory Lease.fromJson(Map<String, Object?> json) => _$LeaseFromJson(json);

  bool isLiveAt(DateTime serverNow) => expiresAt.isAfter(serverNow);
}

/// `sessions/{sid}`. One document per Tutor_Session.
@freezed
abstract class TutorSession with _$TutorSession {
  const factory TutorSession({
    @JsonKey(includeToJson: false) required String id,
    required String workspaceId,
    required String ownerId,
    String? assignmentId,
    required String title,

    /// At most two paragraphs and 1 200 characters.
    @Default('') String observation,

    /// Resolved model identifier per Model_Role, fixed when the session starts.
    @Default({}) Map<String, String> models,

    /// Model_Role to the fallback model that served it (written by the fallback event).
    @Default({}) Map<String, String> fallbacks,
    @Default('') String configVersion,
    @Default(0) int lastSeq,
    @Default(0) int checkpointSeq,
    Lease? lease,
    @Default(false) bool hasSummary,
    @OptionalBlobConverter() Uint8List? thumbnail,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _TutorSession;

  factory TutorSession.fromJson(Map<String, Object?> json) => _$TutorSessionFromJson(json);
}
