import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

/// Firestore [Timestamp] to UTC [DateTime]. For fields that always carry a value.
class TimestampConverter extends JsonConverter<DateTime, Object?> {
  const TimestampConverter();

  @override
  DateTime fromJson(Object? json) => switch (json) {
    Timestamp t => t.toDate().toUtc(),
    DateTime d => d.toUtc(),
    _ => throw FormatException('Expected a Timestamp, got ${json.runtimeType}'),
  };

  @override
  Object? toJson(DateTime object) => Timestamp.fromDate(object);
}

/// A field the server stamps. Null on the client means "not stamped yet":
/// - written as the server timestamp sentinel on create (the field is a `createdAt` or `updatedAt`),
/// - read back as null while the write is still pending, so the UI uses its local estimate.
///
/// Updates send only the changed fields (see the repositories), so the sentinel is never written over an
/// existing value by accident.
class ServerTimestampConverter extends JsonConverter<DateTime?, Object?> {
  const ServerTimestampConverter();

  @override
  DateTime? fromJson(Object? json) => switch (json) {
    null => null,
    Timestamp t => t.toDate().toUtc(),
    DateTime d => d.toUtc(),
    _ => throw FormatException('Expected a Timestamp, got ${json.runtimeType}'),
  };

  @override
  Object? toJson(DateTime? object) => object == null ? FieldValue.serverTimestamp() : Timestamp.fromDate(object);
}

/// Optional timestamp that is omitted when null (for example `withdrawnAt`).
class OptionalTimestampConverter extends JsonConverter<DateTime?, Object?> {
  const OptionalTimestampConverter();

  @override
  DateTime? fromJson(Object? json) => json == null ? null : const TimestampConverter().fromJson(json);

  @override
  Object? toJson(DateTime? object) => object == null ? null : Timestamp.fromDate(object);
}
