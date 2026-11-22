// Image scaling with the platform codecs (dart:ui). Output is PNG, the only format dart:ui encodes.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dwino_ai/features/tutor/upload/upload_processor.dart';

class UiImageResizer implements ImageResizer {
  const UiImageResizer();

  @override
  Future<ResizedImage?> resize(Uint8List bytes, {required int maxLongSide}) async {
    try {
      final probe = await ui.instantiateImageCodec(bytes);
      final first = (await probe.getNextFrame()).image;
      final w = first.width, h = first.height;
      first.dispose();
      probe.dispose();
      final scale = maxLongSide / (w > h ? w : h);
      final tw = scale >= 1 ? w : (w * scale).round().clamp(1, w);
      final th = scale >= 1 ? h : (h * scale).round().clamp(1, h);
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: tw, targetHeight: th);
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = ResizedImage(data!.buffer.asUint8List(), 'image/png', image.width, image.height);
      image.dispose();
      codec.dispose();
      return out;
    } on Object {
      return null;
    }
  }
}
