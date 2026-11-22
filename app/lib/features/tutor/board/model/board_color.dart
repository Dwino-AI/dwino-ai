// Board colours are stored as palette codes, so ink stays readable when the theme changes (Requirement 21.6).
// Pure Dart.

/// The board palette. [code] is what elements store in `argb`. Any other stored value is a literal ARGB colour.
enum BoardColor {
  ink(0),
  blue(1),
  red(2),
  green(3),
  orange(4);

  final int code;
  const BoardColor(this.code);

  /// The Tutor's colour names.
  String get wire => name;

  static BoardColor? fromWire(Object? name) {
    for (final c in values) {
      if (c.name == name) return c;
    }
    return null;
  }

  static BoardColor? fromCode(int code) => code >= 0 && code < values.length ? values[code] : null;
}
