import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/credit_models.freezed.dart';
part '../../../generated/core/data/models/credit_models.g.dart';

/// `workspaces/{wid}/balance/current`. All amounts are integer micro-credits.
@freezed
abstract class Balance with _$Balance {
  const factory Balance({
    required int availableMicro,

    /// Empty until the first ledger entry (a new balance starts at zero with no entry).
    @Default('') String lastEntryId,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _Balance;

  factory Balance.fromJson(Map<String, Object?> json) => _$BalanceFromJson(json);
}

/// `config/credits`. Written by operators, read by the rules and the app.
@freezed
abstract class LimitsDocument with _$LimitsDocument {
  const factory LimitsDocument({required int maxEntryMicro, required int dailyRequests, required int dailySpendMicro}) =
      _LimitsDocument;

  factory LimitsDocument.fromJson(Map<String, Object?> json) => _$LimitsDocumentFromJson(json);
}

/// One call inside a settled Turn_Bundle: what it was for, the model and what it cost.
@freezed
abstract class LedgerPart with _$LedgerPart {
  const factory LedgerPart({
    @JsonKey(unknownEnumValue: LedgerReason.unknown) required LedgerReason reason,
    required int amountMicro,
    String? modelId,
  }) = _LedgerPart;

  factory LedgerPart.fromJson(Map<String, Object?> json) => _$LedgerPartFromJson(json);
}

/// `workspaces/{wid}/ledger/{requestId}:{type}`. Immutable. For a settled Turn_Bundle, `requestId` is the bundle id.
@freezed
abstract class LedgerEntry with _$LedgerEntry {
  const factory LedgerEntry({
    /// The document id, `{requestId}:{type}`.
    @JsonKey(includeToJson: false) required String id,
    @JsonKey(unknownEnumValue: LedgerEntryType.unknown) required LedgerEntryType type,

    /// Signed: negative for debits.
    required int amountMicro,
    required int balanceAfterMicro,
    @JsonKey(unknownEnumValue: LedgerReason.unknown) required LedgerReason reason,
    required String requestId,
    required String actorId,
    String? modelId,
    String? priceVersion,

    /// Usage breakdown (token counts by modality) that produced the cost.
    Map<String, int>? usage,
    String? sessionId,
    String? relatedEntryId,

    /// The calls of a settled Turn_Bundle with their share of the debit (positive amounts). Null for other entries.
    List<LedgerPart>? parts,

    /// The part of the computed cost that could not be charged (balance or overrun cap).
    int? shortfallMicro,
    @ServerTimestampConverter() DateTime? createdAt,
  }) = _LedgerEntry;

  factory LedgerEntry.fromJson(Map<String, Object?> json) => _$LedgerEntryFromJson(json);

  /// The document id for an entry of [type] of request [requestId].
  static String idFor(String requestId, LedgerEntryType type) => '$requestId:${_wire(type)}';

  static String _wire(LedgerEntryType type) => switch (type) {
    LedgerEntryType.lateAdjustment => 'late_adjustment',
    _ => type.name,
  };
}

/// `workspaces/{wid}/usage/{day}~{uid}`. Bounds the debits of one user in one UTC day.
@freezed
abstract class DailyUsage with _$DailyUsage {
  const factory DailyUsage({
    @JsonKey(includeToJson: false) required String id,
    required String uid,

    /// Days since the Unix epoch (UTC).
    required int day,
    required int requests,
    required int spentMicro,
    @TimestampConverter() required DateTime expireAt,
  }) = _DailyUsage;

  factory DailyUsage.fromJson(Map<String, Object?> json) => _$DailyUsageFromJson(json);

  static String idFor(int day, String uid) => '$day~$uid';
}

/// `creditRequests/{workspaceId}`, one per Workspace. The requester creates it as pending and resubmits after a
/// decision; operators set the decision fields with the Admin SDK (Requirement 53).
@freezed
abstract class CreditRequest with _$CreditRequest {
  const factory CreditRequest({
    /// The document id, which is the Workspace id.
    @JsonKey(includeToJson: false) required String id,
    required String workspaceId,
    required String requesterId,
    required String purpose,
    String? organization,
    @JsonKey(unknownEnumValue: CreditRequestStatus.unknown)
    @Default(CreditRequestStatus.pending)
    CreditRequestStatus status,
    @Default(1) int attempt,

    /// Operator fields; never written by the client.
    @JsonKey(includeToJson: false) String? decisionNote,
    @JsonKey(includeToJson: false) int? grantedMicro,
    @JsonKey(includeToJson: false) @OptionalTimestampConverter() DateTime? decidedAt,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _CreditRequest;

  factory CreditRequest.fromJson(Map<String, Object?> json) => _$CreditRequestFromJson(json);

  static const int maxPurposeLength = 500;
  static const int maxOrganizationLength = 120;
}
