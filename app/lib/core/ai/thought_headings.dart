// Reads the headings of the thought summaries of a streamed model answer. A summary starts with a bold line such as
// `**Planning the next step**`; the chunks of the stream cut the text anywhere, so the text is collected and a heading
// is reported once its closing marker has arrived. Pure Dart.

/// A whole line made of bold text (`**Heading**`). Bold words inside a sentence are not headings.
final RegExp _headingLine = RegExp(r'(?:^|\n)[ \t]*\*\*([^*\n]+?)\*\*[ \t]*(?=\n|$)');

class ThoughtHeadings {
  String _text = '';
  int _from = 0;

  /// Adds the next piece of thought text. Returns the headings that became complete, in order.
  List<String> add(String piece) {
    _text += piece;
    final found = <String>[];
    for (final m in _headingLine.allMatches(_text, _from)) {
      final heading = m.group(1)!.trim();
      if (heading.isNotEmpty) found.add(heading);
      _from = m.end;
    }
    return found;
  }
}
