// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/data/models/credit_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Balance _$BalanceFromJson(Map<String, dynamic> json) => _Balance(
  availableMicro: (json['availableMicro'] as num).toInt(),
  lastEntryId: json['lastEntryId'] as String? ?? '',
  schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
  updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
);

Map<String, dynamic> _$BalanceToJson(_Balance instance) => <String, dynamic>{
  'availableMicro': instance.availableMicro,
  'lastEntryId': instance.lastEntryId,
  'schemaVersion': instance.schemaVersion,
  'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
};

_LimitsDocument _$LimitsDocumentFromJson(Map<String, dynamic> json) =>
    _LimitsDocument(
      maxEntryMicro: (json['maxEntryMicro'] as num).toInt(),
      dailyRequests: (json['dailyRequests'] as num).toInt(),
      dailySpendMicro: (json['dailySpendMicro'] as num).toInt(),
    );

Map<String, dynamic> _$LimitsDocumentToJson(_LimitsDocument instance) =>
    <String, dynamic>{
      'maxEntryMicro': instance.maxEntryMicro,
      'dailyRequests': instance.dailyRequests,
      'dailySpendMicro': instance.dailySpendMicro,
    };

_LedgerPart _$LedgerPartFromJson(Map<String, dynamic> json) => _LedgerPart(
  reason: $enumDecode(
    _$LedgerReasonEnumMap,
    json['reason'],
    unknownValue: LedgerReason.unknown,
  ),
  amountMicro: (json['amountMicro'] as num).toInt(),
  modelId: json['modelId'] as String?,
);

Map<String, dynamic> _$LedgerPartToJson(_LedgerPart instance) =>
    <String, dynamic>{
      'reason': _$LedgerReasonEnumMap[instance.reason]!,
      'amountMicro': instance.amountMicro,
      'modelId': ?instance.modelId,
    };

const _$LedgerReasonEnumMap = {
  LedgerReason.grantRequest: 'grant_request',
  LedgerReason.grantPurchase: 'grant_purchase',
  LedgerReason.grantTeacher: 'grant_teacher',
  LedgerReason.grantPromo: 'grant_promo',
  LedgerReason.grantAdjustment: 'grant_adjustment',
  LedgerReason.tutorTurn: 'tutor_turn',
  LedgerReason.transcription: 'transcription',
  LedgerReason.summary: 'summary',
  LedgerReason.tts: 'tts',
  LedgerReason.companionSummarize: 'companion_summarize',
  LedgerReason.companionTranslate: 'companion_translate',
  LedgerReason.companionQuiz: 'companion_quiz',
  LedgerReason.companionGame: 'companion_game',
  LedgerReason.release: 'release',
  LedgerReason.expiryCharge: 'expiry_charge',
  LedgerReason.lateAdjustment: 'late_adjustment',
  LedgerReason.unknown: 'unknown',
};

_LedgerEntry _$LedgerEntryFromJson(Map<String, dynamic> json) => _LedgerEntry(
  id: json['id'] as String,
  type: $enumDecode(
    _$LedgerEntryTypeEnumMap,
    json['type'],
    unknownValue: LedgerEntryType.unknown,
  ),
  amountMicro: (json['amountMicro'] as num).toInt(),
  balanceAfterMicro: (json['balanceAfterMicro'] as num).toInt(),
  reason: $enumDecode(
    _$LedgerReasonEnumMap,
    json['reason'],
    unknownValue: LedgerReason.unknown,
  ),
  requestId: json['requestId'] as String,
  actorId: json['actorId'] as String,
  modelId: json['modelId'] as String?,
  priceVersion: json['priceVersion'] as String?,
  usage: (json['usage'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(k, (e as num).toInt()),
  ),
  sessionId: json['sessionId'] as String?,
  relatedEntryId: json['relatedEntryId'] as String?,
  parts: (json['parts'] as List<dynamic>?)
      ?.map((e) => LedgerPart.fromJson(e as Map<String, dynamic>))
      .toList(),
  shortfallMicro: (json['shortfallMicro'] as num?)?.toInt(),
  createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$LedgerEntryToJson(_LedgerEntry instance) =>
    <String, dynamic>{
      'type': _$LedgerEntryTypeEnumMap[instance.type]!,
      'amountMicro': instance.amountMicro,
      'balanceAfterMicro': instance.balanceAfterMicro,
      'reason': _$LedgerReasonEnumMap[instance.reason]!,
      'requestId': instance.requestId,
      'actorId': instance.actorId,
      'modelId': ?instance.modelId,
      'priceVersion': ?instance.priceVersion,
      'usage': ?instance.usage,
      'sessionId': ?instance.sessionId,
      'relatedEntryId': ?instance.relatedEntryId,
      'parts': ?instance.parts?.map((e) => e.toJson()).toList(),
      'shortfallMicro': ?instance.shortfallMicro,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
    };

const _$LedgerEntryTypeEnumMap = {
  LedgerEntryType.grant: 'grant',
  LedgerEntryType.hold: 'hold',
  LedgerEntryType.settle: 'settle',
  LedgerEntryType.release: 'release',
  LedgerEntryType.expiry: 'expiry',
  LedgerEntryType.lateAdjustment: 'late_adjustment',
  LedgerEntryType.unknown: 'unknown',
};

_DailyUsage _$DailyUsageFromJson(Map<String, dynamic> json) => _DailyUsage(
  id: json['id'] as String,
  uid: json['uid'] as String,
  day: (json['day'] as num).toInt(),
  requests: (json['requests'] as num).toInt(),
  spentMicro: (json['spentMicro'] as num).toInt(),
  expireAt: const TimestampConverter().fromJson(json['expireAt']),
);

Map<String, dynamic> _$DailyUsageToJson(_DailyUsage instance) =>
    <String, dynamic>{
      'uid': instance.uid,
      'day': instance.day,
      'requests': instance.requests,
      'spentMicro': instance.spentMicro,
      'expireAt': ?const TimestampConverter().toJson(instance.expireAt),
    };

_CreditRequest _$CreditRequestFromJson(Map<String, dynamic> json) =>
    _CreditRequest(
      id: json['id'] as String,
      workspaceId: json['workspaceId'] as String,
      requesterId: json['requesterId'] as String,
      purpose: json['purpose'] as String,
      organization: json['organization'] as String?,
      status:
          $enumDecodeNullable(
            _$CreditRequestStatusEnumMap,
            json['status'],
            unknownValue: CreditRequestStatus.unknown,
          ) ??
          CreditRequestStatus.pending,
      attempt: (json['attempt'] as num?)?.toInt() ?? 1,
      decisionNote: json['decisionNote'] as String?,
      grantedMicro: (json['grantedMicro'] as num?)?.toInt(),
      decidedAt: const OptionalTimestampConverter().fromJson(json['decidedAt']),
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      createdAt: const ServerTimestampConverter().fromJson(json['createdAt']),
      updatedAt: const ServerTimestampConverter().fromJson(json['updatedAt']),
    );

Map<String, dynamic> _$CreditRequestToJson(_CreditRequest instance) =>
    <String, dynamic>{
      'workspaceId': instance.workspaceId,
      'requesterId': instance.requesterId,
      'purpose': instance.purpose,
      'organization': ?instance.organization,
      'status': _$CreditRequestStatusEnumMap[instance.status]!,
      'attempt': instance.attempt,
      'schemaVersion': instance.schemaVersion,
      'createdAt': ?const ServerTimestampConverter().toJson(instance.createdAt),
      'updatedAt': ?const ServerTimestampConverter().toJson(instance.updatedAt),
    };

const _$CreditRequestStatusEnumMap = {
  CreditRequestStatus.pending: 'pending',
  CreditRequestStatus.approved: 'approved',
  CreditRequestStatus.rejected: 'rejected',
  CreditRequestStatus.unknown: 'unknown',
};
