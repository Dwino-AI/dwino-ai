// The eraser (Requirement 21.3, Property 2). Pure Dart.
import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';

abstract final class Eraser {
  /// Splits [stroke] around [eraserPath].
  ///
  /// Every point within [radius] of the path (measured to the path's segments, so a fast swipe skips nothing) is
  /// removed. A stroke segment that crosses the erased zone without an endpoint inside it is cut as well. The
  /// remaining runs keep only original points in original order, no segment joins two runs, and each run has at
  /// least 2 points; shorter runs vanish.
  ///
  /// Returns null when the eraser touches nothing, otherwise the runs (possibly none). Run ids are
  /// `<stroke id>.<n>`.
  static List<InkStroke>? apply(InkStroke stroke, List<Pt> eraserPath, double radius) {
    if (eraserPath.isEmpty || !(radius >= 0) || !radius.isFinite) return null;
    final pts = stroke.points;
    final erased = [for (final p in pts) _pointToPath(p, eraserPath) <= radius];
    var touched = erased.any((e) => e);
    // cut[i] is true when the segment pts[i]..pts[i+1] must not be drawn.
    final cut = List<bool>.filled(math.max(0, pts.length - 1), false);
    for (var i = 0; i < cut.length; i++) {
      if (erased[i] || erased[i + 1]) {
        cut[i] = true;
      } else if (_segmentToPath(pts[i], pts[i + 1], eraserPath) <= radius) {
        cut[i] = true;
        touched = true;
      }
    }
    if (!touched) return null;
    final runs = <InkStroke>[];
    var current = <Pt>[];
    void flush() {
      if (current.length >= 2) {
        runs.add(stroke.copyWith(id: '${stroke.id}.${runs.length}', points: current));
      }
      current = <Pt>[];
    }

    for (var i = 0; i < pts.length; i++) {
      if (erased[i]) {
        flush();
        continue;
      }
      current.add(pts[i]);
      if (i < cut.length && cut[i]) flush();
    }
    flush();
    return runs;
  }

  /// Builds one [ReplaceStrokes] for everything on the board that the eraser touches, or null when nothing is
  /// touched. Strokes of any origin are split; every other element is removed whole.
  static ReplaceStrokes? eraseBoard(BoardState state, List<Pt> eraserPath, double radius) {
    if (eraserPath.isEmpty) return null;
    final reach = _reach(eraserPath, radius);
    final removed = <String>[];
    final added = <InkStroke>[];
    for (final e in state.elements) {
      // Nothing out of reach of the path can be touched: skip it without measuring its points.
      if (!_overlaps(_boundsOf(e), reach)) continue;
      if (e is InkStroke) {
        final runs = apply(e, eraserPath, radius);
        if (runs == null) continue;
        removed.add(e.id);
        added.addAll(runs);
      } else if (hitsRect(e.bounds, eraserPath, radius)) {
        removed.add(e.id);
      }
    }
    if (removed.isEmpty) return null;
    return ReplaceStrokes(removedIds: removed, added: added);
  }

  /// Bounds of strokes, computed once per stroke object (strokes are immutable).
  static final Expando<BRect> _strokeBounds = Expando<BRect>();

  static BRect _boundsOf(BoardElement e) {
    if (e is! InkStroke) return e.bounds;
    return _strokeBounds[e] ??= e.bounds;
  }

  /// The area within [radius] of the path.
  static BRect _reach(List<Pt> path, double radius) {
    var l = path.first.x, r = l, t = path.first.y, b = t;
    for (final p in path) {
      if (p.x < l) l = p.x;
      if (p.x > r) r = p.x;
      if (p.y < t) t = p.y;
      if (p.y > b) b = p.y;
    }
    return BRect.fromLTRB(l - radius, t - radius, r + radius, b + radius);
  }

  static bool _overlaps(BRect a, BRect b) =>
      a.left <= b.right && b.left <= a.right && a.top <= b.bottom && b.top <= a.bottom;

  /// Whether the eraser path comes within [radius] of [rect].
  static bool hitsRect(BRect rect, List<Pt> path, double radius) {
    if (path.isEmpty) return false;
    final corners = [
      Pt(rect.left, rect.top),
      Pt(rect.right, rect.top),
      Pt(rect.right, rect.bottom),
      Pt(rect.left, rect.bottom),
    ];
    for (final p in path) {
      if (rect.contains(p)) return true;
    }
    for (var i = 0; i < 4; i++) {
      if (_segmentToPath(corners[i], corners[(i + 1) % 4], path) <= radius) return true;
    }
    return false;
  }

  static double _pointToPath(Pt p, List<Pt> path) {
    if (path.length == 1) return _dist(p, path.first);
    var best = double.infinity;
    for (var i = 0; i + 1 < path.length; i++) {
      best = math.min(best, _pointToSegment(p, path[i], path[i + 1]));
    }
    return best;
  }

  static double _segmentToPath(Pt a, Pt b, List<Pt> path) {
    if (path.length == 1) return _pointToSegment(path.first, a, b);
    var best = double.infinity;
    for (var i = 0; i + 1 < path.length; i++) {
      best = math.min(best, _segmentToSegment(a, b, path[i], path[i + 1]));
    }
    return best;
  }

  static double _dist(Pt a, Pt b) => math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));

  static double _pointToSegment(Pt p, Pt a, Pt b) {
    final dx = b.x - a.x, dy = b.y - a.y;
    final len2 = dx * dx + dy * dy;
    if (len2 == 0) return _dist(p, a);
    final t = (((p.x - a.x) * dx + (p.y - a.y) * dy) / len2).clamp(0.0, 1.0);
    return _dist(p, Pt(a.x + t * dx, a.y + t * dy));
  }

  static double _segmentToSegment(Pt a, Pt b, Pt c, Pt d) {
    if (_intersects(a, b, c, d)) return 0;
    return math.min(
      math.min(_pointToSegment(a, c, d), _pointToSegment(b, c, d)),
      math.min(_pointToSegment(c, a, b), _pointToSegment(d, a, b)),
    );
  }

  static double _cross(Pt o, Pt a, Pt b) => (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);

  static bool _intersects(Pt a, Pt b, Pt c, Pt d) {
    final d1 = _cross(c, d, a), d2 = _cross(c, d, b), d3 = _cross(a, b, c), d4 = _cross(a, b, d);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }
}
