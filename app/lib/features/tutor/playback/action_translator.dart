// Turns a decoded Tutor board action into board operations, the camera target and the transient effects
// (design "Playback engine", Requirements 24.3 to 24.8, 27.10 to 27.13). Pure Dart.
import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/expression.dart';
import 'package:dwino_ai/features/tutor/board/plot/landmarks.dart';

/// At most this many Tutor-created elements per session (Requirement 27.13).
const int kMaxTutorElements = 500;

/// What a decoded action does on the board.
sealed class ActionEffect {
  const ActionEffect();
}

/// Board operations, applied in order. [frame] is what the camera shows first; [revealIds] are the elements that
/// animate in over [reveal].
final class OpsEffect extends ActionEffect {
  final List<BoardOp> ops;
  final BRect? frame;
  final List<String> revealIds;
  final Duration reveal;
  const OpsEffect(this.ops, {this.frame, this.revealIds = const [], this.reveal = const Duration(milliseconds: 300)});
}

/// A transient pointer at [at].
final class PointerEffect extends ActionEffect {
  final Pt at;
  final String? label;
  final BRect frame;
  const PointerEffect(this.at, this.label, this.frame);
}

/// Camera only.
final class CameraEffect extends ActionEffect {
  final BRect rect;
  const CameraEffect(this.rect);
}

/// The action cannot be applied. [code] is logged (never content) and the rest of the reply goes on.
final class RejectedEffect extends ActionEffect {
  final String code;
  const RejectedEffect(this.code);
}

/// Content checks that need more than the pure decoder: the sanitisers of 21.9 plug in here. The defaults accept
/// everything, because the decoder already bounds sizes.
class ContentPolicy {
  /// The sanitised SVG, or null to skip the element (Requirement 27.10).
  final String? Function(String svg) sanitizeSvg;

  /// Whether the LaTeX may be rendered (Requirement 27.11).
  final bool Function(String latex) allowLatex;
  const ContentPolicy({this.sanitizeSvg = _same, this.allowLatex = _yes});
  static String? _same(String s) => s;
  static bool _yes(String _) => true;
}

/// The colours that further functions of a plot get when the Tutor names none, after the first one's.
const List<BoardColor> _seriesPalette = [BoardColor.blue, BoardColor.red, BoardColor.green, BoardColor.orange];

/// The functions of a plot as stored series. A function without a colour takes the next palette colour that the
/// plot does not use yet; the first function takes [first].
List<PlotSeries> _seriesOf(List<PlotSeriesSpec> specs, BoardColor first) {
  final used = <int>{};
  final out = <PlotSeries>[];
  for (var i = 0; i < specs.length; i++) {
    var color = specs[i].color ?? (i == 0 ? first : null);
    color ??= _seriesPalette.firstWhere((c) => !used.contains(c.code), orElse: () => _seriesPalette[i % _seriesPalette.length]);
    used.add(color.code);
    out.add(PlotSeries(expression: specs[i].expression, argb: color.code, label: specs[i].label));
  }
  return out;
}

const Duration _fast = Duration(milliseconds: 300);
const Duration _medium = Duration(milliseconds: 400);
const Duration _slow = Duration(milliseconds: 600);

/// Estimated size of a text block, because the layout engine is not available here. Errs on the wide side; the
/// board clamps the rectangle into bounds.
BRect estimateTextRect(Pt at, String text, double size, {double charWidth = 0.55, double lineHeight = 1.25}) {
  final lines = text.split('\n');
  final longest = lines.fold<int>(0, (m, l) => math.max(m, l.length));
  final w = math.max(size, longest * size * charWidth);
  final h = math.max(size * lineHeight, lines.length * size * lineHeight);
  return BRect.fromXYWH(at.x, at.y, w, h);
}

ActionEffect translateAction(
  BoardAction action,
  BoardState state, {
  int turn = 0,
  ContentPolicy policy = const ContentPolicy(),
}) {
  bool has(String id) => state.elements.any((e) => e.id == id) || state.registry.containsKey(id);
  RejectedEffect? checkNew(String id) {
    if (has(id)) return const RejectedEffect('duplicate_id');
    if (state.registry.length >= kMaxTutorElements) return const RejectedEffect('element_limit');
    return null;
  }

  switch (action) {
    case WriteText():
      final bad = checkNew(action.elementId);
      if (bad != null) return bad;
      final rect = BoardGeometry.clampRect(estimateTextRect(action.at, action.text, action.size));
      if (rect == null) return const RejectedEffect('invalid');
      final e = TextElement(
        id: action.elementId,
        origin: Origin.tutor,
        rect: rect,
        text: action.text,
        size: action.size,
        argb: action.color.code,
      );
      return OpsEffect(
        [AddElement(e, turn: turn)],
        frame: rect,
        revealIds: [e.id],
        reveal: _fast,
      );
    case WriteMath():
      final bad = checkNew(action.elementId);
      if (bad != null) return bad;
      if (!policy.allowLatex(action.latex)) return const RejectedEffect('latex_rejected');
      final rect = BoardGeometry.clampRect(
        estimateTextRect(action.at, action.latex, action.size, charWidth: 0.45, lineHeight: 1.6),
      );
      if (rect == null) return const RejectedEffect('invalid');
      final e = MathElement(
        id: action.elementId,
        origin: Origin.tutor,
        rect: rect,
        latex: action.latex,
        size: action.size,
        argb: action.color.code,
      );
      return OpsEffect(
        [AddElement(e, turn: turn)],
        frame: rect,
        revealIds: [e.id],
        reveal: _medium,
      );
    case DrawSvg():
      final bad = checkNew(action.elementId);
      if (bad != null) return bad;
      final svg = policy.sanitizeSvg(action.svg);
      if (svg == null) return const RejectedEffect('svg_rejected');
      final rect = BoardGeometry.clampRect(action.rect);
      if (rect == null) return const RejectedEffect('invalid');
      final e = SvgElement(id: action.elementId, origin: Origin.tutor, rect: rect, svg: svg);
      return OpsEffect(
        [AddElement(e, turn: turn)],
        frame: rect,
        revealIds: [e.id],
        reveal: _slow,
      );
    case PlotFunction():
      final bad = checkNew(action.elementId);
      if (bad != null) return bad;
      final specs = [PlotSeriesSpec(expression: action.expression, color: action.color, label: action.label), ...action.extra];
      if (specs.any((s) => PlotExpression.parse(s.expression) == null)) return const RejectedEffect('bad_expression');
      final rect = BoardGeometry.clampRect(action.rect);
      if (rect == null) return const RejectedEffect('invalid');
      final series = _seriesOf(specs, action.color);
      final e = PlotElement(
        id: action.elementId,
        origin: Origin.tutor,
        rect: rect,
        expression: series.first.expression,
        xMin: action.xMin,
        xMax: action.xMax,
        yMin: action.yMin,
        yMax: action.yMax,
        argb: series.first.argb,
        label: series.first.label,
        extra: series.skip(1).toList(),
      );
      return OpsEffect(
        [AddElement(e, turn: turn)],
        frame: rect,
        revealIds: [e.id],
        reveal: _slow,
      );
    case MarkLandmarks():
      final entry = state.registry[action.targetId];
      if (entry == null) return const RejectedEffect('unknown_id');
      final plot = state.elements.whereType<PlotElement>().where((p) => p.id == action.targetId).firstOrNull;
      if (plot == null) return const RejectedEffect('not_a_plot');
      final ops = <BoardOp>[];
      final ids = <String>[];
      final single = action.landmarks.length == 1;
      for (final name in action.landmarks) {
        final id = single ? action.elementId : '${action.targetId}~$name';
        if (has(id)) continue;
        final markers = Landmarks.compute(plot, name);
        if (markers.isEmpty) continue; // a name that does not apply is skipped
        ops.add(
          AddElement(
            LandmarkElement(
              id: id,
              origin: Origin.tutor,
              targetId: action.targetId,
              name: name,
              markers: markers,
              argb: action.color.code,
            ),
            turn: turn,
          ),
        );
        ids.add(id);
      }
      if (ops.isEmpty) return const RejectedEffect('no_landmarks');
      return OpsEffect(ops, frame: plot.rect, revealIds: ids, reveal: _fast);
    case EditTutorElement():
      return _edit(action, state, turn);
    case RemoveTutorElement():
      if (!state.registry.containsKey(action.elementId)) return const RejectedEffect('unknown_id');
      return OpsEffect([RemoveElement(action.elementId)], reveal: Duration.zero);
    case PointAt():
      Pt? at = action.at;
      BRect frame;
      if (action.elementId != null) {
        final entry = state.registry[action.elementId];
        if (entry == null) return const RejectedEffect('unknown_id');
        final element = state.elements.where((e) => e.id == action.elementId).firstOrNull;
        final bounds = element?.bounds ?? entry.rect;
        at = bounds.center;
        frame = bounds;
      } else if (at != null) {
        at = BoardGeometry.clampPoint(at);
        if (at == null) return const RejectedEffect('invalid');
        frame = BoardGeometry.clampRect(BRect.fromXYWH(at.x - 200, at.y - 150, 400, 300)) ?? BoardGeometry.bounds;
      } else {
        return const RejectedEffect('invalid');
      }
      return PointerEffect(at, action.label, frame);
    case FocusViewport():
      BRect? rect = action.rect;
      if (action.elementId != null) {
        final entry = state.registry[action.elementId];
        if (entry == null) return const RejectedEffect('unknown_id');
        rect = state.elements.where((e) => e.id == action.elementId).firstOrNull?.bounds ?? entry.rect;
      } else if (rect == null && action.center != null) {
        final c = BoardGeometry.clampPoint(action.center!);
        if (c == null) return const RejectedEffect('invalid');
        final zoom = (action.zoom ?? 1).clamp(ToolLimits.minZoom, ToolLimits.maxZoom).toDouble();
        rect = BRect.fromXYWH(
          c.x - BoardSpec.width / zoom / 2,
          c.y - BoardSpec.height / zoom / 2,
          BoardSpec.width / zoom,
          BoardSpec.height / zoom,
        );
      }
      final clamped = rect == null ? null : BoardGeometry.clampRect(rect);
      if (clamped == null) return const RejectedEffect('invalid');
      return CameraEffect(clamped);
  }
}

ActionEffect _edit(EditTutorElement a, BoardState state, int turn) {
  final entry = state.registry[a.elementId];
  final current = state.elements.where((e) => e.id == a.elementId).firstOrNull;
  if (entry == null || current == null) return const RejectedEffect('unknown_id');
  if (!a.changesGeometry && !a.changesContent) return const RejectedEffect('invalid');
  if (!current.hasRect) return const RejectedEffect('invalid'); // landmarks have no rectangle of their own
  final old = current.bounds;
  BRect? rect;
  if (a.changesGeometry) {
    rect = BoardGeometry.clampRect(
      BRect.fromXYWH(a.x ?? old.left, a.y ?? old.top, a.width ?? old.width, a.height ?? old.height),
    );
    if (rect == null) return const RejectedEffect('invalid');
  }
  final target = rect ?? old;
  int? colorOf(BoardColor? c) => c?.code;
  BoardElement? replacement;
  bool mismatch = false;
  switch (current) {
    case TextElement():
      if (a.latex != null ||
          a.svg != null ||
          a.expression != null ||
          a.expressions != null ||
          a.xMin != null ||
          a.xMax != null ||
          a.yMin != null ||
          a.yMax != null) {
        mismatch = true;
      } else if (a.text != null || a.size != null || a.color != null) {
        replacement = TextElement(
          id: current.id,
          origin: Origin.tutor,
          rect: target,
          text: a.text ?? current.text,
          size: a.size ?? current.size,
          argb: colorOf(a.color) ?? current.argb,
        );
      }
    case MathElement():
      if (a.text != null ||
          a.svg != null ||
          a.expression != null ||
          a.expressions != null ||
          a.xMin != null ||
          a.xMax != null ||
          a.yMin != null ||
          a.yMax != null) {
        mismatch = true;
      } else if (a.latex != null || a.size != null || a.color != null) {
        replacement = MathElement(
          id: current.id,
          origin: Origin.tutor,
          rect: target,
          latex: a.latex ?? current.latex,
          size: a.size ?? current.size,
          argb: colorOf(a.color) ?? current.argb,
        );
      }
    case SvgElement():
      if (a.text != null ||
          a.latex != null ||
          a.expression != null ||
          a.expressions != null ||
          a.size != null ||
          a.color != null ||
          a.xMin != null ||
          a.xMax != null ||
          a.yMin != null ||
          a.yMax != null) {
        mismatch = true;
      } else if (a.svg != null) {
        replacement = SvgElement(id: current.id, origin: Origin.tutor, rect: target, svg: a.svg!);
      }
    case PlotElement():
      if (a.text != null || a.latex != null || a.svg != null || a.size != null) {
        mismatch = true;
      } else if (a.expression != null ||
          a.expressions != null ||
          a.xMin != null ||
          a.xMax != null ||
          a.yMin != null ||
          a.yMax != null ||
          a.color != null) {
        final specs = a.expressions ?? (a.expression == null ? null : [PlotSeriesSpec(expression: a.expression!)]);
        if (specs != null && specs.any((s) => PlotExpression.parse(s.expression) == null)) {
          return const RejectedEffect('bad_expression');
        }
        // New functions replace the old ones; a colour alone recolours the first function.
        final series = specs == null
            ? null
            : _seriesOf([
                for (var i = 0; i < specs.length; i++)
                  PlotSeriesSpec(
                    expression: specs[i].expression,
                    color: specs[i].color ?? (i == 0 ? a.color : null),
                    label: specs[i].label,
                  ),
              ], a.color ?? BoardColor.fromCode(current.argb) ?? BoardColor.ink);
        replacement = PlotElement(
          id: current.id,
          origin: Origin.tutor,
          rect: target,
          expression: series?.first.expression ?? current.expression,
          xMin: a.xMin ?? current.xMin,
          xMax: a.xMax ?? current.xMax,
          yMin: a.yMin ?? current.yMin,
          yMax: a.yMax ?? current.yMax,
          argb: series?.first.argb ?? colorOf(a.color) ?? current.argb,
          label: series == null ? current.label : series.first.label,
          extra: series == null ? current.extra : series.skip(1).toList(),
        );
      }
    default:
      return const RejectedEffect('invalid');
  }
  if (mismatch) return const RejectedEffect('field_mismatch');
  if (rect == null && replacement == null) return const RejectedEffect('invalid');
  return OpsEffect(
    [EditElement(current.id, rect: replacement == null ? rect : null, replacement: replacement)],
    frame: target,
    revealIds: [current.id],
    reveal: _fast,
  );
}
