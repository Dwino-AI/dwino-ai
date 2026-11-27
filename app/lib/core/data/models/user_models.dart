import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/blob_converters.dart';
import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/user_models.freezed.dart';
part '../../../generated/core/data/models/user_models.g.dart';

/// `users/{uid}`. Identity and preferences; it holds no credits.
@freezed
abstract class UserProfile with _$UserProfile {
  const factory UserProfile({
    required String uid,
    required String displayName,
    @OptionalBlobConverter() Uint8List? avatar,
    int? birthYear,
    int? birthMonth,
    String? locale,
    @JsonKey(unknownEnumValue: InferencePreference.unknown)
    @Default(InferencePreference.cloudOnly)
    InferencePreference inferencePreference,

    /// The look the user chose. Absent (null) means Standard; an unknown stored value also reads as null.
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) UiStyle? uiStyle,
    @Default(false) bool onboardingComplete,
    String? lastActiveWorkspaceId,

    /// Set once by the deletion flow; the rules only allow false to true. Omitted until then.
    bool? deletionPending,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _UserProfile;

  factory UserProfile.fromJson(Map<String, Object?> json) => _$UserProfileFromJson(json);
}

/// `users/{uid}/consents/{id}`. Append-only; only `withdrawnAt` can change.
@freezed
abstract class ConsentRecord with _$ConsentRecord {
  const factory ConsentRecord({
    @JsonKey(includeToJson: false) required String id,
    @JsonKey(unknownEnumValue: ConsentType.unknown) required ConsentType type,

    /// The document version the user accepted, for example a terms version.
    required String version,
    @JsonKey(unknownEnumValue: GrantedBy.unknown) @Default(GrantedBy.self) GrantedBy grantedBy,
    @ServerTimestampConverter() DateTime? grantedAt,
    @OptionalTimestampConverter() DateTime? withdrawnAt,

    /// Parental consent only.
    String? guardianName,
    String? guardianEmail,
  }) = _ConsentRecord;

  factory ConsentRecord.fromJson(Map<String, Object?> json) => _$ConsentRecordFromJson(json);
}

/// `users/{uid}/memory/current`. A single concise cross-session note, at most 2 000 characters.
@freezed
abstract class StudentMemory with _$StudentMemory {
  const factory StudentMemory({
    required String text,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _StudentMemory;

  factory StudentMemory.fromJson(Map<String, Object?> json) => _$StudentMemoryFromJson(json);
}

/// `users/{uid}/tombstones/{id}`. Tells the index sync that a document was deleted.
@freezed
abstract class Tombstone with _$Tombstone {
  const factory Tombstone({
    @JsonKey(includeToJson: false) required String id,
    required String collection,
    required String docId,
    @ServerTimestampConverter() DateTime? updatedAt,
    @TimestampConverter() required DateTime purgeAt,
  }) = _Tombstone;

  factory Tombstone.fromJson(Map<String, Object?> json) => _$TombstoneFromJson(json);
}
