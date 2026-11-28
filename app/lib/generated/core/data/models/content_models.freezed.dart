// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../../../../core/data/models/content_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CompanionResult {

@JsonKey(includeToJson: false) String get id; String get workspaceId;@JsonKey(unknownEnumValue: CompanionTool.unknown) CompanionTool get tool;/// A short description of the input (never the full text).
 String get input;/// The result, as JSON text.
 String get output;@JsonKey(unknownEnumValue: ProducedBy.unknown) ProducedBy get producedBy; String? get modelId; int? get score; int get schemaVersion;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this CompanionResult to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CompanionResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CompanionResult&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.workspaceId, _this.workspaceId) || other.workspaceId == _this.workspaceId)&&(identical(other.tool, _this.tool) || other.tool == _this.tool)&&(identical(other.input, _this.input) || other.input == _this.input)&&(identical(other.output, _this.output) || other.output == _this.output)&&(identical(other.producedBy, _this.producedBy) || other.producedBy == _this.producedBy)&&(identical(other.modelId, _this.modelId) || other.modelId == _this.modelId)&&(identical(other.score, _this.score) || other.score == _this.score)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CompanionResult;
  return Object.hash(runtimeType,_this.id,_this.workspaceId,_this.tool,_this.input,_this.output,_this.producedBy,_this.modelId,_this.score,_this.schemaVersion,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _CompanionResult implements CompanionResult {
  const _CompanionResult({@JsonKey(includeToJson: false) required this.id, required this.workspaceId, @JsonKey(unknownEnumValue: CompanionTool.unknown) required this.tool, this.input = '', required this.output, @JsonKey(unknownEnumValue: ProducedBy.unknown) required this.producedBy, this.modelId, this.score, this.schemaVersion = 1, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt});
  factory _CompanionResult.fromJson(Map<String, dynamic> json) => _$CompanionResultFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String workspaceId;
@override@JsonKey(unknownEnumValue: CompanionTool.unknown) final  CompanionTool tool;
/// A short description of the input (never the full text).
@override@JsonKey() final  String input;
/// The result, as JSON text.
@override final  String output;
@override@JsonKey(unknownEnumValue: ProducedBy.unknown) final  ProducedBy producedBy;
@override final  String? modelId;
@override final  int? score;
@override@JsonKey() final  int schemaVersion;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$CompanionResultToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CompanionResult&&(identical(other.id, id) || other.id == id)&&(identical(other.workspaceId, workspaceId) || other.workspaceId == workspaceId)&&(identical(other.tool, tool) || other.tool == tool)&&(identical(other.input, input) || other.input == input)&&(identical(other.output, output) || other.output == output)&&(identical(other.producedBy, producedBy) || other.producedBy == producedBy)&&(identical(other.modelId, modelId) || other.modelId == modelId)&&(identical(other.score, score) || other.score == score)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,workspaceId,tool,input,output,producedBy,modelId,score,schemaVersion,createdAt,updatedAt);
}



}





/// @nodoc
mixin _$SessionSummary {

/// The session id, which is also the document id.
@JsonKey(includeToJson: false) String get id; String get ownerId; String get workspaceId; String get text; List<String> get highlights;/// Sequence number of the last session event this summary covers. Null for a summary written before it existed.
 int? get sourceSeq; String get createdBy;@ServerTimestampConverter() DateTime? get createdAt;@ServerTimestampConverter() DateTime? get updatedAt;

  /// Serializes this SessionSummary to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SessionSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.workspaceId, _this.workspaceId) || other.workspaceId == _this.workspaceId)&&(identical(other.text, _this.text) || other.text == _this.text)&&const DeepCollectionEquality().equals(other.highlights, _this.highlights)&&(identical(other.sourceSeq, _this.sourceSeq) || other.sourceSeq == _this.sourceSeq)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SessionSummary;
  return Object.hash(runtimeType,_this.id,_this.ownerId,_this.workspaceId,_this.text,const DeepCollectionEquality().hash(_this.highlights),_this.sourceSeq,_this.createdBy,_this.createdAt,_this.updatedAt);
}



}





/// @nodoc
@JsonSerializable()

class _SessionSummary implements SessionSummary {
  const _SessionSummary({@JsonKey(includeToJson: false) required this.id, required this.ownerId, required this.workspaceId, required this.text,  List<String> highlights = const [], this.sourceSeq, required this.createdBy, @ServerTimestampConverter() this.createdAt, @ServerTimestampConverter() this.updatedAt}): _highlights = highlights;
  factory _SessionSummary.fromJson(Map<String, dynamic> json) => _$SessionSummaryFromJson(json);

/// The session id, which is also the document id.
@override@JsonKey(includeToJson: false) final  String id;
@override final  String ownerId;
@override final  String workspaceId;
@override final  String text;
 final  List<String> _highlights;
@override@JsonKey() List<String> get highlights {
  if (_highlights is EqualUnmodifiableListView) return _highlights;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_highlights);
}

/// Sequence number of the last session event this summary covers. Null for a summary written before it existed.
@override final  int? sourceSeq;
@override final  String createdBy;
@override@ServerTimestampConverter() final  DateTime? createdAt;
@override@ServerTimestampConverter() final  DateTime? updatedAt;


@override
Map<String, dynamic> toJson() {
  return _$SessionSummaryToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SessionSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.workspaceId, workspaceId) || other.workspaceId == workspaceId)&&(identical(other.text, text) || other.text == text)&&const DeepCollectionEquality().equals(other.highlights, _highlights)&&(identical(other.sourceSeq, sourceSeq) || other.sourceSeq == sourceSeq)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,ownerId,workspaceId,text,const DeepCollectionEquality().hash(_highlights),sourceSeq,createdBy,createdAt,updatedAt);
}



}




// dart format on
