import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/core/data/models/workspace_models.freezed.dart';
part '../../../generated/core/data/models/workspace_models.g.dart';

/// `workspaces/{wid}`. The Personal_Workspace id is `p-{uid}`.
@freezed
abstract class Workspace with _$Workspace {
  const factory Workspace({
    @JsonKey(includeToJson: false) required String id,
    @JsonKey(unknownEnumValue: WorkspaceType.unknown) required WorkspaceType type,
    required String ownerId,
    required String name,
    @JsonKey(unknownEnumValue: WorkspaceStatus.unknown) @Default(WorkspaceStatus.active) WorkspaceStatus status,
    @Default(1) int shardCount,
    @Default(1) int schemaVersion,
    @ServerTimestampConverter() DateTime? createdAt,
    @ServerTimestampConverter() DateTime? updatedAt,
  }) = _Workspace;

  factory Workspace.fromJson(Map<String, Object?> json) => _$WorkspaceFromJson(json);

  static String personalId(String uid) => 'p-$uid';
}

/// `workspaces/{wid}/members/{uid}`. Read with a collection-group query by `userId`.
@freezed
abstract class Membership with _$Membership {
  const factory Membership({
    @JsonKey(includeToJson: false) required String id,
    required String workspaceId,
    required String userId,
    @JsonKey(unknownEnumValue: MembershipRole.unknown) required MembershipRole role,
    @JsonKey(unknownEnumValue: MembershipStatus.unknown) @Default(MembershipStatus.active) MembershipStatus status,
    @ServerTimestampConverter() DateTime? joinedAt,
  }) = _Membership;

  factory Membership.fromJson(Map<String, Object?> json) => _$MembershipFromJson(json);
}
