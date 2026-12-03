// ignore_for_file: prefer_initializing_formals
// Renders the committed board straight to pixels for the Tutor to see (Requirement 23.1, 40, design: capture
// renderer). No widget screenshot is taken: elements are painted onto a PictureRecorder canvas.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// One captured frame: raw RGBA, [BoardCapture.width] by [BoardCapture.height].
final class CapturedFrame {
  final Uint8List rgba;
  final int revision;

  /// True when the board had not changed and the previous pixels were returned without rendering.
  final bool reused;
  const CapturedFrame(this.rgba, this.revision, {required this.reused});
}

class BoardCapture {
  /// The capture size: the board scaled by 720/1600, long side 720 px (below the 800 px cap of Requirement 23.1).
  static const int width = 720;
  static const int height = 540;
  static const int frameBytes = width * height * 4;
  static const double scale = width / BoardSpec.width;

  /// The committed board (not an eraser preview).
  final BoardState Function() _source;
  final Color paper;
  final BoardInkPalette palette;
  Color get ink => palette.ink;
  final PlotCache _plots = PlotCache();
  final Map<String, PictureInfo> _svgs = {};

  CapturedFrame? _last;
  bool _disposed = false;

  BoardCapture({required BoardState Function() source, required this.paper, required this.palette}) : _source = source;

  /// Renders the board, or returns the previous frame when its revision has not changed.
  Future<CapturedFrame> frame() async {
    final state = _source();
    final previous = _last;
    if (previous != null && previous.revision == state.revision) {
      return CapturedFrame(previous.rgba, previous.revision, reused: true);
    }
    await _loadSvgs(state);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1.0 * width, 1.0 * height), Paint()..color = paper);
    canvas.scale(scale);
    canvas.clipRect(const Rect.fromLTWH(0, 0, BoardSpec.width, BoardSpec.height));
    _paintElements(canvas, state);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw StateError('capture_failed');
      final frame = CapturedFrame(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), state.revision, reused: false);
      _last = frame;
      return frame;
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  Future<void> _loadSvgs(BoardState state) async {
    final live = <String>{};
    for (final e in state.elements) {
      if (e is! SvgElement) continue;
      final key = '${e.id}:${e.svg.hashCode}';
      live.add(key);
      if (_svgs.containsKey(key)) continue;
      try {
        _svgs[key] = await vg.loadPicture(SvgStringLoader(e.svg), null);
      } on Object {
        // An SVG that does not load is left out of the frame, as it is on screen.
      }
    }
    for (final key in _svgs.keys.where((k) => !live.contains(k)).toList()) {
      _svgs.remove(key)?.picture.dispose();
    }
  }

  void _paintElements(Canvas canvas, BoardState state) {
    const boardSize = Size(BoardSpec.width, BoardSpec.height);
    var batch = <InkStroke>[];
    void flush() {
      if (batch.isNotEmpty) StrokesPainter(batch, palette).paint(canvas, boardSize);
      batch = <InkStroke>[];
    }

    for (final e in state.elements) {
      switch (e) {
        case InkStroke():
          batch.add(e);
          continue;
        case TextElement():
          flush();
          _paintText(canvas, e.rect, e.text, e.size, resolveBoardColor(e.argb, palette));
        case MathElement():
          flush();
          // LaTeX cannot be laid out without a widget tree, so the frame carries its source text.
          _paintText(canvas, e.rect, e.latex, e.size, resolveBoardColor(e.argb, palette));
        case SvgElement():
          flush();
          final info = _svgs['${e.id}:${e.svg.hashCode}'];
          if (info != null) _paintSvg(canvas, e.rect, info);
        case PlotElement():
          flush();
          final geometry = _plots.get(e);
          if (geometry != null) {
            canvas
              ..save()
              ..clipRect(Rect.fromLTRB(e.rect.left, e.rect.top, e.rect.right, e.rect.bottom))
              ..translate(e.rect.left, e.rect.top);
            PlotPainter(
              geometry,
              resolveBoardColor(e.argb, palette),
              ink.withValues(alpha: 0.5),
              extraColors: [for (final s in e.extra) resolveBoardColor(s.argb, palette)],
              labels: [for (final s in e.series) s.label],
            ).paint(canvas, Size(e.rect.width, e.rect.height));
            canvas.restore();
          }
        case LandmarkElement():
          flush();
          LandmarkPainter(e, resolveBoardColor(e.argb, palette), ink).paint(canvas, boardSize);
      }
    }
    flush();
  }

  void _paintText(Canvas canvas, BRect rect, String text, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, height: 1.25, color: color)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom));
    painter.paint(canvas, Offset(rect.left, rect.top));
    canvas.restore();
    painter.dispose();
  }

  void _paintSvg(Canvas canvas, BRect rect, PictureInfo info) {
    if (info.size.isEmpty) return;
    final fit = (rect.width / info.size.width).clamp(0.0, rect.height / info.size.height);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom))
      ..translate(rect.left + (rect.width - info.size.width * fit) / 2, rect.top + (rect.height - info.size.height * fit) / 2)
      ..scale(fit)
      ..drawPicture(info.picture)
      ..restore();
  }

  /// Releases cached SVG pictures. The capture cannot be used afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final info in _svgs.values) {
      info.picture.dispose();
    }
    _svgs.clear();
    _last = null;
  }
}
