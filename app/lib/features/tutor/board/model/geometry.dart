// Board coordinates and the only entry point for external coordinates (Requirement 21, Property 1). Pure Dart.
import 'dart:math' as math;

/// The fixed logical board size shared by ink, Tutor content, capture and Tutor coordinates.
abstract final class BoardSpec {
  static const double width = 1600;
  static const double height = 1200;
}

/// A point in board units.
final class Pt {
  final double x;
  final double y;
  const Pt(this.x, this.y);

  bool get isFinite => x.isFinite && y.isFinite;

  @override
  bool operator ==(Object other) => other is Pt && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Pt($x, $y)';
}

/// An axis-aligned rectangle stored by its edges, so a clamped rectangle touches the board edge exactly.
final class BRect {
  final double left;
  final double top;
  final double right;
  final double bottom;
  const BRect.fromLTRB(this.left, this.top, this.right, this.bottom);

  factory BRect.fromXYWH(double x, double y, double width, double height) =>
      BRect.fromLTRB(x, y, x + width, y + height);

  double get width => right - left;
  double get height => bottom - top;
  Pt get center => Pt((left + right) / 2, (top + bottom) / 2);

  bool get isFinite => left.isFinite && top.isFinite && right.isFinite && bottom.isFinite;

  bool contains(Pt p) => p.x >= left && p.x <= right && p.y >= top && p.y <= bottom;

  BRect translate(double dx, double dy) => BRect.fromLTRB(left + dx, top + dy, right + dx, bottom + dy);

  @override
  bool operator ==(Object other) =>
      other is BRect && other.left == left && other.top == top && other.right == right && other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'BRect($left, $top, $right, $bottom)';
}

/// Maps arbitrary external coordinates into the board. Non-finite input is rejected (null), never clamped.
abstract final class BoardGeometry {
  static const BRect bounds = BRect.fromLTRB(0, 0, BoardSpec.width, BoardSpec.height);

  /// Clamps a point into the board, or returns null when a coordinate is NaN or infinite.
  static Pt? clampPoint(Pt p) {
    if (!p.isFinite) return null;
    return Pt(p.x.clamp(0, BoardSpec.width).toDouble(), p.y.clamp(0, BoardSpec.height).toDouble());
  }

  /// Moves the rectangle inside the board, shrinking it only when it is larger than the board.
  /// An in-bounds rectangle is returned unchanged. Returns null for non-finite or inverted input.
  static BRect? clampRect(BRect r) {
    if (!r.isFinite || r.right < r.left || r.bottom < r.top) return null;
    if (r.left >= 0 && r.top >= 0 && r.right <= BoardSpec.width && r.bottom <= BoardSpec.height) return r;
    final (left, right) = _clampSpan(r.left, r.right, BoardSpec.width);
    final (top, bottom) = _clampSpan(r.top, r.bottom, BoardSpec.height);
    return BRect.fromLTRB(left, top, right, bottom);
  }

  static (double, double) _clampSpan(double lo, double hi, double limit) {
    if (lo >= 0 && hi <= limit) return (lo, hi);
    final size = math.min(hi - lo, limit);
    if (lo < 0) return (0, size);
    return (limit - size, limit);
  }
}
