import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/png_codec.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool_io.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _frame(int w, int h, int seed) {
  final f = Uint8List(w * h * 4);
  for (var i = 0; i < f.length; i++) {
    f[i] = (i * 7 + seed) % 256;
  }
  return f;
}

void main() {
  test('PNG round trip, and foreign data is rejected', () {
    final rgba = _frame(13, 7, 3);
    final png = SpoolPng.encode(rgba, 13, 7);
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    final back = SpoolPng.decode(png)!;
    expect([back.width, back.height], [13, 7]);
    expect(back.rgba, rgba);
    expect(SpoolPng.decode(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9])), isNull);
  });

  Future<void> exercise(TurnSpool spool) async {
    final pcm = [for (var i = 0; i < 3; i++) Uint8List(32000)..fillRange(0, 32000, i + 1)];
    for (var i = 0; i < 3; i++) {
      await spool.add(_frame(720, 540, i), 720, 540, pcm[i]);
    }
    expect(spool.steps, 3);
    final full = await spool.read(width: 720, height: 540).toList();
    for (var i = 0; i < 3; i++) {
      expect(full[i].rgba, _frame(720, 540, i));
      expect(full[i].pcm, pcm[i]);
    }
    final small = await spool.read(width: 480, height: 360).toList();
    expect(small.map((s) => s.rgba.length).toSet(), {480 * 360 * 4});
    expect(small.map((s) => s.pcm[0]), [1, 2, 3]);
  }

  test('memory spool keeps steps in order and downscales on read', () async {
    final spool = MemoryTurnSpool();
    await exercise(spool);
    await spool.dispose();
    expect(spool.steps, 0);
  });

  test('file spool keeps steps in order on disk and deletes its directory', () async {
    final temp = Directory.systemTemp.createTempSync('spool_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    final dir = Directory('${temp.path}/${kTurnTempPrefix}spool_1')..createSync();
    final spool = FileTurnSpool(dir);
    await exercise(spool);
    expect(dir.listSync().length, 4); // three frames and the audio file
    await spool.dispose();
    expect(dir.existsSync(), isFalse);
    await spool.dispose(); // twice is fine
  });
}
