import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/constants.dart';

/// Estimated stored size of a Firestore document (field names, values and a fixed document overhead), following
/// the sizing rules of the Firestore documentation closely enough to catch an oversized write before the server
/// does.
int estimateDocumentSize(Map<String, Object?> data) => 32 + _mapSize(data);

int _mapSize(Map<String, Object?> map) {
  var size = 0;
  map.forEach((key, value) {
    size += key.length + 1 + _valueSize(value);
  });
  return size;
}

int _valueSize(Object? value) => switch (value) {
  null => 1,
  bool _ => 1,
  int _ => 8,
  double _ => 8,
  String s => s.length + 1, // UTF-8 length is at most 3 times this; ASCII dominates in practice
  Timestamp _ => 8,
  DateTime _ => 8,
  FieldValue _ => 8,
  GeoPoint _ => 16,
  Blob b => b.bytes.length,
  Uint8List u => u.length,
  List<Object?> l => l.fold<int>(0, (total, v) => total + _valueSize(v)),
  Map<String, Object?> m => _mapSize(m) + 32,
  _ => 16,
};

/// Debug-build guard used by every `toFirestore`: a document must stay below 1 MiB and each binary field below
/// 900 KiB. Returns the data unchanged so it can be chained.
Map<String, Object?> assertWithinDocumentLimits(Map<String, Object?> data) {
  assert(() {
    final size = estimateDocumentSize(data);
    if (size >= kMaxDocumentBytes) {
      throw StateError('Document of about $size bytes exceeds the $kMaxDocumentBytes-byte limit');
    }
    void checkBlobs(Object? value, String path) {
      final bytes = switch (value) {
        Blob b => b.bytes.length,
        Uint8List u => u.length,
        _ => null,
      };
      if (bytes != null && bytes > kMaxBinaryFieldBytes) {
        throw StateError('Binary field $path has $bytes bytes, above the $kMaxBinaryFieldBytes limit');
      }
      if (value is Map<String, Object?>) value.forEach((k, v) => checkBlobs(v, '$path.$k'));
      if (value is List<Object?>) {
        for (var i = 0; i < value.length; i++) {
          checkBlobs(value[i], '$path[$i]');
        }
      }
    }

    checkBlobs(data, 'document');
    return true;
  }());
  return data;
}
