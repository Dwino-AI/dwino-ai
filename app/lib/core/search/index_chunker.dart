// Splits the text of a document into chunks for the Retrieval_Index (Requirement 33.2). Pure Dart.

/// The largest chunk in characters.
const int kIndexChunkMaxChars = 800;

/// Takes only text. Splits at paragraph boundaries, then at sentence boundaries, then (for a sentence longer than the
/// limit) at whitespace, then by length. Small neighbours are merged so chunks stay meaningful.
class IndexChunker {
  final int maxChars;
  const IndexChunker({this.maxChars = kIndexChunkMaxChars});

  List<String> split(String text) {
    final paragraphs = text
        .split(RegExp(r'\r?\n\s*\r?\n'))
        .map((p) => p.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((p) => p.isNotEmpty);
    final pieces = <String>[];
    for (final paragraph in paragraphs) {
      if (paragraph.length <= maxChars) {
        pieces.add(paragraph);
        continue;
      }
      for (final sentence in _sentences(paragraph)) {
        pieces.addAll(_fit(sentence));
      }
    }
    // Merge consecutive pieces while they fit, so tiny paragraphs do not become tiny chunks.
    final chunks = <String>[];
    var current = StringBuffer();
    for (final piece in pieces) {
      if (current.isEmpty) {
        current.write(piece);
      } else if (current.length + 1 + piece.length <= maxChars) {
        current
          ..write(' ')
          ..write(piece);
      } else {
        chunks.add(current.toString());
        current = StringBuffer(piece);
      }
    }
    if (current.isNotEmpty) chunks.add(current.toString());
    return chunks;
  }

  Iterable<String> _sentences(String paragraph) sync* {
    var start = 0;
    final end = RegExp(r'[.!?]+(?=\s|$)');
    for (final m in end.allMatches(paragraph)) {
      final s = paragraph.substring(start, m.end).trim();
      if (s.isNotEmpty) yield s;
      start = m.end;
    }
    final rest = paragraph.substring(start).trim();
    if (rest.isNotEmpty) yield rest;
  }

  /// A sentence that may still exceed the limit, cut at whitespace and, failing that, by length.
  Iterable<String> _fit(String sentence) sync* {
    var rest = sentence;
    while (rest.length > maxChars) {
      var cut = rest.lastIndexOf(' ', maxChars);
      if (cut <= 0) cut = maxChars;
      yield rest.substring(0, cut).trim();
      rest = rest.substring(cut).trim();
    }
    if (rest.isNotEmpty) yield rest;
  }
}
