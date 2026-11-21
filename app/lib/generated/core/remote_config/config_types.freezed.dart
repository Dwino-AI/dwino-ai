// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../core/remote_config/config_types.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ModelEntry {

 String get modelId; bool get enabled; int get maxOutputTokens; int get timeoutMs; ModelRole? get fallbackRole; Set<Modality> get inputModalities; bool get streaming;



@override
bool operator ==(Object other) {
  final _this = this as ModelEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModelEntry&&(identical(other.modelId, _this.modelId) || other.modelId == _this.modelId)&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&(identical(other.maxOutputTokens, _this.maxOutputTokens) || other.maxOutputTokens == _this.maxOutputTokens)&&(identical(other.timeoutMs, _this.timeoutMs) || other.timeoutMs == _this.timeoutMs)&&(identical(other.fallbackRole, _this.fallbackRole) || other.fallbackRole == _this.fallbackRole)&&const DeepCollectionEquality().equals(other.inputModalities, _this.inputModalities)&&(identical(other.streaming, _this.streaming) || other.streaming == _this.streaming));
}


@override
int get hashCode {
  final _this = this as ModelEntry;
  return Object.hash(runtimeType,_this.modelId,_this.enabled,_this.maxOutputTokens,_this.timeoutMs,_this.fallbackRole,const DeepCollectionEquality().hash(_this.inputModalities),_this.streaming);
}



}





/// @nodoc


class _ModelEntry implements ModelEntry {
  const _ModelEntry({required this.modelId, required this.enabled, required this.maxOutputTokens, required this.timeoutMs, this.fallbackRole, required  Set<Modality> inputModalities, required this.streaming}): _inputModalities = inputModalities;
  

@override final  String modelId;
@override final  bool enabled;
@override final  int maxOutputTokens;
@override final  int timeoutMs;
@override final  ModelRole? fallbackRole;
 final  Set<Modality> _inputModalities;
@override Set<Modality> get inputModalities {
  if (_inputModalities is EqualUnmodifiableSetView) return _inputModalities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_inputModalities);
}

@override final  bool streaming;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModelEntry&&(identical(other.modelId, modelId) || other.modelId == modelId)&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.maxOutputTokens, maxOutputTokens) || other.maxOutputTokens == maxOutputTokens)&&(identical(other.timeoutMs, timeoutMs) || other.timeoutMs == timeoutMs)&&(identical(other.fallbackRole, fallbackRole) || other.fallbackRole == fallbackRole)&&const DeepCollectionEquality().equals(other.inputModalities, _inputModalities)&&(identical(other.streaming, streaming) || other.streaming == streaming));
}


@override
int get hashCode {
    return Object.hash(runtimeType,modelId,enabled,maxOutputTokens,timeoutMs,fallbackRole,const DeepCollectionEquality().hash(_inputModalities),streaming);
}



}




/// @nodoc
mixin _$ModelsConfig {

 Map<ModelRole, ModelEntry> get roles;



@override
bool operator ==(Object other) {
  final _this = this as ModelsConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModelsConfig&&const DeepCollectionEquality().equals(other.roles, _this.roles));
}


@override
int get hashCode {
  final _this = this as ModelsConfig;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.roles));
}



}





/// @nodoc


class _ModelsConfig implements ModelsConfig {
  const _ModelsConfig({required  Map<ModelRole, ModelEntry> roles}): _roles = roles;
  

 final  Map<ModelRole, ModelEntry> _roles;
@override Map<ModelRole, ModelEntry> get roles {
  if (_roles is EqualUnmodifiableMapView) return _roles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_roles);
}





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModelsConfig&&const DeepCollectionEquality().equals(other.roles, _roles));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_roles));
}



}




/// @nodoc
mixin _$Rate {

 PriceUnit get unit; int get microCredits;



@override
bool operator ==(Object other) {
  final _this = this as Rate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Rate&&(identical(other.unit, _this.unit) || other.unit == _this.unit)&&(identical(other.microCredits, _this.microCredits) || other.microCredits == _this.microCredits));
}


@override
int get hashCode {
  final _this = this as Rate;
  return Object.hash(runtimeType,_this.unit,_this.microCredits);
}



}





/// @nodoc


class _Rate implements Rate {
  const _Rate({required this.unit, required this.microCredits});
  

@override final  PriceUnit unit;
@override final  int microCredits;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Rate&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.microCredits, microCredits) || other.microCredits == microCredits));
}


@override
int get hashCode {
    return Object.hash(runtimeType,unit,microCredits);
}



}




/// @nodoc
mixin _$ModelPrice {

 String get priceVersion; DateTime get effectiveFrom; Map<RateKind, Rate> get rates;



@override
bool operator ==(Object other) {
  final _this = this as ModelPrice;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModelPrice&&(identical(other.priceVersion, _this.priceVersion) || other.priceVersion == _this.priceVersion)&&(identical(other.effectiveFrom, _this.effectiveFrom) || other.effectiveFrom == _this.effectiveFrom)&&const DeepCollectionEquality().equals(other.rates, _this.rates));
}


@override
int get hashCode {
  final _this = this as ModelPrice;
  return Object.hash(runtimeType,_this.priceVersion,_this.effectiveFrom,const DeepCollectionEquality().hash(_this.rates));
}



}





/// @nodoc


class _ModelPrice implements ModelPrice {
  const _ModelPrice({required this.priceVersion, required this.effectiveFrom, required  Map<RateKind, Rate> rates}): _rates = rates;
  

@override final  String priceVersion;
@override final  DateTime effectiveFrom;
 final  Map<RateKind, Rate> _rates;
@override Map<RateKind, Rate> get rates {
  if (_rates is EqualUnmodifiableMapView) return _rates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_rates);
}





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModelPrice&&(identical(other.priceVersion, priceVersion) || other.priceVersion == priceVersion)&&(identical(other.effectiveFrom, effectiveFrom) || other.effectiveFrom == effectiveFrom)&&const DeepCollectionEquality().equals(other.rates, _rates));
}


@override
int get hashCode {
    return Object.hash(runtimeType,priceVersion,effectiveFrom,const DeepCollectionEquality().hash(_rates));
}



}




/// @nodoc
mixin _$TokenRatios {

 double get videoTokensPerSecond; double get audioTokensPerSecond; double get imageTokensPerTile; double get charactersPerToken;



@override
bool operator ==(Object other) {
  final _this = this as TokenRatios;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TokenRatios&&(identical(other.videoTokensPerSecond, _this.videoTokensPerSecond) || other.videoTokensPerSecond == _this.videoTokensPerSecond)&&(identical(other.audioTokensPerSecond, _this.audioTokensPerSecond) || other.audioTokensPerSecond == _this.audioTokensPerSecond)&&(identical(other.imageTokensPerTile, _this.imageTokensPerTile) || other.imageTokensPerTile == _this.imageTokensPerTile)&&(identical(other.charactersPerToken, _this.charactersPerToken) || other.charactersPerToken == _this.charactersPerToken));
}


@override
int get hashCode {
  final _this = this as TokenRatios;
  return Object.hash(runtimeType,_this.videoTokensPerSecond,_this.audioTokensPerSecond,_this.imageTokensPerTile,_this.charactersPerToken);
}



}





/// @nodoc


class _TokenRatios implements TokenRatios {
  const _TokenRatios({required this.videoTokensPerSecond, required this.audioTokensPerSecond, required this.imageTokensPerTile, required this.charactersPerToken});
  

@override final  double videoTokensPerSecond;
@override final  double audioTokensPerSecond;
@override final  double imageTokensPerTile;
@override final  double charactersPerToken;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TokenRatios&&(identical(other.videoTokensPerSecond, videoTokensPerSecond) || other.videoTokensPerSecond == videoTokensPerSecond)&&(identical(other.audioTokensPerSecond, audioTokensPerSecond) || other.audioTokensPerSecond == audioTokensPerSecond)&&(identical(other.imageTokensPerTile, imageTokensPerTile) || other.imageTokensPerTile == imageTokensPerTile)&&(identical(other.charactersPerToken, charactersPerToken) || other.charactersPerToken == charactersPerToken));
}


@override
int get hashCode {
    return Object.hash(runtimeType,videoTokensPerSecond,audioTokensPerSecond,imageTokensPerTile,charactersPerToken);
}



}




/// @nodoc
mixin _$PricingConfig {

 Map<String, ModelPrice> get models; TokenRatios get tokenRatios;



@override
bool operator ==(Object other) {
  final _this = this as PricingConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PricingConfig&&const DeepCollectionEquality().equals(other.models, _this.models)&&(identical(other.tokenRatios, _this.tokenRatios) || other.tokenRatios == _this.tokenRatios));
}


@override
int get hashCode {
  final _this = this as PricingConfig;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.models),_this.tokenRatios);
}



}





/// @nodoc


class _PricingConfig implements PricingConfig {
  const _PricingConfig({required  Map<String, ModelPrice> models, required this.tokenRatios}): _models = models;
  

 final  Map<String, ModelPrice> _models;
@override Map<String, ModelPrice> get models {
  if (_models is EqualUnmodifiableMapView) return _models;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_models);
}

@override final  TokenRatios tokenRatios;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PricingConfig&&const DeepCollectionEquality().equals(other.models, _models)&&(identical(other.tokenRatios, tokenRatios) || other.tokenRatios == tokenRatios));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_models),tokenRatios);
}



}




/// @nodoc
mixin _$CreditsConfig {

 int get initialGrantMicro; int get lowBalanceMicro; int get reservationTtlSeconds; int get reservationMarginPct; int get maxReservationMicro; int get overrunCapPct; int get unreportedChargePct; int get confirmCostThresholdMicro; int get teacherShardCount; int get lateAdjustmentWindowHours;/// Alert when debited credits divided by model usage falls below this ratio.
 double get anomalyRatioMin;



@override
bool operator ==(Object other) {
  final _this = this as CreditsConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreditsConfig&&(identical(other.initialGrantMicro, _this.initialGrantMicro) || other.initialGrantMicro == _this.initialGrantMicro)&&(identical(other.lowBalanceMicro, _this.lowBalanceMicro) || other.lowBalanceMicro == _this.lowBalanceMicro)&&(identical(other.reservationTtlSeconds, _this.reservationTtlSeconds) || other.reservationTtlSeconds == _this.reservationTtlSeconds)&&(identical(other.reservationMarginPct, _this.reservationMarginPct) || other.reservationMarginPct == _this.reservationMarginPct)&&(identical(other.maxReservationMicro, _this.maxReservationMicro) || other.maxReservationMicro == _this.maxReservationMicro)&&(identical(other.overrunCapPct, _this.overrunCapPct) || other.overrunCapPct == _this.overrunCapPct)&&(identical(other.unreportedChargePct, _this.unreportedChargePct) || other.unreportedChargePct == _this.unreportedChargePct)&&(identical(other.confirmCostThresholdMicro, _this.confirmCostThresholdMicro) || other.confirmCostThresholdMicro == _this.confirmCostThresholdMicro)&&(identical(other.teacherShardCount, _this.teacherShardCount) || other.teacherShardCount == _this.teacherShardCount)&&(identical(other.lateAdjustmentWindowHours, _this.lateAdjustmentWindowHours) || other.lateAdjustmentWindowHours == _this.lateAdjustmentWindowHours)&&(identical(other.anomalyRatioMin, _this.anomalyRatioMin) || other.anomalyRatioMin == _this.anomalyRatioMin));
}


@override
int get hashCode {
  final _this = this as CreditsConfig;
  return Object.hash(runtimeType,_this.initialGrantMicro,_this.lowBalanceMicro,_this.reservationTtlSeconds,_this.reservationMarginPct,_this.maxReservationMicro,_this.overrunCapPct,_this.unreportedChargePct,_this.confirmCostThresholdMicro,_this.teacherShardCount,_this.lateAdjustmentWindowHours,_this.anomalyRatioMin);
}



}





/// @nodoc


class _CreditsConfig implements CreditsConfig {
  const _CreditsConfig({required this.initialGrantMicro, required this.lowBalanceMicro, required this.reservationTtlSeconds, required this.reservationMarginPct, required this.maxReservationMicro, required this.overrunCapPct, required this.unreportedChargePct, required this.confirmCostThresholdMicro, required this.teacherShardCount, required this.lateAdjustmentWindowHours, required this.anomalyRatioMin});
  

@override final  int initialGrantMicro;
@override final  int lowBalanceMicro;
@override final  int reservationTtlSeconds;
@override final  int reservationMarginPct;
@override final  int maxReservationMicro;
@override final  int overrunCapPct;
@override final  int unreportedChargePct;
@override final  int confirmCostThresholdMicro;
@override final  int teacherShardCount;
@override final  int lateAdjustmentWindowHours;
/// Alert when debited credits divided by model usage falls below this ratio.
@override final  double anomalyRatioMin;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreditsConfig&&(identical(other.initialGrantMicro, initialGrantMicro) || other.initialGrantMicro == initialGrantMicro)&&(identical(other.lowBalanceMicro, lowBalanceMicro) || other.lowBalanceMicro == lowBalanceMicro)&&(identical(other.reservationTtlSeconds, reservationTtlSeconds) || other.reservationTtlSeconds == reservationTtlSeconds)&&(identical(other.reservationMarginPct, reservationMarginPct) || other.reservationMarginPct == reservationMarginPct)&&(identical(other.maxReservationMicro, maxReservationMicro) || other.maxReservationMicro == maxReservationMicro)&&(identical(other.overrunCapPct, overrunCapPct) || other.overrunCapPct == overrunCapPct)&&(identical(other.unreportedChargePct, unreportedChargePct) || other.unreportedChargePct == unreportedChargePct)&&(identical(other.confirmCostThresholdMicro, confirmCostThresholdMicro) || other.confirmCostThresholdMicro == confirmCostThresholdMicro)&&(identical(other.teacherShardCount, teacherShardCount) || other.teacherShardCount == teacherShardCount)&&(identical(other.lateAdjustmentWindowHours, lateAdjustmentWindowHours) || other.lateAdjustmentWindowHours == lateAdjustmentWindowHours)&&(identical(other.anomalyRatioMin, anomalyRatioMin) || other.anomalyRatioMin == anomalyRatioMin));
}


@override
int get hashCode {
    return Object.hash(runtimeType,initialGrantMicro,lowBalanceMicro,reservationTtlSeconds,reservationMarginPct,maxReservationMicro,overrunCapPct,unreportedChargePct,confirmCostThresholdMicro,teacherShardCount,lateAdjustmentWindowHours,anomalyRatioMin);
}



}




/// @nodoc
mixin _$LimitsConfig {

 int get dailyRequestsPerUser; int get dailyRequestsPerWorkspace; int get reservationsPerMinute; int get uploadMaxBytes; int get turnVideoMaxBytes; int get turnMaxSeconds; int get companionResultMaxBytes;



@override
bool operator ==(Object other) {
  final _this = this as LimitsConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LimitsConfig&&(identical(other.dailyRequestsPerUser, _this.dailyRequestsPerUser) || other.dailyRequestsPerUser == _this.dailyRequestsPerUser)&&(identical(other.dailyRequestsPerWorkspace, _this.dailyRequestsPerWorkspace) || other.dailyRequestsPerWorkspace == _this.dailyRequestsPerWorkspace)&&(identical(other.reservationsPerMinute, _this.reservationsPerMinute) || other.reservationsPerMinute == _this.reservationsPerMinute)&&(identical(other.uploadMaxBytes, _this.uploadMaxBytes) || other.uploadMaxBytes == _this.uploadMaxBytes)&&(identical(other.turnVideoMaxBytes, _this.turnVideoMaxBytes) || other.turnVideoMaxBytes == _this.turnVideoMaxBytes)&&(identical(other.turnMaxSeconds, _this.turnMaxSeconds) || other.turnMaxSeconds == _this.turnMaxSeconds)&&(identical(other.companionResultMaxBytes, _this.companionResultMaxBytes) || other.companionResultMaxBytes == _this.companionResultMaxBytes));
}


@override
int get hashCode {
  final _this = this as LimitsConfig;
  return Object.hash(runtimeType,_this.dailyRequestsPerUser,_this.dailyRequestsPerWorkspace,_this.reservationsPerMinute,_this.uploadMaxBytes,_this.turnVideoMaxBytes,_this.turnMaxSeconds,_this.companionResultMaxBytes);
}



}





/// @nodoc


class _LimitsConfig implements LimitsConfig {
  const _LimitsConfig({required this.dailyRequestsPerUser, required this.dailyRequestsPerWorkspace, required this.reservationsPerMinute, required this.uploadMaxBytes, required this.turnVideoMaxBytes, required this.turnMaxSeconds, required this.companionResultMaxBytes});
  

@override final  int dailyRequestsPerUser;
@override final  int dailyRequestsPerWorkspace;
@override final  int reservationsPerMinute;
@override final  int uploadMaxBytes;
@override final  int turnVideoMaxBytes;
@override final  int turnMaxSeconds;
@override final  int companionResultMaxBytes;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LimitsConfig&&(identical(other.dailyRequestsPerUser, dailyRequestsPerUser) || other.dailyRequestsPerUser == dailyRequestsPerUser)&&(identical(other.dailyRequestsPerWorkspace, dailyRequestsPerWorkspace) || other.dailyRequestsPerWorkspace == dailyRequestsPerWorkspace)&&(identical(other.reservationsPerMinute, reservationsPerMinute) || other.reservationsPerMinute == reservationsPerMinute)&&(identical(other.uploadMaxBytes, uploadMaxBytes) || other.uploadMaxBytes == uploadMaxBytes)&&(identical(other.turnVideoMaxBytes, turnVideoMaxBytes) || other.turnVideoMaxBytes == turnVideoMaxBytes)&&(identical(other.turnMaxSeconds, turnMaxSeconds) || other.turnMaxSeconds == turnMaxSeconds)&&(identical(other.companionResultMaxBytes, companionResultMaxBytes) || other.companionResultMaxBytes == companionResultMaxBytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,dailyRequestsPerUser,dailyRequestsPerWorkspace,reservationsPerMinute,uploadMaxBytes,turnVideoMaxBytes,turnMaxSeconds,companionResultMaxBytes);
}



}




/// @nodoc
mixin _$VadThresholds {

 double get threshold; int get minSpeechMs; int get minSilenceMs;



@override
bool operator ==(Object other) {
  final _this = this as VadThresholds;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VadThresholds&&(identical(other.threshold, _this.threshold) || other.threshold == _this.threshold)&&(identical(other.minSpeechMs, _this.minSpeechMs) || other.minSpeechMs == _this.minSpeechMs)&&(identical(other.minSilenceMs, _this.minSilenceMs) || other.minSilenceMs == _this.minSilenceMs));
}


@override
int get hashCode {
  final _this = this as VadThresholds;
  return Object.hash(runtimeType,_this.threshold,_this.minSpeechMs,_this.minSilenceMs);
}



}





/// @nodoc


class _VadThresholds implements VadThresholds {
  const _VadThresholds({required this.threshold, required this.minSpeechMs, required this.minSilenceMs});
  

@override final  double threshold;
@override final  int minSpeechMs;
@override final  int minSilenceMs;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VadThresholds&&(identical(other.threshold, threshold) || other.threshold == threshold)&&(identical(other.minSpeechMs, minSpeechMs) || other.minSpeechMs == minSpeechMs)&&(identical(other.minSilenceMs, minSilenceMs) || other.minSilenceMs == minSilenceMs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,threshold,minSpeechMs,minSilenceMs);
}



}




/// @nodoc
mixin _$TurnDetectorThresholds {

 double get threshold; int get unfinishedTimeoutMs;/// Silence timeout that ends a turn when the Turn_Detector is unavailable.
 int get fallbackSilenceMs;



@override
bool operator ==(Object other) {
  final _this = this as TurnDetectorThresholds;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TurnDetectorThresholds&&(identical(other.threshold, _this.threshold) || other.threshold == _this.threshold)&&(identical(other.unfinishedTimeoutMs, _this.unfinishedTimeoutMs) || other.unfinishedTimeoutMs == _this.unfinishedTimeoutMs)&&(identical(other.fallbackSilenceMs, _this.fallbackSilenceMs) || other.fallbackSilenceMs == _this.fallbackSilenceMs));
}


@override
int get hashCode {
  final _this = this as TurnDetectorThresholds;
  return Object.hash(runtimeType,_this.threshold,_this.unfinishedTimeoutMs,_this.fallbackSilenceMs);
}



}





/// @nodoc


class _TurnDetectorThresholds implements TurnDetectorThresholds {
  const _TurnDetectorThresholds({required this.threshold, required this.unfinishedTimeoutMs, required this.fallbackSilenceMs});
  

@override final  double threshold;
@override final  int unfinishedTimeoutMs;
/// Silence timeout that ends a turn when the Turn_Detector is unavailable.
@override final  int fallbackSilenceMs;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TurnDetectorThresholds&&(identical(other.threshold, threshold) || other.threshold == threshold)&&(identical(other.unfinishedTimeoutMs, unfinishedTimeoutMs) || other.unfinishedTimeoutMs == unfinishedTimeoutMs)&&(identical(other.fallbackSilenceMs, fallbackSilenceMs) || other.fallbackSilenceMs == fallbackSilenceMs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,threshold,unfinishedTimeoutMs,fallbackSilenceMs);
}



}




/// @nodoc
mixin _$SelfTestThresholds {

 double get silenceRmsFloor; double get speechSilenceSeparation; double get durationRatioMin; double get durationRatioMax;



@override
bool operator ==(Object other) {
  final _this = this as SelfTestThresholds;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfTestThresholds&&(identical(other.silenceRmsFloor, _this.silenceRmsFloor) || other.silenceRmsFloor == _this.silenceRmsFloor)&&(identical(other.speechSilenceSeparation, _this.speechSilenceSeparation) || other.speechSilenceSeparation == _this.speechSilenceSeparation)&&(identical(other.durationRatioMin, _this.durationRatioMin) || other.durationRatioMin == _this.durationRatioMin)&&(identical(other.durationRatioMax, _this.durationRatioMax) || other.durationRatioMax == _this.durationRatioMax));
}


@override
int get hashCode {
  final _this = this as SelfTestThresholds;
  return Object.hash(runtimeType,_this.silenceRmsFloor,_this.speechSilenceSeparation,_this.durationRatioMin,_this.durationRatioMax);
}



}





/// @nodoc


class _SelfTestThresholds implements SelfTestThresholds {
  const _SelfTestThresholds({required this.silenceRmsFloor, required this.speechSilenceSeparation, required this.durationRatioMin, required this.durationRatioMax});
  

@override final  double silenceRmsFloor;
@override final  double speechSilenceSeparation;
@override final  double durationRatioMin;
@override final  double durationRatioMax;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfTestThresholds&&(identical(other.silenceRmsFloor, silenceRmsFloor) || other.silenceRmsFloor == silenceRmsFloor)&&(identical(other.speechSilenceSeparation, speechSilenceSeparation) || other.speechSilenceSeparation == speechSilenceSeparation)&&(identical(other.durationRatioMin, durationRatioMin) || other.durationRatioMin == durationRatioMin)&&(identical(other.durationRatioMax, durationRatioMax) || other.durationRatioMax == durationRatioMax));
}


@override
int get hashCode {
    return Object.hash(runtimeType,silenceRmsFloor,speechSilenceSeparation,durationRatioMin,durationRatioMax);
}



}




/// @nodoc
mixin _$GameScores {

 int get flagFalse; int get flagFalseWithReason; int get confirmTrue; int get wrongJudgement; int get wrongAnswerToTutor; int get correctAnswerToTutor;



@override
bool operator ==(Object other) {
  final _this = this as GameScores;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GameScores&&(identical(other.flagFalse, _this.flagFalse) || other.flagFalse == _this.flagFalse)&&(identical(other.flagFalseWithReason, _this.flagFalseWithReason) || other.flagFalseWithReason == _this.flagFalseWithReason)&&(identical(other.confirmTrue, _this.confirmTrue) || other.confirmTrue == _this.confirmTrue)&&(identical(other.wrongJudgement, _this.wrongJudgement) || other.wrongJudgement == _this.wrongJudgement)&&(identical(other.wrongAnswerToTutor, _this.wrongAnswerToTutor) || other.wrongAnswerToTutor == _this.wrongAnswerToTutor)&&(identical(other.correctAnswerToTutor, _this.correctAnswerToTutor) || other.correctAnswerToTutor == _this.correctAnswerToTutor));
}


@override
int get hashCode {
  final _this = this as GameScores;
  return Object.hash(runtimeType,_this.flagFalse,_this.flagFalseWithReason,_this.confirmTrue,_this.wrongJudgement,_this.wrongAnswerToTutor,_this.correctAnswerToTutor);
}



}





/// @nodoc


class _GameScores implements GameScores {
  const _GameScores({required this.flagFalse, required this.flagFalseWithReason, required this.confirmTrue, required this.wrongJudgement, required this.wrongAnswerToTutor, required this.correctAnswerToTutor});
  

@override final  int flagFalse;
@override final  int flagFalseWithReason;
@override final  int confirmTrue;
@override final  int wrongJudgement;
@override final  int wrongAnswerToTutor;
@override final  int correctAnswerToTutor;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GameScores&&(identical(other.flagFalse, flagFalse) || other.flagFalse == flagFalse)&&(identical(other.flagFalseWithReason, flagFalseWithReason) || other.flagFalseWithReason == flagFalseWithReason)&&(identical(other.confirmTrue, confirmTrue) || other.confirmTrue == confirmTrue)&&(identical(other.wrongJudgement, wrongJudgement) || other.wrongJudgement == wrongJudgement)&&(identical(other.wrongAnswerToTutor, wrongAnswerToTutor) || other.wrongAnswerToTutor == wrongAnswerToTutor)&&(identical(other.correctAnswerToTutor, correctAnswerToTutor) || other.correctAnswerToTutor == correctAnswerToTutor));
}


@override
int get hashCode {
    return Object.hash(runtimeType,flagFalse,flagFalseWithReason,confirmTrue,wrongJudgement,wrongAnswerToTutor,correctAnswerToTutor);
}



}




/// @nodoc
mixin _$ThresholdsConfig {

/// Size of the video window and the point after which older turns are transcribed.
 int get transcriptionThreshold; VadThresholds get vad; TurnDetectorThresholds get turnDetector; SelfTestThresholds get selfTest; GameScores get game;



@override
bool operator ==(Object other) {
  final _this = this as ThresholdsConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ThresholdsConfig&&(identical(other.transcriptionThreshold, _this.transcriptionThreshold) || other.transcriptionThreshold == _this.transcriptionThreshold)&&(identical(other.vad, _this.vad) || other.vad == _this.vad)&&(identical(other.turnDetector, _this.turnDetector) || other.turnDetector == _this.turnDetector)&&(identical(other.selfTest, _this.selfTest) || other.selfTest == _this.selfTest)&&(identical(other.game, _this.game) || other.game == _this.game));
}


@override
int get hashCode {
  final _this = this as ThresholdsConfig;
  return Object.hash(runtimeType,_this.transcriptionThreshold,_this.vad,_this.turnDetector,_this.selfTest,_this.game);
}



}





/// @nodoc


class _ThresholdsConfig implements ThresholdsConfig {
  const _ThresholdsConfig({required this.transcriptionThreshold, required this.vad, required this.turnDetector, required this.selfTest, required this.game});
  

/// Size of the video window and the point after which older turns are transcribed.
@override final  int transcriptionThreshold;
@override final  VadThresholds vad;
@override final  TurnDetectorThresholds turnDetector;
@override final  SelfTestThresholds selfTest;
@override final  GameScores game;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ThresholdsConfig&&(identical(other.transcriptionThreshold, transcriptionThreshold) || other.transcriptionThreshold == transcriptionThreshold)&&(identical(other.vad, vad) || other.vad == vad)&&(identical(other.turnDetector, turnDetector) || other.turnDetector == turnDetector)&&(identical(other.selfTest, selfTest) || other.selfTest == selfTest)&&(identical(other.game, game) || other.game == game));
}


@override
int get hashCode {
    return Object.hash(runtimeType,transcriptionThreshold,vad,turnDetector,selfTest,game);
}



}




/// @nodoc
mixin _$FlagsConfig {

 Map<Flag, bool> get values;



@override
bool operator ==(Object other) {
  final _this = this as FlagsConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlagsConfig&&const DeepCollectionEquality().equals(other.values, _this.values));
}


@override
int get hashCode {
  final _this = this as FlagsConfig;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.values));
}



}





/// @nodoc


class _FlagsConfig extends FlagsConfig {
  const _FlagsConfig({required  Map<Flag, bool> values}): _values = values,super._();
  

 final  Map<Flag, bool> _values;
@override Map<Flag, bool> get values {
  if (_values is EqualUnmodifiableMapView) return _values;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_values);
}





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlagsConfig&&const DeepCollectionEquality().equals(other.values, _values));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_values));
}



}




/// @nodoc
mixin _$VersionRequirement {

 String get minVersion; String get recommendedVersion;



@override
bool operator ==(Object other) {
  final _this = this as VersionRequirement;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VersionRequirement&&(identical(other.minVersion, _this.minVersion) || other.minVersion == _this.minVersion)&&(identical(other.recommendedVersion, _this.recommendedVersion) || other.recommendedVersion == _this.recommendedVersion));
}


@override
int get hashCode {
  final _this = this as VersionRequirement;
  return Object.hash(runtimeType,_this.minVersion,_this.recommendedVersion);
}



}





/// @nodoc


class _VersionRequirement implements VersionRequirement {
  const _VersionRequirement({required this.minVersion, required this.recommendedVersion});
  

@override final  String minVersion;
@override final  String recommendedVersion;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VersionRequirement&&(identical(other.minVersion, minVersion) || other.minVersion == minVersion)&&(identical(other.recommendedVersion, recommendedVersion) || other.recommendedVersion == recommendedVersion));
}


@override
int get hashCode {
    return Object.hash(runtimeType,minVersion,recommendedVersion);
}



}




/// @nodoc
mixin _$ModelPackFile {

 String get id; String get url; String get sha256; int get sizeBytes; bool get required;



@override
bool operator ==(Object other) {
  final _this = this as ModelPackFile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModelPackFile&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.sha256, _this.sha256) || other.sha256 == _this.sha256)&&(identical(other.sizeBytes, _this.sizeBytes) || other.sizeBytes == _this.sizeBytes)&&(identical(other.required, _this.required) || other.required == _this.required));
}


@override
int get hashCode {
  final _this = this as ModelPackFile;
  return Object.hash(runtimeType,_this.id,_this.url,_this.sha256,_this.sizeBytes,_this.required);
}



}





/// @nodoc


class _ModelPackFile implements ModelPackFile {
  const _ModelPackFile({required this.id, required this.url, required this.sha256, required this.sizeBytes, required this.required});
  

@override final  String id;
@override final  String url;
@override final  String sha256;
@override final  int sizeBytes;
@override final  bool required;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModelPackFile&&(identical(other.id, id) || other.id == id)&&(identical(other.url, url) || other.url == url)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.required, required) || other.required == required));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,url,sha256,sizeBytes,required);
}



}




/// @nodoc
mixin _$AppSection {

 Map<AppPlatform, VersionRequirement> get versions; int get minSchemaVersion; String get maintenanceMessageKey; List<ModelPackFile> get modelPack;



@override
bool operator ==(Object other) {
  final _this = this as AppSection;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppSection&&const DeepCollectionEquality().equals(other.versions, _this.versions)&&(identical(other.minSchemaVersion, _this.minSchemaVersion) || other.minSchemaVersion == _this.minSchemaVersion)&&(identical(other.maintenanceMessageKey, _this.maintenanceMessageKey) || other.maintenanceMessageKey == _this.maintenanceMessageKey)&&const DeepCollectionEquality().equals(other.modelPack, _this.modelPack));
}


@override
int get hashCode {
  final _this = this as AppSection;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.versions),_this.minSchemaVersion,_this.maintenanceMessageKey,const DeepCollectionEquality().hash(_this.modelPack));
}



}





/// @nodoc


class _AppSection implements AppSection {
  const _AppSection({required  Map<AppPlatform, VersionRequirement> versions, required this.minSchemaVersion, required this.maintenanceMessageKey, required  List<ModelPackFile> modelPack}): _versions = versions,_modelPack = modelPack;
  

 final  Map<AppPlatform, VersionRequirement> _versions;
@override Map<AppPlatform, VersionRequirement> get versions {
  if (_versions is EqualUnmodifiableMapView) return _versions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_versions);
}

@override final  int minSchemaVersion;
@override final  String maintenanceMessageKey;
 final  List<ModelPackFile> _modelPack;
@override List<ModelPackFile> get modelPack {
  if (_modelPack is EqualUnmodifiableListView) return _modelPack;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_modelPack);
}





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppSection&&const DeepCollectionEquality().equals(other.versions, _versions)&&(identical(other.minSchemaVersion, minSchemaVersion) || other.minSchemaVersion == minSchemaVersion)&&(identical(other.maintenanceMessageKey, maintenanceMessageKey) || other.maintenanceMessageKey == maintenanceMessageKey)&&const DeepCollectionEquality().equals(other.modelPack, _modelPack));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_versions),minSchemaVersion,maintenanceMessageKey,const DeepCollectionEquality().hash(_modelPack));
}



}




/// @nodoc
mixin _$ConsentConfig {

 int get minimumAge; int get consentAge; String get termsVersion; String get privacyVersion;



@override
bool operator ==(Object other) {
  final _this = this as ConsentConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentConfig&&(identical(other.minimumAge, _this.minimumAge) || other.minimumAge == _this.minimumAge)&&(identical(other.consentAge, _this.consentAge) || other.consentAge == _this.consentAge)&&(identical(other.termsVersion, _this.termsVersion) || other.termsVersion == _this.termsVersion)&&(identical(other.privacyVersion, _this.privacyVersion) || other.privacyVersion == _this.privacyVersion));
}


@override
int get hashCode {
  final _this = this as ConsentConfig;
  return Object.hash(runtimeType,_this.minimumAge,_this.consentAge,_this.termsVersion,_this.privacyVersion);
}



}





/// @nodoc


class _ConsentConfig implements ConsentConfig {
  const _ConsentConfig({required this.minimumAge, required this.consentAge, required this.termsVersion, required this.privacyVersion});
  

@override final  int minimumAge;
@override final  int consentAge;
@override final  String termsVersion;
@override final  String privacyVersion;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentConfig&&(identical(other.minimumAge, minimumAge) || other.minimumAge == minimumAge)&&(identical(other.consentAge, consentAge) || other.consentAge == consentAge)&&(identical(other.termsVersion, termsVersion) || other.termsVersion == termsVersion)&&(identical(other.privacyVersion, privacyVersion) || other.privacyVersion == privacyVersion));
}


@override
int get hashCode {
    return Object.hash(runtimeType,minimumAge,consentAge,termsVersion,privacyVersion);
}



}




/// @nodoc
mixin _$BrowserSupportConfig {

 Map<String, String> get minVersions;



@override
bool operator ==(Object other) {
  final _this = this as BrowserSupportConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BrowserSupportConfig&&const DeepCollectionEquality().equals(other.minVersions, _this.minVersions));
}


@override
int get hashCode {
  final _this = this as BrowserSupportConfig;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.minVersions));
}



}





/// @nodoc


class _BrowserSupportConfig implements BrowserSupportConfig {
  const _BrowserSupportConfig({required  Map<String, String> minVersions}): _minVersions = minVersions;
  

 final  Map<String, String> _minVersions;
@override Map<String, String> get minVersions {
  if (_minVersions is EqualUnmodifiableMapView) return _minVersions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_minVersions);
}





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BrowserSupportConfig&&const DeepCollectionEquality().equals(other.minVersions, _minVersions));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_minVersions));
}



}




// dart format on
