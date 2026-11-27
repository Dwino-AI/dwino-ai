import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Deterministic pseudo-random number in [0, 1) for [i], so a shape looks hand-cut but never changes between frames.
double spookyNoise(int i) {
  final x = math.sin(i * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

/// Shared plumbing of the spooky borders: they differ only in their path.
abstract class _PathBorder extends OutlinedBorder {
  const _PathBorder({super.side});

  Path buildPath(Rect rect);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => buildPath(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => buildPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(buildPath(rect.deflate(side.width / 2)), side.toPaint()..strokeJoin = StrokeJoin.round);
  }

  @override
  ShapeBorder scale(double t) => copyWith(side: side.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a.runtimeType == runtimeType
      ? copyWith(side: BorderSide.lerp((a! as OutlinedBorder).side, side, t))
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b.runtimeType == runtimeType
      ? copyWith(side: BorderSide.lerp(side, (b! as OutlinedBorder).side, t))
      : super.lerpTo(b, t);
}

/// A rectangle with one cut corner and a torn, fang-like lower edge. [seed] changes the teeth and [cutRight] moves
/// the cut to the top-right corner, so a column of cards does not repeat the same shape.
class JaggedBorder extends _PathBorder {
  final double chamfer;
  final double toothDepth;
  final double toothWidth;
  final int seed;
  final bool cutRight;

  const JaggedBorder({
    super.side,
    this.chamfer = 10,
    this.toothDepth = 6,
    this.toothWidth = 18,
    this.seed = 0,
    this.cutRight = false,
  });

  @override
  Path buildPath(Rect r) {
    final n = math.max(2, (r.width / toothWidth).round());
    final step = r.width / n;
    final d = math.min(toothDepth, r.height / 4);
    final c = math.min(chamfer, r.height / 3);
    final p = Path()
      ..moveTo(r.left, r.top + c)
      ..lineTo(r.left + c, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.bottom - d * 0.5);
    for (var i = 0; i < n; i++) {
      // A tooth tip near the bottom edge, then a valley set higher up. Heights vary from tooth to tooth.
      final tipX = r.right - (i + 0.5) * step;
      final tipY = r.bottom - d * 0.35 * spookyNoise(i + seed * 31);
      final valleyX = r.right - (i + 1) * step;
      final valleyY = r.bottom - d * (0.7 + 0.3 * spookyNoise(i + 17 + seed * 31));
      p
        ..lineTo(tipX, tipY)
        ..lineTo(valleyX, valleyY);
    }
    p.close();
    if (!cutRight) return p;
    return p.transform(
      (Matrix4.identity()
            ..translateByDouble(r.left + r.right, 0, 0, 1)
            ..scaleByDouble(-1, 1, 1, 1))
          .storage,
    );
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) => JaggedBorder(
    side: side ?? this.side,
    chamfer: chamfer,
    toothDepth: toothDepth,
    toothWidth: toothWidth,
    seed: seed,
    cutRight: cutRight,
  );

  @override
  bool operator ==(Object other) =>
      other is JaggedBorder &&
      other.side == side &&
      other.chamfer == chamfer &&
      other.toothDepth == toothDepth &&
      other.toothWidth == toothWidth &&
      other.seed == seed &&
      other.cutRight == cutRight;

  @override
  int get hashCode => Object.hash(side, chamfer, toothDepth, toothWidth, seed, cutRight);
}

/// A slab with pointed ends and a crown of thorns along its top edge. Used for the New session button.
class ThornBorder extends _PathBorder {
  final int thorns;
  final double thornHeight;

  const ThornBorder({super.side, this.thorns = 5, this.thornHeight = 7});

  @override
  Path buildPath(Rect r) {
    final h = math.min(thornHeight, r.height / 4);
    final point = math.min(r.height / 2, 20.0);
    final body = Rect.fromLTRB(r.left + point, r.top + h, r.right - point, r.bottom);
    final step = body.width / thorns;
    final p = Path()
      ..moveTo(r.left, r.top + h + (r.height - h) / 2)
      ..lineTo(body.left, body.top);
    for (var i = 0; i < thorns; i++) {
      // Each thorn leans a little, and their heights differ.
      final lean = (spookyNoise(i + 3) - 0.5) * step * 0.5;
      final tall = h * (0.8 + 0.2 * spookyNoise(i + 9));
      p
        ..lineTo(body.left + (i + 0.5) * step + lean, body.top - tall)
        ..lineTo(body.left + (i + 1) * step, body.top);
    }
    p
      ..lineTo(r.right, r.top + h + (r.height - h) / 2)
      ..lineTo(body.right, body.bottom)
      ..lineTo(body.left, body.bottom)
      ..close();
    return p;
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) =>
      ThornBorder(side: side ?? this.side, thorns: thorns, thornHeight: thornHeight);

  @override
  bool operator ==(Object other) =>
      other is ThornBorder && other.side == side && other.thorns == thorns && other.thornHeight == thornHeight;

  @override
  int get hashCode => Object.hash(side, thorns, thornHeight);
}

/// The creatures that carry the companion tools.
enum SpookyKind { ghost, coffin, pumpkin, bat }

/// A silhouette drawn in unit coordinates and stretched to the rectangle.
class SilhouetteBorder extends _PathBorder {
  final SpookyKind kind;
  const SilhouetteBorder(this.kind, {super.side});

  @override
  Path buildPath(Rect r) {
    Offset u(double x, double y) => Offset(r.left + x * r.width, r.top + y * r.height);
    Path poly(List<(double, double)> pts) {
      final p = Path()..moveTo(u(pts.first.$1, pts.first.$2).dx, u(pts.first.$1, pts.first.$2).dy);
      for (final (x, y) in pts.skip(1)) {
        p.lineTo(u(x, y).dx, u(x, y).dy);
      }
      return p..close();
    }

    switch (kind) {
      case SpookyKind.ghost:
        // Round head, straight sides and a hem of three arches.
        Path q(Path p, double cx, double cy, double x, double y) =>
            p..quadraticBezierTo(u(cx, cy).dx, u(cx, cy).dy, u(x, y).dx, u(x, y).dy);
        final p = Path()..moveTo(u(0, 1).dx, u(0, 1).dy);
        p.lineTo(u(0, 0.46).dx, u(0, 0.46).dy);
        p.cubicTo(u(0, 0.14).dx, u(0, 0.14).dy, u(0.22, 0).dx, u(0.22, 0).dy, u(0.5, 0).dx, u(0.5, 0).dy);
        p.cubicTo(u(0.78, 0).dx, u(0.78, 0).dy, u(1, 0.14).dx, u(1, 0.14).dy, u(1, 0.46).dx, u(1, 0.46).dy);
        p.lineTo(u(1, 1).dx, u(1, 1).dy);
        q(p, 5 / 6, 0.78, 2 / 3, 1);
        q(p, 0.5, 0.78, 1 / 3, 1);
        q(p, 1 / 6, 0.78, 0, 1);
        return p..close();
      case SpookyKind.coffin:
        return poly(const [(0.3, 0), (0.7, 0), (1, 0.27), (0.78, 1), (0.22, 1), (0, 0.27)]);
      case SpookyKind.pumpkin:
        // Three overlapping lobes and a short stem.
        var body = Path()..addOval(Rect.fromLTRB(u(0.27, 0).dx, u(0, 0.15).dy, u(0.73, 0).dx, u(0, 1).dy));
        body = Path.combine(
          PathOperation.union,
          body,
          Path()..addOval(Rect.fromLTRB(u(0, 0).dx, u(0, 0.22).dy, u(0.58, 0).dx, u(0, 0.97).dy)),
        );
        body = Path.combine(
          PathOperation.union,
          body,
          Path()..addOval(Rect.fromLTRB(u(0.42, 0).dx, u(0, 0.22).dy, u(1, 0).dx, u(0, 0.97).dy)),
        );
        return Path.combine(PathOperation.union, body, poly(const [(0.45, 0.2), (0.49, 0), (0.6, 0), (0.58, 0.2)]));
      case SpookyKind.bat:
        final p = Path()..moveTo(u(0.5, 0.16).dx, u(0.5, 0.16).dy);
        void l(double x, double y) => p.lineTo(u(x, y).dx, u(x, y).dy);
        void c(double x1, double y1, double x2, double y2, double x, double y) =>
            p.cubicTo(u(x1, y1).dx, u(x1, y1).dy, u(x2, y2).dx, u(x2, y2).dy, u(x, y).dx, u(x, y).dy);
        void qd(double cx, double cy, double x, double y) =>
            p.quadraticBezierTo(u(cx, cy).dx, u(cx, cy).dy, u(x, y).dx, u(x, y).dy);
        // Right ear and wing, with the lower edge pulled in between the finger tips.
        l(0.6, 0);
        l(0.64, 0.2);
        c(0.78, 0.05, 0.92, 0.1, 1, 0.22);
        qd(0.86, 0.45, 0.9, 0.86);
        qd(0.8, 0.6, 0.7, 0.66);
        qd(0.62, 0.72, 0.5, 1);
        // Left wing and ear, mirrored.
        qd(0.38, 0.72, 0.3, 0.66);
        qd(0.2, 0.6, 0.1, 0.86);
        qd(0.14, 0.45, 0, 0.22);
        c(0.08, 0.1, 0.22, 0.05, 0.36, 0.2);
        l(0.4, 0);
        return p..close();
    }
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) => SilhouetteBorder(kind, side: side ?? this.side);

  @override
  bool operator ==(Object other) => other is SilhouetteBorder && other.kind == kind && other.side == side;

  @override
  int get hashCode => Object.hash(kind, side);
}
