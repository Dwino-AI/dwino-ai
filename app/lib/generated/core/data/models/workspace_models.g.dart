// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/workspace_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Workspace _$WorkspaceFromJson(Map<String, dynamic> json) => _Workspace(
  id: json['id'] as String,
  type: $enumDecode(
    _$WorkspaceTypeEnumMap,
    json['type'],
    unknownValue: WorkspaceType.unknown,
  ),
  ownerId: json['ownerId'] as String,
  name: json['name'] as String,
  status:
      $enumDecodeNullable(
        _$WorkspaceStatusEnumMap,
        json['status'],
        unknownValue: WorkspaceStatus.unknown,
      ) ??
      WorkspaceStatus.active,
  shardCount: (json['shardCount'] as num?)?.toInt() ?? 1,
  schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
  createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
  updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
);

Map<String, dynamic> _$WorkspaceToJson(_Workspace instance) =>
    <String, dynamic>{
      'type': _$WorkspaceTypeEnumMap[instance.type]!,
      'ownerId': instance.ownerId,
      'name': instance.name,
      'status': _$WorkspaceStatusEnumMap[instance.status]!,
      'shardCount': instance.shardCount,
      'schemaVersion': instance.schemaVersion,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };

const _$WorkspaceTypeEnumMap = {
  WorkspaceType.personal: 'personal',
  WorkspaceType.teacher: 'teacher',
  WorkspaceType.unknown: 'unknown',
};

const _$WorkspaceStatusEnumMap = {
  WorkspaceStatus.active: 'active',
  WorkspaceStatus.suspended: 'suspended',
  WorkspaceStatus.deleting: 'deleting',
  WorkspaceStatus.unknown: 'unknown',
};

_Membership _$MembershipFromJson(Map<String, dynamic> json) => _Membership(
  id: json['id'] as String,
  workspaceId: json['workspaceId'] as String,
  userId: json['userId'] as String,
  role: $enumDecode(
    _$MembershipRoleEnumMap,
    json['role'],
    unknownValue: MembershipRole.unknown,
  ),
  status:
      $enumDecodeNullable(
        _$MembershipStatusEnumMap,
        json['status'],
        unknownValue: MembershipStatus.unknown,
      ) ??
      MembershipStatus.active,
  joinedAt: const ServerTimestampConverter().fromJson(json['joinedAt']),
);

Map<String, dynamic> _$MembershipToJson(_Membership instance) =>
    <String, dynamic>{
      'workspaceId': instance.workspaceId,
      'userId': instance.userId,
      'role': _$MembershipRoleEnumMap[instance.role]!,
      'status': _$MembershipStatusEnumMap[instance.status]!,
      'joinedAt': ?const ServerTimestampConverter().toJson(instance.joinedAt),
    };

const _$MembershipRoleEnumMap = {
  MembershipRole.owner: 'owner',
  MembershipRole.student: 'student',
  MembershipRole.unknown: 'unknown',
};

const _$MembershipStatusEnumMap = {
  MembershipStatus.active: 'active',
  MembershipStatus.removed: 'removed',
  MembershipStatus.unknown: 'unknown',
};
