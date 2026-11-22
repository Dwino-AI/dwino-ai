// Frame sizes and downscaling for turn capture (Requirement 23.1, Property 11). Pure Dart.
import 'dart:math' as math;
import 'dart:typed_data';

/// Longest side a captured frame may have.
const int kMaxFrameLongSide = 800;

abstract final class FrameScaler {
  /// The largest size with the aspect ratio of [width]×[height] whose long side is at most [maxLongSide]. Even
  /// dimensions, as H.264 encoders need, and never larger than the input.
  static (int, int) fitWithin(int width, int height, {int maxLongSide = kMaxFrameLongSide}) {
    if (width <= 0 || height <= 0) throw ArgumentError('empty frame');
    final scale = math.min(1.0, maxLongSide / math.max(width, height));
    int even(double v) => math.max(2, (v / 2).floor() * 2);
    return (even(width * scale), even(height * scale));
  }

  /// Downscales RGBA with an area average (box filter), so thin ink lines fade instead of vanishing.
  static Uint8List downscale(Uint8List rgba, int width, int height, int outWidth, int outHeight) {
    if (rgba.length != width * height * 4) throw ArgumentError.value(rgba.length, 'rgba', 'not $width x $height RGBA');
    if (outWidth > width || outHeight > height || outWidth <= 0 || outHeight <= 0) {
      throw ArgumentError('target ${outWidth}x$outHeight must fit in ${width}x$height');
    }
    if (outWidth == width && outHeight == height) return Uint8List.fromList(rgba);
    final out = Uint8List(outWidth * outHeight * 4);
    final sx = width / outWidth, sy = height / outHeight;
    final acc = Float64List(4);
    for (var oy = 0; oy < outHeight; oy++) {
      final y0 = oy * sy, y1 = y0 + sy;
      for (var ox = 0; ox < outWidth; ox++) {
        final x0 = ox * sx, x1 = x0 + sx;
        acc.fillRange(0, 4, 0);
        var total = 0.0;
        for (var y = y0.floor(); y < y1.ceil() && y < height; y++) {
          final wy = math.min(y + 1.0, y1) - math.max(y.toDouble(), y0);
          if (wy <= 0) continue;
          for (var x = x0.floor(); x < x1.ceil() && x < width; x++) {
            final w = wy * (math.min(x + 1.0, x1) - math.max(x.toDouble(), x0));
            if (w <= 0) continue;
            final i = (y * width + x) * 4;
            acc[0] += rgba[i] * w;
            acc[1] += rgba[i + 1] * w;
            acc[2] += rgba[i + 2] * w;
            acc[3] += rgba[i + 3] * w;
            total += w;
          }
        }
        final o = (oy * outWidth + ox) * 4;
        for (var c = 0; c < 4; c++) {
          out[o + c] = (acc[c] / total).round().clamp(0, 255);
        }
      }
    }
    return out;
  }
}
