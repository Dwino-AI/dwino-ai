import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/frame_scaler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  const boardAspect = BoardSpec.width / BoardSpec.height; // 4:3

  // Feature: dwino-ai-platform, Property 11: Frame downscale preserves aspect and respects the limit
  property('Feature: dwino-ai-platform, Property 11: fitted sizes keep 4:3 and a long side of at most 800 px', () {
    forAll(integer(min: 4, max: 4000), (longSide) {
      // Any 4:3 source, landscape like the board.
      final w = longSide, h = (longSide * 3 / 4).round().clamp(3, 3000);
      final (ow, oh) = FrameScaler.fitWithin(w, h);
      expect(ow, lessThanOrEqualTo(kMaxFrameLongSide));
      expect(oh, lessThanOrEqualTo(kMaxFrameLongSide));
      expect(ow, lessThanOrEqualTo(w < 2 ? 2 : w));
      expect(ow.isEven && oh.isEven, isTrue);
      // Within the rounding of one even step on each side.
      expect((ow / oh - w / h).abs(), lessThan(4 / oh + 0.02));
    });
  });

  test('the capture size and every tier are 4:3 with a long side of at most 800 px', () {
    final sizes = [
      (BoardCapture.width, BoardCapture.height),
      for (final t in EncoderTierSpec.ladder) (t.width, t.height),
    ];
    for (final (w, h) in sizes) {
      expect(w / h, closeTo(boardAspect, 1e-9));
      expect(w > h ? w : h, lessThanOrEqualTo(kMaxFrameLongSide));
    }
  });

  property('Feature: dwino-ai-platform, Property 11: downscaling keeps size, aspect and the colour of flat areas', () {
    forAll(combine3(integer(min: 1, max: 4), integer(min: 0, max: 255), integer(min: 0, max: 255)), (v) {
      final factor = v.$1;
      const outW = 48; // fitted to 48 x 36 (4:3)
      final w = outW * factor + (factor > 1 ? 7 : 0), h = (w * 3 / 4).round();
      final (fw, fh) = FrameScaler.fitWithin(w, h, maxLongSide: outW);
      final src = Uint8List(w * h * 4);
      for (var i = 0; i < src.length; i += 4) {
        src[i] = v.$2;
        src[i + 1] = v.$3;
        src[i + 2] = 255 - v.$2;
        src[i + 3] = 255;
      }
      final out = FrameScaler.downscale(src, w, h, fw, fh);
      expect(out.length, fw * fh * 4);
      expect((fw / fh - 4 / 3).abs(), lessThan(0.1));
      for (var i = 0; i < out.length; i += 4) {
        expect([out[i], out[i + 1], out[i + 2], out[i + 3]], [v.$2, v.$3, 255 - v.$2, 255]);
      }
    });
  });

  test('a thin line survives the 720 to 480 downscale as a lighter line', () {
    const w = 720, h = 540;
    final src = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 255);
    for (var x = 0; x < w; x++) {
      final i = (270 * w + x) * 4;
      src[i] = src[i + 1] = src[i + 2] = 0; // one-pixel black line
    }
    final out = FrameScaler.downscale(src, w, h, 480, 360);
    final row = 180;
    final darkest = [for (var y = row - 1; y <= row + 1; y++) out[(y * 480 + 240) * 4]].reduce((a, b) => a < b ? a : b);
    expect(darkest, lessThan(200));
    expect(() => FrameScaler.downscale(src, w, h, 800, 600), throwsArgumentError);
  });
}
