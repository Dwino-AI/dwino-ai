// Widgets for Tutor elements: text, LaTeX, SVG, plots and landmarks. Each sits in its own RepaintBoundary.
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_svg/flutter_svg.dart';

final PlotCache _plots = PlotCache();

/// Renders one non-stroke element at its board position. Must be placed in a [Stack] sized to the board.
class RichElementView extends StatelessWidget {
  final BoardElement element;

  /// Element id to opacity (0..1) while it is being revealed. The fade is applied inside the [Positioned], which
  /// must stay a direct child of the board's [Stack].
  final ValueListenable<Map<String, double>>? reveal;
  const RichElementView({super.key, required this.element, this.reveal});

  Widget _fade(Widget child) {
    final reveal = this.reveal;
    if (reveal == null) return child;
    return ValueListenableBuilder<Map<String, double>>(
      valueListenable: reveal,
      child: child,
      builder: (context, map, child) {
        final opacity = map[element.id];
        return opacity == null ? child! : Opacity(opacity: opacity.clamp(0.0, 1.0), child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = BoardInkPalette.of(colors);
    final e = element;
    final Widget child;
    switch (e) {
      case TextElement():
        child = Text(
          e.text,
          style: TextStyle(fontSize: e.size, height: 1.25, color: resolveBoardColor(e.argb, palette)),
        );
      case MathElement():
        final color = resolveBoardColor(e.argb, palette);
        child = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: Math.tex(
            e.latex,
            textStyle: TextStyle(fontSize: e.size, color: color),
            onErrorFallback: (_) => Text(e.latex, style: TextStyle(fontSize: e.size, color: color)),
          ),
        );
      case SvgElement():
        child = SvgPicture.string(e.svg, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink());
      case PlotElement():
        final geometry = _plots.get(e);
        child = geometry == null
            ? const SizedBox.shrink() // invalid or too slow: skipped
            : CustomPaint(
                size: Size(e.rect.width, e.rect.height),
                painter: PlotPainter(
                  geometry,
                  resolveBoardColor(e.argb, palette),
                  colors.textPrimary,
                  extraColors: [for (final s in e.extra) resolveBoardColor(s.argb, palette)],
                  labels: [for (final s in e.series) s.label],
                ),
              );
      case LandmarkElement():
        return Positioned.fill(
          child: _fade(
            RepaintBoundary(
              child: CustomPaint(
                painter: LandmarkPainter(e, resolveBoardColor(e.argb, palette), colors.boardInk),
              ),
            ),
          ),
        );
      case InkStroke():
        return const SizedBox.shrink();
    }
    final r = e.bounds;
    return Positioned(
      left: r.left,
      top: r.top,
      width: r.width,
      height: r.height,
      child: _fade(RepaintBoundary(child: ClipRect(child: child))),
    );
  }
}
