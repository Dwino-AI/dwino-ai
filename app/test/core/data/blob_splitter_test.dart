import 'dart:typed_data';

import 'package:dwino_ai/core/constants.dart';
import 'package:dwino_ai/core/data/converters/blob_splitter.dart';
import 'package:dwino_ai/core/data/converters/document_size.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // Feature: dwino-ai-platform, Property 24: Blob splitting respects the document limit
  property('Feature: dwino-ai-platform, Property 24: Parts are at most the limit and join back to the input', () {
    forAll(combine2(binary(maxLength: 5000), integer(min: 1, max: 700)), (v) {
      final (raw, maxPart) = v;
      final bytes = Uint8List.fromList(raw);
      final parts = BlobSplitter.split(bytes, maxPartBytes: maxPart);
      expect(parts, isNotEmpty);
      for (final p in parts) {
        expect(p.length, lessThanOrEqualTo(maxPart));
      }
      expect(BlobSplitter.join(parts), bytes);
      if (bytes.isNotEmpty) expect(parts.length, (bytes.length / maxPart).ceil());
    });
  });

  test('a payload larger than 900 KiB is split so every written document stays below 1 MiB', () {
    final big = Uint8List(kMaxBinaryFieldBytes * 2 + 123);
    final parts = BlobSplitter.split(big);
    expect(parts.length, 3);
    for (var i = 0; i < parts.length; i++) {
      final json = EventPayload.turnVideo(part: i, parts: parts.length, video: parts[i]).toJson();
      expect(parts[i].length, lessThanOrEqualTo(kMaxBinaryFieldBytes));
      expect(
        estimateDocumentSize({...json, 'ownerId': 'u', 'deviceId': 'd', 'seq': 1, 't': 0, 'heavy': true}),
        lessThan(kMaxDocumentBytes),
      );
    }
    expect(BlobSplitter.join(parts), big);
  });

  test('the debug guard rejects oversized binary fields and documents', () {
    expect(() => assertWithinDocumentLimits({'video': Uint8List(kMaxBinaryFieldBytes + 1)}), throwsStateError);
    expect(
      () => assertWithinDocumentLimits({'a': Uint8List(kMaxBinaryFieldBytes), 'b': Uint8List(200 * 1024)}),
      throwsStateError,
    );
    expect(assertWithinDocumentLimits({'a': 'small'}), {'a': 'small'});
  });
}
