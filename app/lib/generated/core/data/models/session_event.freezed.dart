// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/session_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$UploadInfo {

 String get name; String get mime; int get sizeBytes;

  /// Serializes this UploadInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as UploadInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UploadInfo&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.mime, _this.mime) || other.mime == _this.mime)&&(identical(other.sizeBytes, _this.sizeBytes) || other.sizeBytes == _this.sizeBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as UploadInfo;
  return Object.hash(runtimeType,_this.name,_this.mime,_this.sizeBytes);
}



}





/// @nodoc
@JsonSerializable()

class _UploadInfo implements UploadInfo {
  const _UploadInfo({required this.name, required this.mime, required this.sizeBytes});
  factory _UploadInfo.fromJson(Map<String, dynamic> json) => _$UploadInfoFromJson(json);

@override final  String name;
@override final  String mime;
@override final  int sizeBytes;


@override
Map<String, dynamic> toJson() {
  return _$UploadInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UploadInfo&&(identical(other.name, name) || other.name == name)&&(identical(other.mime, mime) || other.mime == mime)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,mime,sizeBytes);
}



}





/// @nodoc
mixin _$InterruptionContext {

 int get interruptedActionIndex; String get interruptedSpeechChunk; List<String> get completedActions; int get suspendedStepsRemaining;

  /// Serializes this InterruptionContext to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as InterruptionContext;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InterruptionContext&&(identical(other.interruptedActionIndex, _this.interruptedActionIndex) || other.interruptedActionIndex == _this.interruptedActionIndex)&&(identical(other.interruptedSpeechChunk, _this.interruptedSpeechChunk) || other.interruptedSpeechChunk == _this.interruptedSpeechChunk)&&const DeepCollectionEquality().equals(other.completedActions, _this.completedActions)&&(identical(other.suspendedStepsRemaining, _this.suspendedStepsRemaining) || other.suspendedStepsRemaining == _this.suspendedStepsRemaining));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as InterruptionContext;
  return Object.hash(runtimeType,_this.interruptedActionIndex,_this.interruptedSpeechChunk,const DeepCollectionEquality().hash(_this.completedActions),_this.suspendedStepsRemaining);
}



}





/// @nodoc
@JsonSerializable()

class _InterruptionContext implements InterruptionContext {
  const _InterruptionContext({required this.interruptedActionIndex, required this.interruptedSpeechChunk,  List<String> completedActions = const [], this.suspendedStepsRemaining = 0}): _completedActions = completedActions;
  factory _InterruptionContext.fromJson(Map<String, dynamic> json) => _$InterruptionContextFromJson(json);

@override final  int interruptedActionIndex;
@override final  String interruptedSpeechChunk;
 final  List<String> _completedActions;
@override@JsonKey() List<String> get completedActions {
  if (_completedActions is EqualUnmodifiableListView) return _completedActions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_completedActions);
}

@override@JsonKey() final  int suspendedStepsRemaining;


@override
Map<String, dynamic> toJson() {
  return _$InterruptionContextToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _InterruptionContext&&(identical(other.interruptedActionIndex, interruptedActionIndex) || other.interruptedActionIndex == interruptedActionIndex)&&(identical(other.interruptedSpeechChunk, interruptedSpeechChunk) || other.interruptedSpeechChunk == interruptedSpeechChunk)&&const DeepCollectionEquality().equals(other.completedActions, _completedActions)&&(identical(other.suspendedStepsRemaining, suspendedStepsRemaining) || other.suspendedStepsRemaining == suspendedStepsRemaining));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,interruptedActionIndex,interruptedSpeechChunk,const DeepCollectionEquality().hash(_completedActions),suspendedStepsRemaining);
}



}




EventPayload _$EventPayloadFromJson(
  Map<String, dynamic> json
) {
        switch (json['kind']) {
                  case 'student_turn':
          return StudentTurnPayload.fromJson(
            json
          );
                case 'tutor_reply':
          return TutorReplyPayload.fromJson(
            json
          );
                case 'speech':
          return SpeechPayload.fromJson(
            json
          );
                case 'board_ops':
          return BoardOpsPayload.fromJson(
            json
          );
                case 'observation':
          return ObservationPayload.fromJson(
            json
          );
                case 'system':
          return SystemPayload.fromJson(
            json
          );
                case 'turn_video':
          return TurnVideoPayload.fromJson(
            json
          );
                case 'board_checkpoint':
          return BoardCheckpointPayload.fromJson(
            json
          );
        
          default:
            return UnknownPayload.fromJson(
  json
);
        }
      
}

/// @nodoc
mixin _$EventPayload {



  /// Serializes this EventPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EventPayload);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;



}





/// @nodoc
@JsonSerializable()

class StudentTurnPayload extends EventPayload {
  const StudentTurnPayload({required this.durationMs, @JsonKey(unknownEnumValue: EncoderTier.unknown) this.tier = EncoderTier.t0, this.videoParts = 1, this.hasSpeech = true, this.boardRevision = 0, this.transcript, @JsonKey(unknownEnumValue: TranscriptStatus.unknown) this.transcriptStatus = TranscriptStatus.none,  List<UploadInfo> uploads = const [], this.interruptionContext,  String? $type}): _uploads = uploads,$type = $type ?? 'student_turn',super._();
  factory StudentTurnPayload.fromJson(Map<String, dynamic> json) => _$StudentTurnPayloadFromJson(json);

 final  int durationMs;
@JsonKey(unknownEnumValue: EncoderTier.unknown) final  EncoderTier tier;
@JsonKey() final  int videoParts;
@JsonKey() final  bool hasSpeech;
@JsonKey() final  int boardRevision;
 final  String? transcript;
@JsonKey(unknownEnumValue: TranscriptStatus.unknown) final  TranscriptStatus transcriptStatus;
 final  List<UploadInfo> _uploads;
@JsonKey() List<UploadInfo> get uploads {
  if (_uploads is EqualUnmodifiableListView) return _uploads;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_uploads);
}

 final  InterruptionContext? interruptionContext;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$StudentTurnPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StudentTurnPayload&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.videoParts, videoParts) || other.videoParts == videoParts)&&(identical(other.hasSpeech, hasSpeech) || other.hasSpeech == hasSpeech)&&(identical(other.boardRevision, boardRevision) || other.boardRevision == boardRevision)&&(identical(other.transcript, transcript) || other.transcript == transcript)&&(identical(other.transcriptStatus, transcriptStatus) || other.transcriptStatus == transcriptStatus)&&const DeepCollectionEquality().equals(other.uploads, _uploads)&&(identical(other.interruptionContext, interruptionContext) || other.interruptionContext == interruptionContext));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,durationMs,tier,videoParts,hasSpeech,boardRevision,transcript,transcriptStatus,const DeepCollectionEquality().hash(_uploads),interruptionContext);
}



}




/// @nodoc
@JsonSerializable()

class TutorReplyPayload extends EventPayload {
  const TutorReplyPayload({ List<Map<String, Object?>> items = const [], this.responseKind = '', this.model = '', this.latencyMs = 0,  String? $type}): _items = items,$type = $type ?? 'tutor_reply',super._();
  factory TutorReplyPayload.fromJson(Map<String, dynamic> json) => _$TutorReplyPayloadFromJson(json);

/// Ordered text and tool-call items; typed by the Tutor loop (task 21).
 final  List<Map<String, Object?>> _items;
/// Ordered text and tool-call items; typed by the Tutor loop (task 21).
@JsonKey() List<Map<String, Object?>> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@JsonKey() final  String responseKind;
@JsonKey() final  String model;
@JsonKey() final  int latencyMs;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$TutorReplyPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is TutorReplyPayload&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.responseKind, responseKind) || other.responseKind == responseKind)&&(identical(other.model, model) || other.model == model)&&(identical(other.latencyMs, latencyMs) || other.latencyMs == latencyMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),responseKind,model,latencyMs);
}



}




/// @nodoc
@JsonSerializable()

class SpeechPayload extends EventPayload {
  const SpeechPayload({required this.text, required this.startMs, required this.durationMs, this.actionIndex,  String? $type}): $type = $type ?? 'speech',super._();
  factory SpeechPayload.fromJson(Map<String, dynamic> json) => _$SpeechPayloadFromJson(json);

 final  String text;
 final  int startMs;
 final  int durationMs;
 final  int? actionIndex;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$SpeechPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SpeechPayload&&(identical(other.text, text) || other.text == text)&&(identical(other.startMs, startMs) || other.startMs == startMs)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.actionIndex, actionIndex) || other.actionIndex == actionIndex));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,text,startMs,durationMs,actionIndex);
}



}




/// @nodoc
@JsonSerializable()

class BoardOpsPayload extends EventPayload {
  const BoardOpsPayload({ List<Map<String, Object?>> ops = const [], required this.fromRevision, required this.toRevision,  String? $type}): _ops = ops,$type = $type ?? 'board_ops',super._();
  factory BoardOpsPayload.fromJson(Map<String, dynamic> json) => _$BoardOpsPayloadFromJson(json);

 final  List<Map<String, Object?>> _ops;
@JsonKey() List<Map<String, Object?>> get ops {
  if (_ops is EqualUnmodifiableListView) return _ops;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ops);
}

 final  int fromRevision;
 final  int toRevision;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$BoardOpsPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BoardOpsPayload&&const DeepCollectionEquality().equals(other.ops, _ops)&&(identical(other.fromRevision, fromRevision) || other.fromRevision == fromRevision)&&(identical(other.toRevision, toRevision) || other.toRevision == toRevision));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_ops),fromRevision,toRevision);
}



}




/// @nodoc
@JsonSerializable()

class ObservationPayload extends EventPayload {
  const ObservationPayload({this.before, required this.after,  String? $type}): $type = $type ?? 'observation',super._();
  factory ObservationPayload.fromJson(Map<String, dynamic> json) => _$ObservationPayloadFromJson(json);

 final  String? before;
 final  String after;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$ObservationPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ObservationPayload&&(identical(other.before, before) || other.before == before)&&(identical(other.after, after) || other.after == after));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,before,after);
}



}




/// @nodoc
@JsonSerializable()

class SystemPayload extends EventPayload {
  const SystemPayload({required this.code,  String? $type}): $type = $type ?? 'system',super._();
  factory SystemPayload.fromJson(Map<String, dynamic> json) => _$SystemPayloadFromJson(json);

 final  String code;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$SystemPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SystemPayload&&(identical(other.code, code) || other.code == code));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,code);
}



}




/// @nodoc
@JsonSerializable()

class TurnVideoPayload extends EventPayload {
  const TurnVideoPayload({required this.part, required this.parts, @BlobConverter() required this.video,  String? $type}): $type = $type ?? 'turn_video',super._();
  factory TurnVideoPayload.fromJson(Map<String, dynamic> json) => _$TurnVideoPayloadFromJson(json);

 final  int part;
 final  int parts;
@BlobConverter() final  Uint8List video;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$TurnVideoPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is TurnVideoPayload&&(identical(other.part, part) || other.part == part)&&(identical(other.parts, parts) || other.parts == parts)&&const DeepCollectionEquality().equals(other.video, video));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,part,parts,const DeepCollectionEquality().hash(video));
}



}




/// @nodoc
@JsonSerializable()

class BoardCheckpointPayload extends EventPayload {
  const BoardCheckpointPayload({required this.part, required this.parts, @BlobConverter() required this.data,  String? $type}): $type = $type ?? 'board_checkpoint',super._();
  factory BoardCheckpointPayload.fromJson(Map<String, dynamic> json) => _$BoardCheckpointPayloadFromJson(json);

 final  int part;
 final  int parts;
@BlobConverter() final  Uint8List data;

@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$BoardCheckpointPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BoardCheckpointPayload&&(identical(other.part, part) || other.part == part)&&(identical(other.parts, parts) || other.parts == parts)&&const DeepCollectionEquality().equals(other.data, data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,part,parts,const DeepCollectionEquality().hash(data));
}



}




/// @nodoc
@JsonSerializable()

class UnknownPayload extends EventPayload {
  const UnknownPayload({@JsonKey(readValue: _wholeMap) required  Map<String, Object?> raw,  String? $type}): _raw = raw,$type = $type ?? 'unknown',super._();
  factory UnknownPayload.fromJson(Map<String, dynamic> json) => _$UnknownPayloadFromJson(json);

 final  Map<String, Object?> _raw;
@JsonKey(readValue: _wholeMap) Map<String, Object?> get raw {
  if (_raw is EqualUnmodifiableMapView) return _raw;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_raw);
}


@JsonKey(name: 'kind')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$UnknownPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is UnknownPayload&&const DeepCollectionEquality().equals(other.raw, _raw));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_raw));
}



}




/// @nodoc
mixin _$SessionEvent {

/// The document id (see EventId).
 String get id; String get ownerId; String get deviceId; int get seq;/// Milliseconds since the session started.
 int get t; int get schema; DateTime? get createdAt; EventPayload get payload;



@override
bool operator ==(Object other) {
  final _this = this as SessionEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionEvent&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.deviceId, _this.deviceId) || other.deviceId == _this.deviceId)&&(identical(other.seq, _this.seq) || other.seq == _this.seq)&&(identical(other.t, _this.t) || other.t == _this.t)&&(identical(other.schema, _this.schema) || other.schema == _this.schema)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.payload, _this.payload) || other.payload == _this.payload));
}


@override
int get hashCode {
  final _this = this as SessionEvent;
  return Object.hash(runtimeType,_this.id,_this.ownerId,_this.deviceId,_this.seq,_this.t,_this.schema,_this.createdAt,_this.payload);
}



}





/// @nodoc


class _SessionEvent extends SessionEvent {
  const _SessionEvent({required this.id, required this.ownerId, required this.deviceId, required this.seq, required this.t, this.schema = 1, this.createdAt, required this.payload}): super._();
  

/// The document id (see EventId).
@override final  String id;
@override final  String ownerId;
@override final  String deviceId;
@override final  int seq;
/// Milliseconds since the session started.
@override final  int t;
@override@JsonKey() final  int schema;
@override final  DateTime? createdAt;
@override final  EventPayload payload;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SessionEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.deviceId, deviceId) || other.deviceId == deviceId)&&(identical(other.seq, seq) || other.seq == seq)&&(identical(other.t, t) || other.t == t)&&(identical(other.schema, schema) || other.schema == schema)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.payload, payload) || other.payload == payload));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,ownerId,deviceId,seq,t,schema,createdAt,payload);
}



}




// dart format on
