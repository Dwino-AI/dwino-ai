import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

/// Firestore [Blob] to [Uint8List]. Binary fields are never stored as base64 text.
class BlobConverter extends JsonConverter<Uint8List, Object?> {
  const BlobConverter();

  @override
  Uint8List fromJson(Object? json) => switch (json) {
    Blob b => b.bytes,
    Uint8List u => u,
    List<int> l => Uint8List.fromList(l),
    _ => throw FormatException('Expected a Blob, got ${json.runtimeType}'),
  };

  @override
  Object? toJson(Uint8List object) => Blob(object);
}

/// Optional binary field; omitted when null.
class OptionalBlobConverter extends JsonConverter<Uint8List?, Object?> {
  const OptionalBlobConverter();

  @override
  Uint8List? fromJson(Object? json) => json == null ? null : const BlobConverter().fromJson(json);

  @override
  Object? toJson(Uint8List? object) => object == null ? null : Blob(object);
}
