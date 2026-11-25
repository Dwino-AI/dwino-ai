// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/user_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UserProfile _$UserProfileFromJson(Map<String, dynamic> json) => _UserProfile(
  uid: json['uid'] as String,
  displayName: json['displayName'] as String,
  avatar: const OptionalBlobConverter().fromJson(json['avatar']),
  birthYear: (json['birthYear'] as num?)?.toInt(),
  birthMonth: (json['birthMonth'] as num?)?.toInt(),
  locale: json['locale'] as String?,
  inferencePreference:
      $enumDecodeNullable(
        _$InferencePreferenceEnumMap,
        json['inferencePreference'],
        unknownValue: InferencePreference.unknown,
      ) ??
      InferencePreference.cloudOnly,
  themePreference:
      $enumDecodeNullable(
        _$ThemePreferenceEnumMap,
        json['themePreference'],
        unknownValue: ThemePreference.unknown,
      ) ??
      ThemePreference.system,
  onboardingComplete: json['onboardingComplete'] as bool? ?? false,
  lastActiveWorkspaceId: json['lastActiveWorkspaceId'] as String?,
  deletionPending: json['deletionPending'] as bool?,
  schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
  createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
  updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
);

Map<String, dynamic> _$UserProfileToJson(_UserProfile instance) =>
    <String, dynamic>{
      'uid': instance.uid,
      'displayName': instance.displayName,
      'avatar': ?const OptionalBlobConverter().toJson(instance.avatar),
      'birthYear': ?instance.birthYear,
      'birthMonth': ?instance.birthMonth,
      'locale': ?instance.locale,
      'inferencePreference':
          _$InferencePreferenceEnumMap[instance.inferencePreference]!,
      'themePreference': _$ThemePreferenceEnumMap[instance.themePreference]!,
      'onboardingComplete': instance.onboardingComplete,
      'lastActiveWorkspaceId': ?instance.lastActiveWorkspaceId,
      'deletionPending': ?instance.deletionPending,
      'schemaVersion': instance.schemaVersion,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };

const _$InferencePreferenceEnumMap = {
  InferencePreference.cloudOnly: 'cloud_only',
  InferencePreference.onDeviceWithCloudFallback:
      'on_device_with_cloud_fallback',
  InferencePreference.unknown: 'unknown',
};

const _$ThemePreferenceEnumMap = {
  ThemePreference.system: 'system',
  ThemePreference.light: 'light',
  ThemePreference.dark: 'dark',
  ThemePreference.unknown: 'unknown',
};

_ConsentRecord _$ConsentRecordFromJson(Map<String, dynamic> json) =>
    _ConsentRecord(
      id: json['id'] as String,
      type: $enumDecode(
        _$ConsentTypeEnumMap,
        json['type'],
        unknownValue: ConsentType.unknown,
      ),
      version: json['version'] as String,
      grantedBy:
          $enumDecodeNullable(
            _$GrantedByEnumMap,
            json['grantedBy'],
            unknownValue: GrantedBy.unknown,
          ) ??
          GrantedBy.self,
      grantedAt: const ServerTimestampConverter().fromJson(json['grantedAt']),
      withdrawnAt: const OptionalTimestampConverter().fromJson(
        json['withdrawnAt'],
      ),
      guardianName: json['guardianName'] as String?,
      guardianEmail: json['guardianEmail'] as String?,
    );

Map<String, dynamic> _$ConsentRecordToJson(_ConsentRecord instance) =>
    <String, dynamic>{
      'type': _$ConsentTypeEnumMap[instance.type]!,
      'version': instance.version,
      'grantedBy': _$GrantedByEnumMap[instance.grantedBy]!,
      'grantedAt': ?const ServerTimestampConverter().toJson(instance.grantedAt),
      'withdrawnAt': ?const OptionalTimestampConverter().toJson(
        instance.withdrawnAt,
      ),
      'guardianName': ?instance.guardianName,
      'guardianEmail': ?instance.guardianEmail,
    };

const _$ConsentTypeEnumMap = {
  ConsentType.terms: 'terms',
  ConsentType.privacy: 'privacy',
  ConsentType.parental: 'parental',
  ConsentType.analytics: 'analytics',
  ConsentType.crashReports: 'crash_reports',
  ConsentType.unknown: 'unknown',
};

const _$GrantedByEnumMap = {
  GrantedBy.self: 'self',
  GrantedBy.parent: 'parent',
  GrantedBy.unknown: 'unknown',
};

_StudentMemory _$StudentMemoryFromJson(Map<String, dynamic> json) =>
    _StudentMemory(
      text: json['text'] as String,
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
    );

Map<String, dynamic> _$StudentMemoryToJson(_StudentMemory instance) =>
    <String, dynamic>{
      'text': instance.text,
      'schemaVersion': instance.schemaVersion,
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };

_Tombstone _$TombstoneFromJson(Map<String, dynamic> json) => _Tombstone(
  id: json['id'] as String,
  collection: json['collection'] as String,
  docId: json['docId'] as String,
  updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
  purgeAt: const TimestampConverter().fromJson(json['purgeAt']),
);

Map<String, dynamic> _$TombstoneToJson(_Tombstone instance) =>
    <String, dynamic>{
      'collection': instance.collection,
      'docId': instance.docId,
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
      'purgeAt': ?const TimestampConverter().toJson(instance.purgeAt),
    };
