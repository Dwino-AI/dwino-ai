// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/user_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$UserProfile {

 String get uid; String get displayName;@OptionalBlobConverter() Uint8List? get avatar; int? get birthYear; int? get birthMonth; String? get locale;@JsonKey(unknownEnumValue: InferencePreference.unknown) InferencePreference get inferencePreference;/// The look the user chose. Absent (null) means Standard; an unknown stored value also reads as null.
@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) UiStyle? get uiStyle; bool get onboardingComplete; String? get lastActiveWorkspaceId;/// Set once by the deletion flow; the rules only allow false to true. Omitted until then.
 bool? get deletionPending; int get schemaVersion;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this UserProfile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as UserProfile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserProfile&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&const DeepCollectionEquality().equals(other.avatar, _this.avatar)&&(identical(other.birthYear, _this.birthYear) || other.birthYear == _this.birthYear)&&(identical(other.birthMonth, _this.birthMonth) || other.birthMonth == _this.birthMonth)&&(identical(other.locale, _this.locale) || other.locale == _this.locale)&&(identical(other.inferencePreference, _this.inferencePreference) || other.inferencePreference == _this.inferencePreference)&&(identical(other.uiStyle, _this.uiStyle) || other.uiStyle == _this.uiStyle)&&(identical(other.onboardingComplete, _this.onboardingComplete) || other.onboardingComplete == _this.onboardingComplete)&&(identical(other.lastActiveWorkspaceId, _this.lastActiveWorkspaceId) || other.lastActiveWorkspaceId == _this.lastActiveWorkspaceId)&&(identical(other.deletionPending, _this.deletionPending) || other.deletionPending == _this.deletionPending)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as UserProfile;
  return Object.hash(runtimeType,_this.uid,_this.displayName,const DeepCollectionEquality().hash(_this.avatar),_this.birthYear,_this.birthMonth,_this.locale,_this.inferencePreference,_this.uiStyle,_this.onboardingComplete,_this.lastActiveWorkspaceId,_this.deletionPending,_this.schemaVersion,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _UserProfile implements UserProfile {
  const _UserProfile({required this.uid, required this.displayName, @OptionalBlobConverter() this.avatar, this.birthYear, this.birthMonth, this.locale, @JsonKey(unknownEnumValue: InferencePreference.unknown) this.inferencePreference = InferencePreference.cloudOnly, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) this.uiStyle, this.onboardingComplete = false, this.lastActiveWorkspaceId, this.deletionPending, this.schemaVersion = 1, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt});
  factory _UserProfile.fromJson(Map<String, dynamic> json) => _$UserProfileFromJson(json);

@override final  String uid;
@override final  String displayName;
@override@OptionalBlobConverter() final  Uint8List? avatar;
@override final  int? birthYear;
@override final  int? birthMonth;
@override final  String? locale;
@override@JsonKey(unknownEnumValue: InferencePreference.unknown) final  InferencePreference inferencePreference;
/// The look the user chose. Absent (null) means Standard; an unknown stored value also reads as null.
@override@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) final  UiStyle? uiStyle;
@override@JsonKey() final  bool onboardingComplete;
@override final  String? lastActiveWorkspaceId;
/// Set once by the deletion flow; the rules only allow false to true. Omitted until then.
@override final  bool? deletionPending;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$UserProfileToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserProfile&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&const DeepCollectionEquality().equals(other.avatar, avatar)&&(identical(other.birthYear, birthYear) || other.birthYear == birthYear)&&(identical(other.birthMonth, birthMonth) || other.birthMonth == birthMonth)&&(identical(other.locale, locale) || other.locale == locale)&&(identical(other.inferencePreference, inferencePreference) || other.inferencePreference == inferencePreference)&&(identical(other.uiStyle, uiStyle) || other.uiStyle == uiStyle)&&(identical(other.onboardingComplete, onboardingComplete) || other.onboardingComplete == onboardingComplete)&&(identical(other.lastActiveWorkspaceId, lastActiveWorkspaceId) || other.lastActiveWorkspaceId == lastActiveWorkspaceId)&&(identical(other.deletionPending, deletionPending) || other.deletionPending == deletionPending)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,uid,displayName,const DeepCollectionEquality().hash(avatar),birthYear,birthMonth,locale,inferencePreference,uiStyle,onboardingComplete,lastActiveWorkspaceId,deletionPending,schemaVersion,createdAt,updatedAt);
}



}





/// @nodoc
mixin _$ConsentRecord {

@JsonKey(includeToJson: false) String get id;@JsonKey(unknownEnumValue: ConsentType.unknown) ConsentType get type;/// The document version the user accepted, for example a terms version.
 String get version;@JsonKey(unknownEnumValue: GrantedBy.unknown) GrantedBy get grantedBy;@ServerTimestampConverter() DateTime? get grantedAt;@OptionalTimestampConverter() DateTime? get withdrawnAt;/// Parental consent only.
 String? get guardianName; String? get guardianEmail;

  /// Serializes this ConsentRecord to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsentRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentRecord&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.grantedBy, _this.grantedBy) || other.grantedBy == _this.grantedBy)&&(identical(other.grantedAt, _this.grantedAt) || other.grantedAt == _this.grantedAt)&&(identical(other.withdrawnAt, _this.withdrawnAt) || other.withdrawnAt == _this.withdrawnAt)&&(identical(other.guardianName, _this.guardianName) || other.guardianName == _this.guardianName)&&(identical(other.guardianEmail, _this.guardianEmail) || other.guardianEmail == _this.guardianEmail));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsentRecord;
  return Object.hash(runtimeType,_this.id,_this.type,_this.version,_this.grantedBy,_this.grantedAt,_this.withdrawnAt,_this.guardianName,_this.guardianEmail);
}



}





/// @nodoc
@JsonSerializable()

class _ConsentRecord implements ConsentRecord {
  const _ConsentRecord({@JsonKey(includeToJson: false) required this.id, @JsonKey(unknownEnumValue: ConsentType.unknown) required this.type, required this.version, @JsonKey(unknownEnumValue: GrantedBy.unknown) this.grantedBy = GrantedBy.self, @ServerTimestampConverter() this.grantedAt, @OptionalTimestampConverter() this.withdrawnAt, this.guardianName, this.guardianEmail});
  factory _ConsentRecord.fromJson(Map<String, dynamic> json) => _$ConsentRecordFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override@JsonKey(unknownEnumValue: ConsentType.unknown) final  ConsentType type;
/// The document version the user accepted, for example a terms version.
@override final  String version;
@override@JsonKey(unknownEnumValue: GrantedBy.unknown) final  GrantedBy grantedBy;
@override@ServerTimestampConverter() final  DateTime? grantedAt;
@override@OptionalTimestampConverter() final  DateTime? withdrawnAt;
/// Parental consent only.
@override final  String? guardianName;
@override final  String? guardianEmail;


@override
Map<String, dynamic> toJson() {
  return _$ConsentRecordToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentRecord&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.version, version) || other.version == version)&&(identical(other.grantedBy, grantedBy) || other.grantedBy == grantedBy)&&(identical(other.grantedAt, grantedAt) || other.grantedAt == grantedAt)&&(identical(other.withdrawnAt, withdrawnAt) || other.withdrawnAt == withdrawnAt)&&(identical(other.guardianName, guardianName) || other.guardianName == guardianName)&&(identical(other.guardianEmail, guardianEmail) || other.guardianEmail == guardianEmail));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,type,version,grantedBy,grantedAt,withdrawnAt,guardianName,guardianEmail);
}



}





/// @nodoc
mixin _$StudentMemory {

 String get text; int get schemaVersion;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this StudentMemory to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as StudentMemory;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StudentMemory&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as StudentMemory;
  return Object.hash(runtimeType,_this.text,_this.schemaVersion,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _StudentMemory implements StudentMemory {
  const _StudentMemory({required this.text, this.schemaVersion = 1, @ServerTimestampConverter() this.updatedAt});
  factory _StudentMemory.fromJson(Map<String, dynamic> json) => _$StudentMemoryFromJson(json);

@override final  String text;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$StudentMemoryToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StudentMemory&&(identical(other.text, text) || other.text == text)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,text,schemaVersion,updatedAt);
}



}





/// @nodoc
mixin _$Tombstone {

@JsonKey(includeToJson: false) String get id; String get collection; String get docId;@ServerTimestampConverter() DateTime? get updatedAt;@TimestampConverter() DateTime get purgeAt;

  /// Serializes this Tombstone to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Tombstone;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Tombstone&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.collection, _this.collection) || other.collection == _this.collection)&&(identical(other.docId, _this.docId) || other.docId == _this.docId)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.purgeAt, _this.purgeAt) || other.purgeAt == _this.purgeAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Tombstone;
  return Object.hash(runtimeType,_this.id,_this.collection,_this.docId,_this.updatedAt,_this.purgeAt);
}



}





/// @nodoc
@JsonSerializable()

class _Tombstone implements Tombstone {
  const _Tombstone({@JsonKey(includeToJson: false) required this.id, required this.collection, required this.docId, @ServerTimestampConverter() this.updatedAt, @TimestampConverter() required this.purgeAt});
  factory _Tombstone.fromJson(Map<String, dynamic> json) => _$TombstoneFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String collection;
@override final  String docId;
@override@ServerTimestampConverter() final  DateTime? updatedAt;
@override@TimestampConverter() final  DateTime purgeAt;


@override
Map<String, dynamic> toJson() {
  return _$TombstoneToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Tombstone&&(identical(other.id, id) || other.id == id)&&(identical(other.collection, collection) || other.collection == collection)&&(identical(other.docId, docId) || other.docId == docId)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.purgeAt, purgeAt) || other.purgeAt == purgeAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,collection,docId,updatedAt,purgeAt);
}



}




// dart format on
