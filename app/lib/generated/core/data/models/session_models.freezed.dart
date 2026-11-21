// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/session_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Lease {

 String get deviceId;@TimestampConverter() DateTime get expiresAt;

  /// Serializes this Lease to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Lease;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Lease&&(identical(other.deviceId, _this.deviceId) || other.deviceId == _this.deviceId)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Lease;
  return Object.hash(runtimeType,_this.deviceId,_this.expiresAt);
}



}





/// @nodoc
@JsonSerializable()

class _Lease extends Lease {
  const _Lease({required this.deviceId, @TimestampConverter() required this.expiresAt}): super._();
  factory _Lease.fromJson(Map<String, dynamic> json) => _$LeaseFromJson(json);

@override final  String deviceId;
@override@TimestampConverter() final  DateTime expiresAt;


@override
Map<String, dynamic> toJson() {
  return _$LeaseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Lease&&(identical(other.deviceId, deviceId) || other.deviceId == deviceId)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,deviceId,expiresAt);
}



}





/// @nodoc
mixin _$TutorSession {

@JsonKey(includeToJson: false) String get id; String get workspaceId; String get ownerId; String? get assignmentId; String get title;/// At most two paragraphs and 1 200 characters.
 String get observation;/// Resolved model identifier per Model_Role, fixed when the session starts.
 Map<String, String> get models;/// Model_Role to the fallback model that served it (written by the fallback event).
 Map<String, String> get fallbacks; String get configVersion; int get lastSeq; int get checkpointSeq; Lease? get lease; bool get hasSummary;@OptionalBlobConverter() Uint8List? get thumbnail; int get schemaVersion;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this TutorSession to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TutorSession;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TutorSession&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.workspaceId, _this.workspaceId) || other.workspaceId == _this.workspaceId)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.assignmentId, _this.assignmentId) || other.assignmentId == _this.assignmentId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.observation, _this.observation) || other.observation == _this.observation)&&const DeepCollectionEquality().equals(other.models, _this.models)&&const DeepCollectionEquality().equals(other.fallbacks, _this.fallbacks)&&(identical(other.configVersion, _this.configVersion) || other.configVersion == _this.configVersion)&&(identical(other.lastSeq, _this.lastSeq) || other.lastSeq == _this.lastSeq)&&(identical(other.checkpointSeq, _this.checkpointSeq) || other.checkpointSeq == _this.checkpointSeq)&&(identical(other.lease, _this.lease) || other.lease == _this.lease)&&(identical(other.hasSummary, _this.hasSummary) || other.hasSummary == _this.hasSummary)&&const DeepCollectionEquality().equals(other.thumbnail, _this.thumbnail)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TutorSession;
  return Object.hash(runtimeType,_this.id,_this.workspaceId,_this.ownerId,_this.assignmentId,_this.title,_this.observation,const DeepCollectionEquality().hash(_this.models),const DeepCollectionEquality().hash(_this.fallbacks),_this.configVersion,_this.lastSeq,_this.checkpointSeq,_this.lease,_this.hasSummary,const DeepCollectionEquality().hash(_this.thumbnail),_this.schemaVersion,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _TutorSession implements TutorSession {
  const _TutorSession({@JsonKey(includeToJson: false) required this.id, required this.workspaceId, required this.ownerId, this.assignmentId, required this.title, this.observation = '',  Map<String, String> models = const {},  Map<String, String> fallbacks = const {}, this.configVersion = '', this.lastSeq = 0, this.checkpointSeq = 0, this.lease, this.hasSummary = false, @OptionalBlobConverter() this.thumbnail, this.schemaVersion = 1, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt}): _models = models,_fallbacks = fallbacks;
  factory _TutorSession.fromJson(Map<String, dynamic> json) => _$TutorSessionFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String workspaceId;
@override final  String ownerId;
@override final  String? assignmentId;
@override final  String title;
/// At most two paragraphs and 1 200 characters.
@override@JsonKey() final  String observation;
/// Resolved model identifier per Model_Role, fixed when the session starts.
 final  Map<String, String> _models;
/// Resolved model identifier per Model_Role, fixed when the session starts.
@override@JsonKey() Map<String, String> get models {
  if (_models is EqualUnmodifiableMapView) return _models;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_models);
}

/// Model_Role to the fallback model that served it (written by the fallback event).
 final  Map<String, String> _fallbacks;
/// Model_Role to the fallback model that served it (written by the fallback event).
@override@JsonKey() Map<String, String> get fallbacks {
  if (_fallbacks is EqualUnmodifiableMapView) return _fallbacks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fallbacks);
}

@override@JsonKey() final  String configVersion;
@override@JsonKey() final  int lastSeq;
@override@JsonKey() final  int checkpointSeq;
@override final  Lease? lease;
@override@JsonKey() final  bool hasSummary;
@override@OptionalBlobConverter() final  Uint8List? thumbnail;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$TutorSessionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TutorSession&&(identical(other.id, id) || other.id == id)&&(identical(other.workspaceId, workspaceId) || other.workspaceId == workspaceId)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.assignmentId, assignmentId) || other.assignmentId == assignmentId)&&(identical(other.title, title) || other.title == title)&&(identical(other.observation, observation) || other.observation == observation)&&const DeepCollectionEquality().equals(other.models, _models)&&const DeepCollectionEquality().equals(other.fallbacks, _fallbacks)&&(identical(other.configVersion, configVersion) || other.configVersion == configVersion)&&(identical(other.lastSeq, lastSeq) || other.lastSeq == lastSeq)&&(identical(other.checkpointSeq, checkpointSeq) || other.checkpointSeq == checkpointSeq)&&(identical(other.lease, lease) || other.lease == lease)&&(identical(other.hasSummary, hasSummary) || other.hasSummary == hasSummary)&&const DeepCollectionEquality().equals(other.thumbnail, thumbnail)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,workspaceId,ownerId,assignmentId,title,observation,const DeepCollectionEquality().hash(_models),const DeepCollectionEquality().hash(_fallbacks),configVersion,lastSeq,checkpointSeq,lease,hasSummary,const DeepCollectionEquality().hash(thumbnail),schemaVersion,createdAt,updatedAt);
}



}




// dart format on
