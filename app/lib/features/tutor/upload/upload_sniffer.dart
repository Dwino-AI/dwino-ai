// Judges a file's type from its content, not its name (Requirement 28.5). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/upload/upload_types.dart';

abstract final class UploadSniffer {
  static UploadKind? detect(Uint8List b) {
    if (b.length >= 5 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46 && b[4] == 0x2d) {
      return UploadKind.pdf; // %PDF-
    }
    if (b.length >= 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4e &&
        b[3] == 0x47 &&
        b[4] == 0x0d &&
        b[5] == 0x0a &&
        b[6] == 0x1a &&
        b[7] == 0x0a) {
      return UploadKind.png;
    }
    if (b.length >= 3 && b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) return UploadKind.jpeg;
    if (b.length >= 12 && _ascii(b, 0, 'RIFF') && _ascii(b, 8, 'WEBP')) return UploadKind.webp;
    if (b.length >= 12 && _ascii(b, 4, 'ftyp') && _heicBrands.contains(String.fromCharCodes(b.sublist(8, 12)))) {
      return UploadKind.heic;
    }
    return _looksLikeText(b) ? UploadKind.text : null;
  }

  static const Set<String> _heicBrands = {'heic', 'heix', 'hevc', 'hevx', 'heim', 'heis', 'hevm', 'hevs', 'mif1', 'msf1'};

  static bool _ascii(Uint8List b, int at, String s) {
    for (var i = 0; i < s.length; i++) {
      if (b[at + i] != s.codeUnitAt(i)) return false;
    }
    return true;
  }

  /// Text has no NUL byte and no byte sequence that is not UTF-8 in its first 8 KiB.
  static bool _looksLikeText(Uint8List b) {
    if (b.isEmpty) return false;
    var end = b.length < 8192 ? b.length : 8192;
    if (end < b.length) {
      // Do not judge a multi-byte character cut by the window: back up to a character start.
      while (end > 0 && (b[end - 1] & 0xc0) == 0x80) {
        end--;
      }
      if (end > 0 && b[end - 1] >= 0xc0) end--;
    }
    var i = 0;
    while (i < end) {
      final c = b[i];
      if (c == 0) return false;
      int extra;
      if (c < 0x80) {
        extra = 0;
      } else if (c >= 0xc2 && c <= 0xdf) {
        extra = 1;
      } else if (c >= 0xe0 && c <= 0xef) {
        extra = 2;
      } else if (c >= 0xf0 && c <= 0xf4) {
        extra = 3;
      } else {
        return false;
      }
      for (var k = 1; k <= extra; k++) {
        if (i + k >= end || (b[i + k] & 0xc0) != 0x80) return false;
      }
      i += extra + 1;
    }
    return true;
  }
}
