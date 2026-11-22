// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/credit_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Balance {

 int get availableMicro;/// Empty until the first ledger entry (a new balance starts at zero with no entry).
 String get lastEntryId; int get schemaVersion;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this Balance to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Balance;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Balance&&(identical(other.availableMicro, _this.availableMicro) || other.availableMicro == _this.availableMicro)&&(identical(other.lastEntryId, _this.lastEntryId) || other.lastEntryId == _this.lastEntryId)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Balance;
  return Object.hash(runtimeType,_this.availableMicro,_this.lastEntryId,_this.schemaVersion,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _Balance implements Balance {
  const _Balance({required this.availableMicro, this.lastEntryId = '', this.schemaVersion = 1, @ServerTimestampConverter() this.updatedAt});
  factory _Balance.fromJson(Map<String, dynamic> json) => _$BalanceFromJson(json);

@override final  int availableMicro;
/// Empty until the first ledger entry (a new balance starts at zero with no entry).
@override@JsonKey() final  String lastEntryId;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$BalanceToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Balance&&(identical(other.availableMicro, availableMicro) || other.availableMicro == availableMicro)&&(identical(other.lastEntryId, lastEntryId) || other.lastEntryId == lastEntryId)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,availableMicro,lastEntryId,schemaVersion,updatedAt);
}



}





/// @nodoc
mixin _$LimitsDocument {

 int get maxEntryMicro; int get dailyRequests; int get dailySpendMicro;

  /// Serializes this LimitsDocument to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LimitsDocument;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LimitsDocument&&(identical(other.maxEntryMicro, _this.maxEntryMicro) || other.maxEntryMicro == _this.maxEntryMicro)&&(identical(other.dailyRequests, _this.dailyRequests) || other.dailyRequests == _this.dailyRequests)&&(identical(other.dailySpendMicro, _this.dailySpendMicro) || other.dailySpendMicro == _this.dailySpendMicro));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LimitsDocument;
  return Object.hash(runtimeType,_this.maxEntryMicro,_this.dailyRequests,_this.dailySpendMicro);
}



}





/// @nodoc
@JsonSerializable()

class _LimitsDocument implements LimitsDocument {
  const _LimitsDocument({required this.maxEntryMicro, required this.dailyRequests, required this.dailySpendMicro});
  factory _LimitsDocument.fromJson(Map<String, dynamic> json) => _$LimitsDocumentFromJson(json);

@override final  int maxEntryMicro;
@override final  int dailyRequests;
@override final  int dailySpendMicro;


@override
Map<String, dynamic> toJson() {
  return _$LimitsDocumentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LimitsDocument&&(identical(other.maxEntryMicro, maxEntryMicro) || other.maxEntryMicro == maxEntryMicro)&&(identical(other.dailyRequests, dailyRequests) || other.dailyRequests == dailyRequests)&&(identical(other.dailySpendMicro, dailySpendMicro) || other.dailySpendMicro == dailySpendMicro));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,maxEntryMicro,dailyRequests,dailySpendMicro);
}



}





/// @nodoc
mixin _$LedgerPart {

@JsonKey(unknownEnumValue: LedgerReason.unknown) LedgerReason get reason; int get amountMicro; String? get modelId;

  /// Serializes this LedgerPart to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LedgerPart;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerPart&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.amountMicro, _this.amountMicro) || other.amountMicro == _this.amountMicro)&&(identical(other.modelId, _this.modelId) || other.modelId == _this.modelId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LedgerPart;
  return Object.hash(runtimeType,_this.reason,_this.amountMicro,_this.modelId);
}



}





/// @nodoc
@JsonSerializable()

class _LedgerPart implements LedgerPart {
  const _LedgerPart({@JsonKey(unknownEnumValue: LedgerReason.unknown) required this.reason, required this.amountMicro, this.modelId});
  factory _LedgerPart.fromJson(Map<String, dynamic> json) => _$LedgerPartFromJson(json);

@override@JsonKey(unknownEnumValue: LedgerReason.unknown) final  LedgerReason reason;
@override final  int amountMicro;
@override final  String? modelId;


@override
Map<String, dynamic> toJson() {
  return _$LedgerPartToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerPart&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.amountMicro, amountMicro) || other.amountMicro == amountMicro)&&(identical(other.modelId, modelId) || other.modelId == modelId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,reason,amountMicro,modelId);
}



}





/// @nodoc
mixin _$LedgerEntry {

/// The document id, `{requestId}:{type}`.
@JsonKey(includeToJson: false) String get id;@JsonKey(unknownEnumValue: LedgerEntryType.unknown) LedgerEntryType get type;/// Signed: negative for debits.
 int get amountMicro; int get balanceAfterMicro;@JsonKey(unknownEnumValue: LedgerReason.unknown) LedgerReason get reason; String get requestId; String get actorId; String? get modelId; String? get priceVersion;/// Usage breakdown (token counts by modality) that produced the cost.
 Map<String, int>? get usage; String? get sessionId; String? get relatedEntryId;/// The calls of a settled Turn_Bundle with their share of the debit (positive amounts). Null for other entries.
 List<LedgerPart>? get parts;/// The part of the computed cost that could not be charged (balance or overrun cap).
 int? get shortfallMicro;@ServerTimestampConverter() DateTime? get createdAt;

  /// Serializes this LedgerEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LedgerEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.amountMicro, _this.amountMicro) || other.amountMicro == _this.amountMicro)&&(identical(other.balanceAfterMicro, _this.balanceAfterMicro) || other.balanceAfterMicro == _this.balanceAfterMicro)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.requestId, _this.requestId) || other.requestId == _this.requestId)&&(identical(other.actorId, _this.actorId) || other.actorId == _this.actorId)&&(identical(other.modelId, _this.modelId) || other.modelId == _this.modelId)&&(identical(other.priceVersion, _this.priceVersion) || other.priceVersion == _this.priceVersion)&&const DeepCollectionEquality().equals(other.usage, _this.usage)&&(identical(other.sessionId, _this.sessionId) || other.sessionId == _this.sessionId)&&(identical(other.relatedEntryId, _this.relatedEntryId) || other.relatedEntryId == _this.relatedEntryId)&&const DeepCollectionEquality().equals(other.parts, _this.parts)&&(identical(other.shortfallMicro, _this.shortfallMicro) || other.shortfallMicro == _this.shortfallMicro)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LedgerEntry;
  return Object.hash(runtimeType,_this.id,_this.type,_this.amountMicro,_this.balanceAfterMicro,_this.reason,_this.requestId,_this.actorId,_this.modelId,_this.priceVersion,const DeepCollectionEquality().hash(_this.usage),_this.sessionId,_this.relatedEntryId,const DeepCollectionEquality().hash(_this.parts),_this.shortfallMicro,_this.createdAt);
}



}





/// @nodoc
@JsonSerializable()

class _LedgerEntry implements LedgerEntry {
  const _LedgerEntry({@JsonKey(includeToJson: false) required this.id, @JsonKey(unknownEnumValue: LedgerEntryType.unknown) required this.type, required this.amountMicro, required this.balanceAfterMicro, @JsonKey(unknownEnumValue: LedgerReason.unknown) required this.reason, required this.requestId, required this.actorId, this.modelId, this.priceVersion,  Map<String, int>? usage, this.sessionId, this.relatedEntryId,  List<LedgerPart>? parts, this.shortfallMicro, @ServerTimestampConverter() this.createdAt}): _usage = usage,_parts = parts;
  factory _LedgerEntry.fromJson(Map<String, dynamic> json) => _$LedgerEntryFromJson(json);

/// The document id, `{requestId}:{type}`.
@override@JsonKey(includeToJson: false) final  String id;
@override@JsonKey(unknownEnumValue: LedgerEntryType.unknown) final  LedgerEntryType type;
/// Signed: negative for debits.
@override final  int amountMicro;
@override final  int balanceAfterMicro;
@override@JsonKey(unknownEnumValue: LedgerReason.unknown) final  LedgerReason reason;
@override final  String requestId;
@override final  String actorId;
@override final  String? modelId;
@override final  String? priceVersion;
/// Usage breakdown (token counts by modality) that produced the cost.
 final  Map<String, int>? _usage;
/// Usage breakdown (token counts by modality) that produced the cost.
@override Map<String, int>? get usage {
  final value = _usage;
  if (value == null) return null;
  if (_usage is EqualUnmodifiableMapView) return _usage;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  String? sessionId;
@override final  String? relatedEntryId;
/// The calls of a settled Turn_Bundle with their share of the debit (positive amounts). Null for other entries.
 final  List<LedgerPart>? _parts;
/// The calls of a settled Turn_Bundle with their share of the debit (positive amounts). Null for other entries.
@override List<LedgerPart>? get parts {
  final value = _parts;
  if (value == null) return null;
  if (_parts is EqualUnmodifiableListView) return _parts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

/// The part of the computed cost that could not be charged (balance or overrun cap).
@override final  int? shortfallMicro;
@override@ServerTimestampConverter() final  DateTime? createdAt;


@override
Map<String, dynamic> toJson() {
  return _$LedgerEntryToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.amountMicro, amountMicro) || other.amountMicro == amountMicro)&&(identical(other.balanceAfterMicro, balanceAfterMicro) || other.balanceAfterMicro == balanceAfterMicro)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.requestId, requestId) || other.requestId == requestId)&&(identical(other.actorId, actorId) || other.actorId == actorId)&&(identical(other.modelId, modelId) || other.modelId == modelId)&&(identical(other.priceVersion, priceVersion) || other.priceVersion == priceVersion)&&const DeepCollectionEquality().equals(other.usage, _usage)&&(identical(other.sessionId, sessionId) || other.sessionId == sessionId)&&(identical(other.relatedEntryId, relatedEntryId) || other.relatedEntryId == relatedEntryId)&&const DeepCollectionEquality().equals(other.parts, _parts)&&(identical(other.shortfallMicro, shortfallMicro) || other.shortfallMicro == shortfallMicro)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,type,amountMicro,balanceAfterMicro,reason,requestId,actorId,modelId,priceVersion,const DeepCollectionEquality().hash(_usage),sessionId,relatedEntryId,const DeepCollectionEquality().hash(_parts),shortfallMicro,createdAt);
}



}





/// @nodoc
mixin _$DailyUsage {

@JsonKey(includeToJson: false) String get id; String get uid;/// Days since the Unix epoch (UTC).
 int get day; int get requests; int get spentMicro;@TimestampConverter() DateTime get expireAt;

  /// Serializes this DailyUsage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DailyUsage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DailyUsage&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.day, _this.day) || other.day == _this.day)&&(identical(other.requests, _this.requests) || other.requests == _this.requests)&&(identical(other.spentMicro, _this.spentMicro) || other.spentMicro == _this.spentMicro)&&(identical(other.expireAt, _this.expireAt) || other.expireAt == _this.expireAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DailyUsage;
  return Object.hash(runtimeType,_this.id,_this.uid,_this.day,_this.requests,_this.spentMicro,_this.expireAt);
}



}





/// @nodoc
@JsonSerializable()

class _DailyUsage implements DailyUsage {
  const _DailyUsage({@JsonKey(includeToJson: false) required this.id, required this.uid, required this.day, required this.requests, required this.spentMicro, @TimestampConverter() required this.expireAt});
  factory _DailyUsage.fromJson(Map<String, dynamic> json) => _$DailyUsageFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String uid;
/// Days since the Unix epoch (UTC).
@override final  int day;
@override final  int requests;
@override final  int spentMicro;
@override@TimestampConverter() final  DateTime expireAt;


@override
Map<String, dynamic> toJson() {
  return _$DailyUsageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DailyUsage&&(identical(other.id, id) || other.id == id)&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.day, day) || other.day == day)&&(identical(other.requests, requests) || other.requests == requests)&&(identical(other.spentMicro, spentMicro) || other.spentMicro == spentMicro)&&(identical(other.expireAt, expireAt) || other.expireAt == expireAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,uid,day,requests,spentMicro,expireAt);
}



}





/// @nodoc
mixin _$CreditRequest {

/// The document id, which is the Workspace id.
@JsonKey(includeToJson: false) String get id; String get workspaceId; String get requesterId; String get purpose; String? get organization;@JsonKey(unknownEnumValue: CreditRequestStatus.unknown) CreditRequestStatus get status; int get attempt;/// Operator fields; never written by the client.
@JsonKey(includeToJson: false) String? get decisionNote;@JsonKey(includeToJson: false) int? get grantedMicro;@JsonKey(includeToJson: false)@OptionalTimestampConverter() DateTime? get decidedAt; int get schemaVersion;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this CreditRequest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CreditRequest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreditRequest&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.workspaceId, _this.workspaceId) || other.workspaceId == _this.workspaceId)&&(identical(other.requesterId, _this.requesterId) || other.requesterId == _this.requesterId)&&(identical(other.purpose, _this.purpose) || other.purpose == _this.purpose)&&(identical(other.organization, _this.organization) || other.organization == _this.organization)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.attempt, _this.attempt) || other.attempt == _this.attempt)&&(identical(other.decisionNote, _this.decisionNote) || other.decisionNote == _this.decisionNote)&&(identical(other.grantedMicro, _this.grantedMicro) || other.grantedMicro == _this.grantedMicro)&&(identical(other.decidedAt, _this.decidedAt) || other.decidedAt == _this.decidedAt)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CreditRequest;
  return Object.hash(runtimeType,_this.id,_this.workspaceId,_this.requesterId,_this.purpose,_this.organization,_this.status,_this.attempt,_this.decisionNote,_this.grantedMicro,_this.decidedAt,_this.schemaVersion,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _CreditRequest implements CreditRequest {
  const _CreditRequest({@JsonKey(includeToJson: false) required this.id, required this.workspaceId, required this.requesterId, required this.purpose, this.organization, @JsonKey(unknownEnumValue: CreditRequestStatus.unknown) this.status = CreditRequestStatus.pending, this.attempt = 1, @JsonKey(includeToJson: false) this.decisionNote, @JsonKey(includeToJson: false) this.grantedMicro, @JsonKey(includeToJson: false)@OptionalTimestampConverter() this.decidedAt, this.schemaVersion = 1, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt});
  factory _CreditRequest.fromJson(Map<String, dynamic> json) => _$CreditRequestFromJson(json);

/// The document id, which is the Workspace id.
@override@JsonKey(includeToJson: false) final  String id;
@override final  String workspaceId;
@override final  String requesterId;
@override final  String purpose;
@override final  String? organization;
@override@JsonKey(unknownEnumValue: CreditRequestStatus.unknown) final  CreditRequestStatus status;
@override@JsonKey() final  int attempt;
/// Operator fields; never written by the client.
@override@JsonKey(includeToJson: false) final  String? decisionNote;
@override@JsonKey(includeToJson: false) final  int? grantedMicro;
@override@JsonKey(includeToJson: false)@OptionalTimestampConverter() final  DateTime? decidedAt;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$CreditRequestToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreditRequest&&(identical(other.id, id) || other.id == id)&&(identical(other.workspaceId, workspaceId) || other.workspaceId == workspaceId)&&(identical(other.requesterId, requesterId) || other.requesterId == requesterId)&&(identical(other.purpose, purpose) || other.purpose == purpose)&&(identical(other.organization, organization) || other.organization == organization)&&(identical(other.status, status) || other.status == status)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.decisionNote, decisionNote) || other.decisionNote == decisionNote)&&(identical(other.grantedMicro, grantedMicro) || other.grantedMicro == grantedMicro)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,workspaceId,requesterId,purpose,organization,status,attempt,decisionNote,grantedMicro,decidedAt,schemaVersion,createdAt,updatedAt);
}



}




// dart format on
