import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Converts a Firestore value into plain JSON: timestamps become ISO 8601 strings, bytes become base64, references
/// become their path. Maps and lists convert recursively. Used by the data export so the archive is machine readable.
Object? exportValue(Object? value) => switch (value) {
  null || bool() || num() || String() => value,
  Timestamp() => value.toDate().toUtc().toIso8601String(),
  DateTime() => value.toUtc().toIso8601String(),
  Blob() => base64Encode(value.bytes),
  Uint8List() => base64Encode(value),
  GeoPoint() => {'latitude': value.latitude, 'longitude': value.longitude},
  DocumentReference() => value.path,
  Map() => {for (final e in value.entries) e.key.toString(): exportValue(e.value)},
  Iterable() => [for (final v in value) exportValue(v)],
  _ => value.toString(),
};

/// A document as an export record: its data plus its id.
Map<String, Object?> exportDocument(String id, Map<String, Object?>? data) => {
  'id': id,
  ...(exportValue(data ?? const <String, Object?>{}) as Map<String, Object?>),
};

String encodeJson(Object? value) => const JsonEncoder.withIndent(' ').convert(value);
