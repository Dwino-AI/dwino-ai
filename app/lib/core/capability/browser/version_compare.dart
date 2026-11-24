// Pure version comparison for the browser gate. No framework imports.

final _digits = RegExp(r'^\d+$');

List<BigInt> _segments(String version) {
  return [
    for (final part in version.trim().split('.'))
      _digits.hasMatch(part.trim()) ? BigInt.parse(part.trim()) : BigInt.zero,
  ];
}

/// Compares two dot-separated versions numerically, segment by segment. A missing or non-numeric segment counts as
/// 0, so `113` equals `113.0` and `99.0` is below `113.0`. Never compares strings and never throws. Returns a
/// negative number when [a] < [b], 0 when equal and a positive number when [a] > [b].
int compareVersions(String a, String b) {
  final sa = _segments(a);
  final sb = _segments(b);
  final length = sa.length > sb.length ? sa.length : sb.length;
  for (var i = 0; i < length; i++) {
    final x = i < sa.length ? sa[i] : BigInt.zero;
    final y = i < sb.length ? sb[i] : BigInt.zero;
    final c = x.compareTo(y);
    if (c != 0) return c < 0 ? -1 : 1;
  }
  return 0;
}

/// The major segment of [version] as a version string (`157.0.8103.79` gives `157`). Never throws.
String majorOf(String version) => _segments(version).first.toString();

/// True when the minor segment of [version] is missing or 0.
bool hasZeroMinor(String version) {
  final s = _segments(version);
  return s.length < 2 || s[1] == BigInt.zero;
}
