@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/store/model_store_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hash_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('isolate hash matches package:crypto for boundary sizes and multi-chunk files', () async {
    for (final size in [0, 1, 55, 56, 63, 64, 65, 1000, 1024 * 1024, 2327524]) {
      final bytes = Uint8List.fromList(List.generate(size, (i) => (i * 31 + 7) & 255));
      final file = File('${dir.path}/f$size')..writeAsBytesSync(bytes);
      expect(await sha256OfFileInIsolate(file.path), sha256.convert(bytes).toString(), reason: 'size $size');
    }
  });

  test('progress is monotone and ends at the file size', () async {
    final file = File('${dir.path}/p')..writeAsBytesSync(Uint8List(3 * 1024 * 1024));
    final seen = <int>[];
    await sha256OfFileInIsolate(file.path, onProgress: seen.add);
    expect(seen, isNotEmpty);
    expect(seen.last, 3 * 1024 * 1024);
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThanOrEqualTo(seen[i - 1]));
    }
  });

  test('a cancelled token throws and a missing file fails', () async {
    final file = File('${dir.path}/c')..writeAsBytesSync(Uint8List(16 * 1024 * 1024));
    final token = CancelToken()..cancel();
    await expectLater(sha256OfFileInIsolate(file.path, cancel: token), throwsStateError);
    await expectLater(sha256OfFileInIsolate('${dir.path}/none'), throwsA(isA<FileSystemException>()));
  });
}
