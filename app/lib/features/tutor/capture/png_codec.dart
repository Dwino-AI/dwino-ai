// A minimal PNG writer and reader for the turn spool: 8-bit RGBA, no interlace, filter "none" (design: spool).
// Only reads files it wrote. Pure Dart.
import 'dart:typed_data';

import 'package:archive/archive.dart';

abstract final class SpoolPng {
  static const List<int> _signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  static Uint8List encode(Uint8List rgba, int width, int height) {
    if (rgba.length != width * height * 4) throw ArgumentError.value(rgba.length, 'rgba');
    final stride = width * 4;
    final raw = Uint8List(height * (stride + 1));
    for (var y = 0; y < height; y++) {
      raw.setRange(y * (stride + 1) + 1, (y + 1) * (stride + 1), rgba, y * stride); // filter byte 0
    }
    final ihdr = ByteData(13)
      ..setUint32(0, width)
      ..setUint32(4, height)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, 6); // colour type RGBA; compression, filter, interlace 0
    final out = BytesBuilder(copy: false)
      ..add(_signature)
      ..add(_chunk('IHDR', ihdr.buffer.asUint8List()))
      ..add(_chunk('IDAT', Uint8List.fromList(const ZLibEncoder().encodeBytes(raw, level: 6))))
      ..add(_chunk('IEND', Uint8List(0)));
    return out.takeBytes();
  }

  /// Returns the RGBA pixels and size, or null when the bytes are not a PNG of this writer's format.
  static ({Uint8List rgba, int width, int height})? decode(Uint8List png) {
    try {
      for (var i = 0; i < 8; i++) {
        if (png[i] != _signature[i]) return null;
      }
      final view = ByteData.sublistView(png);
      var offset = 8;
      int? width, height;
      final idat = BytesBuilder(copy: false);
      while (offset + 12 <= png.length) {
        final length = view.getUint32(offset);
        final type = String.fromCharCodes(png, offset + 4, offset + 8);
        final data = Uint8List.sublistView(png, offset + 8, offset + 8 + length);
        if (type == 'IHDR') {
          width = view.getUint32(offset + 8);
          height = view.getUint32(offset + 12);
          if (data[8] != 8 || data[9] != 6 || data[12] != 0) return null;
        } else if (type == 'IDAT') {
          idat.add(data);
        } else if (type == 'IEND') {
          break;
        }
        offset += 12 + length;
      }
      if (width == null || height == null) return null;
      final raw = const ZLibDecoder().decodeBytes(idat.takeBytes());
      final stride = width * 4;
      if (raw.length != height * (stride + 1)) return null;
      final rgba = Uint8List(height * stride);
      for (var y = 0; y < height; y++) {
        if (raw[y * (stride + 1)] != 0) return null;
        rgba.setRange(y * stride, (y + 1) * stride, raw, y * (stride + 1) + 1);
      }
      return (rgba: rgba, width: width, height: height);
    } on Object {
      return null;
    }
  }

  static Uint8List _chunk(String type, Uint8List data) {
    final out = ByteData(12 + data.length);
    out.setUint32(0, data.length);
    final typeBytes = type.codeUnits;
    for (var i = 0; i < 4; i++) {
      out.setUint8(4 + i, typeBytes[i]);
    }
    final bytes = out.buffer.asUint8List()..setRange(8, 8 + data.length, data);
    out.setUint32(8 + data.length, getCrc32(bytes.sublist(4, 8 + data.length)));
    return bytes;
  }
}
