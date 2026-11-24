// Splits Tutor speech into chunks (Requirement 29.1, Property 19). Pure Dart.

abstract final class SpeechChunker {
  /// Splits after `.`, `!` and `?` that are followed by whitespace or the end of the text. Chunks are trimmed and
  /// empty ones are dropped. Text with no terminator is one chunk.
  static List<String> split(String text) {
    final chunks = <String>[];
    var start = 0;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c != '.' && c != '!' && c != '?') continue;
      final atEnd = i + 1 == text.length;
      if (atEnd || _isSpace(text.codeUnitAt(i + 1))) {
        final chunk = text.substring(start, i + 1).trim();
        if (chunk.isNotEmpty) chunks.add(chunk);
        start = i + 1;
      }
    }
    final rest = text.substring(start).trim();
    if (rest.isNotEmpty) chunks.add(rest);
    return chunks;
  }

  static bool _isSpace(int unit) =>
      unit == 0x20 ||
      (unit >= 0x09 && unit <= 0x0d) ||
      unit == 0x85 ||
      unit == 0xa0 ||
      unit == 0x2028 ||
      unit == 0x2029 ||
      (unit >= 0x2000 && unit <= 0x200a) ||
      unit == 0x3000 ||
      unit == 0x1680 ||
      unit == 0x202f ||
      unit == 0x205f;
}
