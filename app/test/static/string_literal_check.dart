/// Detects user-visible string literals in widget code: a literal passed to `Text`, a tooltip, a snackbar or
/// toast, a dialog, an input decoration or `Semantics.label`. Text that carries no letters outside `${...}`
/// interpolations (for example `' '` or `' · '`) is allowed because it is not translatable content.
class LiteralViolation {
  final String file;
  final int line;
  final String literal;
  const LiteralViolation(this.file, this.line, this.literal);

  @override
  String toString() => '$file:$line  "$literal"';
}

const _literal = r'''r?(?:'((?:\\.|[^'\\])*)'|"((?:\\.|[^"\\])*)")''';

/// `Text('..')`, `Toast.show(context, '..')` and similar calls where the literal is the first positional text.
final List<RegExp> _positional = [
  RegExp(r'\bText\(\s*' + _literal),
  RegExp(r'\bToast\.show\(\s*[A-Za-z_.()]+\s*,\s*' + _literal),
];

/// Named arguments that carry visible or spoken text.
final RegExp _named = RegExp(
  '\\b(?:label|labelText|hintText|helperText|errorText|tooltip|semanticLabel|semanticsLabel|message|title|subtitle|'
  'actionLabel|content)\\s*:\\s*$_literal',
);

bool _hasLetters(String literal) {
  final withoutInterpolation = literal.replaceAll(RegExp(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*'), '');
  return RegExp(r'\p{L}', unicode: true).hasMatch(withoutInterpolation);
}

List<LiteralViolation> findLiteralViolations(String file, String source) {
  final violations = <LiteralViolation>[];
  final lines = source.split('\n');
  // Work on the whole text so multi-line calls are seen, and map offsets back to lines.
  final lineStarts = <int>[];
  var offset = 0;
  for (final l in lines) {
    lineStarts.add(offset);
    offset += l.length + 1;
  }
  int lineOf(int index) {
    var lo = 0, hi = lineStarts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (lineStarts[mid] <= index) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo + 1;
  }

  bool isComment(int index) {
    final start = source.lastIndexOf('\n', index) + 1;
    return source.substring(start, index).contains('//');
  }

  for (final pattern in [..._positional, _named]) {
    for (final m in pattern.allMatches(source)) {
      if (isComment(m.start)) continue;
      final literal = m.group(1) ?? m.group(2) ?? '';
      if (_hasLetters(literal)) violations.add(LiteralViolation(file, lineOf(m.start), literal));
    }
  }
  return violations;
}
