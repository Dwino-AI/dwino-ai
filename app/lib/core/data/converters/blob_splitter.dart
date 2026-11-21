import 'dart:typed_data';

import 'package:dwino_ai/core/constants.dart';

/// Splits a binary payload into parts that each fit one Firestore document, and joins them again.
abstract final class BlobSplitter {
  static List<Uint8List> split(Uint8List bytes, {int maxPartBytes = kMaxBinaryFieldBytes}) {
    if (maxPartBytes <= 0) throw ArgumentError.value(maxPartBytes, 'maxPartBytes', 'must be positive');
    if (bytes.isEmpty) return [Uint8List(0)];
    return [
      for (var start = 0; start < bytes.length; start += maxPartBytes)
        Uint8List.sublistView(bytes, start, start + maxPartBytes > bytes.length ? bytes.length : start + maxPartBytes),
    ];
  }

  static Uint8List join(List<Uint8List> parts) {
    final out = BytesBuilder(copy: false);
    parts.forEach(out.add);
    return out.takeBytes();
  }
}
