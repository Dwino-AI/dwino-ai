import 'package:json_annotation/json_annotation.dart';

// Every enum has an `unknown` member. Fields that use these enums set `@JsonKey(unknownEnumValue: X.unknown)`, so a
// value written by a newer app never throws when an older app reads it.

@JsonEnum(fieldRename: FieldRename.snake)
enum InferencePreference { cloudOnly, onDeviceWithCloudFallback, unknown }

/// Light, dark, or following the system (Requirement 37.2).
@JsonEnum(fieldRename: FieldRename.snake)
enum ThemePreference { system, light, dark, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum ConsentType { terms, privacy, parental, analytics, crashReports, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum GrantedBy { self, parent, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum WorkspaceType { personal, teacher, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum WorkspaceStatus { active, suspended, deleting, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum MembershipRole { owner, student, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum MembershipStatus { active, removed, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum LedgerEntryType { grant, hold, settle, release, expiry, lateAdjustment, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum LedgerReason {
  grantRequest,
  grantPurchase,
  grantTeacher,
  grantPromo,
  grantAdjustment,
  tutorTurn,
  transcription,
  summary,
  tts,
  companionSummarize,
  companionTranslate,
  companionQuiz,
  companionGame,
  release,
  expiryCharge,
  lateAdjustment,
  unknown,
}

@JsonEnum(fieldRename: FieldRename.snake)
enum CreditRequestStatus { pending, approved, rejected, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum CompanionTool { summarize, translate, quiz, game, unknown }

/// Which class of model produced a result.
@JsonEnum(fieldRename: FieldRename.snake)
enum ProducedBy { onDevice, cloud, unknown }

@JsonEnum(fieldRename: FieldRename.snake)
enum TranscriptStatus { none, pending, done, failed, unknown }

/// Quality tier of an encoded Turn_Video.
@JsonEnum(fieldRename: FieldRename.snake)
enum EncoderTier { t0, t1, t2, unknown }

/// The stored (snake_case) name of an enum value, the same string json_serializable writes. Used when an update
/// sends a single field instead of a whole document.
String wireName(Enum value) => value.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
