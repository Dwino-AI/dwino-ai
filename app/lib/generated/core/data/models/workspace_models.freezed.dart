// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/workspace_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Workspace {

@JsonKey(includeToJson: false) String get id;@JsonKey(unknownEnumValue: WorkspaceType.unknown) WorkspaceType get type; String get ownerId; String get name;@JsonKey(unknownEnumValue: WorkspaceStatus.unknown) WorkspaceStatus get status; int get shardCount; int get schemaVersion;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this Workspace to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Workspace;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Workspace&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.shardCount, _this.shardCount) || other.shardCount == _this.shardCount)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Workspace;
  return Object.hash(runtimeType,_this.id,_this.type,_this.ownerId,_this.name,_this.status,_this.shardCount,_this.schemaVersion,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _Workspace implements Workspace {
  const _Workspace({@JsonKey(includeToJson: false) required this.id, @JsonKey(unknownEnumValue: WorkspaceType.unknown) required this.type, required this.ownerId, required this.name, @JsonKey(unknownEnumValue: WorkspaceStatus.unknown) this.status = WorkspaceStatus.active, this.shardCount = 1, this.schemaVersion = 1, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt});
  factory _Workspace.fromJson(Map<String, dynamic> json) => _$WorkspaceFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override@JsonKey(unknownEnumValue: WorkspaceType.unknown) final  WorkspaceType type;
@override final  String ownerId;
@override final  String name;
@override@JsonKey(unknownEnumValue: WorkspaceStatus.unknown) final  WorkspaceStatus status;
@override@JsonKey() final  int shardCount;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$WorkspaceToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Workspace&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.name, name) || other.name == name)&&(identical(other.status, status) || other.status == status)&&(identical(other.shardCount, shardCount) || other.shardCount == shardCount)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,type,ownerId,name,status,shardCount,schemaVersion,createdAt,updatedAt);
}



}





/// @nodoc
mixin _$Membership {

@JsonKey(includeToJson: false) String get id; String get workspaceId; String get userId;@JsonKey(unknownEnumValue: MembershipRole.unknown) MembershipRole get role;@JsonKey(unknownEnumValue: MembershipStatus.unknown) MembershipStatus get status;@ServerTimestampConverter() DateTime? get joinedAt;

  /// Serializes this Membership to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Membership;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Membership&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.workspaceId, _this.workspaceId) || other.workspaceId == _this.workspaceId)&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.joinedAt, _this.joinedAt) || other.joinedAt == _this.joinedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Membership;
  return Object.hash(runtimeType,_this.id,_this.workspaceId,_this.userId,_this.role,_this.status,_this.joinedAt);
}



}





/// @nodoc
@JsonSerializable()

class _Membership implements Membership {
  const _Membership({@JsonKey(includeToJson: false) required this.id, required this.workspaceId, required this.userId, @JsonKey(unknownEnumValue: MembershipRole.unknown) required this.role, @JsonKey(unknownEnumValue: MembershipStatus.unknown) this.status = MembershipStatus.active, @ServerTimestampConverter() this.joinedAt});
  factory _Membership.fromJson(Map<String, dynamic> json) => _$MembershipFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String workspaceId;
@override final  String userId;
@override@JsonKey(unknownEnumValue: MembershipRole.unknown) final  MembershipRole role;
@override@JsonKey(unknownEnumValue: MembershipStatus.unknown) final  MembershipStatus status;
@override@ServerTimestampConverter() final  DateTime? joinedAt;


@override
Map<String, dynamic> toJson() {
  return _$MembershipToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Membership&&(identical(other.id, id) || other.id == id)&&(identical(other.workspaceId, workspaceId) || other.workspaceId == workspaceId)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.role, role) || other.role == role)&&(identical(other.status, status) || other.status == status)&&(identical(other.joinedAt, joinedAt) || other.joinedAt == joinedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,workspaceId,userId,role,status,joinedAt);
}



}




// dart format on
