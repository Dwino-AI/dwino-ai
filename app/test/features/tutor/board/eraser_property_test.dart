import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/eraser.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

double _distToSegment(Pt p, Pt a, Pt b) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0 ? 0.0 : (((p.x - a.x) * dx + (p.y - a.y) * dy) / len2).clamp(0.0, 1.0);
  return math.sqrt(math.pow(p.x - (a.x + t * dx), 2) + math.pow(p.y - (a.y + t * dy), 2));
}

double _distToPath(Pt p, List<Pt> path) {
  if (path.length == 1) return math.sqrt(math.pow(p.x - path[0].x, 2) + math.pow(p.y - path[0].y, 2));
  var best = double.infinity;
  for (var i = 0; i + 1 < path.length; i++) {
    best = math.min(best, _distToSegment(p, path[i], path[i + 1]));
  }
  return best;
}

void main() {
  final y = float(min: 0, max: 1200, nan: false, infinity: false);
  final x = float(min: 0, max: 1600, nan: false, infinity: false);
  // The stroke uses strictly increasing x so every original point is identifiable by its x.
  final strokeSteps = list(
    combine2(float(min: 0.5, max: 60, nan: false, infinity: false), y),
    minLength: 2,
    maxLength: 60,
  );
  final eraserPath = list(combine2(x, y), minLength: 1, maxLength: 5);
  final radius = float(min: 0, max: 80, nan: false, infinity: false);

  // Feature: dwino-ai-platform, Property 2: Eraser splits strokes without bridging
  property('Feature: dwino-ai-platform, Property 2: runs keep original points, leave no point in the erased zone, never bridge', () {
    forAll(combine3(strokeSteps, eraserPath, radius), (v) {
      var cx = 0.0;
      final points = <Pt>[for (final (dx, py) in v.$1) Pt(cx += dx, py)];
      final stroke = InkStroke(id: 's', origin: Origin.student, points: points, argb: 0, width: 4);
      final path = [for (final (px, py) in v.$2) Pt(px, py)];
      final r = v.$3;
      final runs = Eraser.apply(stroke, path, r);

      final indexOf = {for (var i = 0; i < points.length; i++) points[i].x: i};
      if (runs == null) {
        // Untouched: no point within the radius.
        for (final p in points) {
          expect(_distToPath(p, path), greaterThan(r));
        }
        return;
      }
      var previousEnd = -1;
      for (final run in runs) {
        expect(run.points.length, greaterThanOrEqualTo(2));
        expect(run.origin, stroke.origin);
        final idx = [for (final p in run.points) indexOf[p.x]!];
        for (var i = 0; i < idx.length; i++) {
          expect(run.points[i], points[idx[i]]); // an original point
          expect(_distToPath(run.points[i], path), greaterThan(r)); // outside the erased zone
          if (i > 0) expect(idx[i], idx[i - 1] + 1, reason: 'a segment bridges an erased point'); // no bridging
        }
        expect(idx.first, greaterThan(previousEnd)); // original order, no overlap
        previousEnd = idx.last;
      }
      // Every erased point is absent from all runs.
      final kept = {
        for (final run in runs)
          for (final p in run.points) p.x,
      };
      for (final p in points) {
        if (_distToPath(p, path) <= r) expect(kept.contains(p.x), isFalse);
      }
      // Run ids are unique.
      expect({for (final run in runs) run.id}.length, runs.length);
    });
  });

  property('Feature: dwino-ai-platform, Property 2: a swipe between samples erases the same as dense samples', () {
    forAll(
      combine2(
        float(min: 100, max: 1500, nan: false, infinity: false),
        float(min: 1, max: 40, nan: false, infinity: false),
      ),
      (v) {
        final line = InkStroke(
          id: 'l',
          origin: Origin.tutor,
          points: [for (var i = 0; i <= 160; i++) Pt(i * 10.0, 600)],
          argb: 0,
          width: 4,
        );
        final fast = Eraser.apply(line, [Pt(v.$1, 0), Pt(v.$1, 1200)], v.$2)!;
        final dense = Eraser.apply(line, [for (var yy = 0.0; yy <= 1200; yy += 2) Pt(v.$1, yy)], v.$2)!;
        expect([for (final r in fast) r.points.length], [for (final r in dense) r.points.length]);
      },
    );
  });
}
