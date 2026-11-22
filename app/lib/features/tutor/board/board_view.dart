// The board canvas: layered rendering, drawing, pan and zoom (Requirement 21).
import 'dart:math' as math;

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/rich_element_view.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Committed layer (repaints only when the board revision changes) under a live-stroke layer (repaints per
/// accepted point). One pointer draws; two pointers pan and zoom; the wheel and trackpad pinch zoom.
class BoardView extends StatefulWidget {
  final BoardController controller;
  const BoardView({super.key, required this.controller});

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  final Map<int, Offset> _pointers = {};
  Size _size = Size.zero;
  bool _drawing = false;
  bool _panning = false;

  double _lastDistance = 0;
  Offset _lastMid = Offset.zero;
  double _lastTrackpadScale = 1;
  Offset _lastTrackpadPan = Offset.zero;

  BoardController get _c => widget.controller;

  Pt _toBoard(Offset local) => _c.transformFor(_size).toBoard(local);

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 1) {
      final middle = e.kind == PointerDeviceKind.mouse && (e.buttons & kMiddleMouseButton) != 0;
      if (middle || _c.tool.value == BoardTool.pan) {
        _panning = true;
      } else if (!_c.readOnly.value) {
        _drawing = true;
        _c.beginStroke(_toBoard(e.localPosition));
      }
    } else if (_pointers.length == 2) {
      _endDrag(cancel: true);
      _startPinch();
    }
  }

  void _startPinch() {
    final pts = _pointers.values.take(2).toList();
    _lastDistance = (pts[0] - pts[1]).distance;
    _lastMid = (pts[0] + pts[1]) / 2;
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      final pts = _pointers.values.take(2).toList();
      final distance = (pts[0] - pts[1]).distance;
      final mid = (pts[0] + pts[1]) / 2;
      _c.viewport.panBy(mid - _lastMid, _size);
      if (_lastDistance > 0 && distance > 0) _c.viewport.zoomBy(distance / _lastDistance, mid, _size);
      _lastDistance = distance;
      _lastMid = mid;
    } else if (_panning) {
      _c.viewport.panBy(e.localDelta, _size);
    } else if (_drawing) {
      _c.extendStroke(_toBoard(e.localPosition));
    }
  }

  void _endDrag({required bool cancel}) {
    if (_drawing) {
      cancel ? _c.cancelStroke() : _c.endStroke();
    }
    _drawing = false;
    _panning = false;
  }

  void _up(PointerEvent e, {required bool cancel}) {
    if (!_pointers.containsKey(e.pointer)) return;
    if (_pointers.length == 1) _endDrag(cancel: cancel);
    _pointers.remove(e.pointer);
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(e, (event) {
        final scroll = event as PointerScrollEvent;
        final zoomKey = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;
        if (zoomKey) {
          _c.viewport.zoomBy(math.exp(-scroll.scrollDelta.dy / 300), scroll.localPosition, _size);
        } else {
          _c.viewport.panBy(-scroll.scrollDelta, _size);
        }
      });
    } else if (e is PointerScaleEvent) {
      GestureBinding.instance.pointerSignalResolver.register(e, (event) {
        final scale = event as PointerScaleEvent;
        _c.viewport.zoomBy(scale.scale, scale.localPosition, _size);
      });
    }
  }

  void _trackpadStart(PointerPanZoomStartEvent e) {
    _lastTrackpadScale = 1;
    _lastTrackpadPan = Offset.zero;
  }

  void _trackpadUpdate(PointerPanZoomUpdateEvent e) {
    _c.viewport.panBy(e.pan - _lastTrackpadPan, _size);
    if (_lastTrackpadScale > 0 && e.scale > 0) {
      _c.viewport.zoomBy(e.scale / _lastTrackpadScale, e.localPosition, _size);
    }
    _lastTrackpadScale = e.scale;
    _lastTrackpadPan = e.pan;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        _c.viewport.viewSize = _size;
        return Semantics(
          label: context.tr.board.canvasLabel,
          container: true,
          child: ExcludeSemantics(
            child: ValueListenableBuilder<BoardTool>(
              valueListenable: _c.tool,
              builder: (context, tool, child) => MouseRegion(
                cursor: switch (tool) {
                  BoardTool.pan => SystemMouseCursors.grab,
                  BoardTool.eraser => SystemMouseCursors.cell,
                  _ => SystemMouseCursors.precise,
                },
                child: child,
              ),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: (e) => _up(e, cancel: false),
                onPointerCancel: (e) => _up(e, cancel: true),
                onPointerSignal: _signal,
                onPointerPanZoomStart: _trackpadStart,
                onPointerPanZoomUpdate: _trackpadUpdate,
                child: ClipRect(
                  child: ColoredBox(
                    color: colors.surfaceSunken,
                    child: ListenableBuilder(
                      listenable: _c.viewport,
                      builder: (context, _) => Transform(
                        transform: _c.transformFor(_size).matrix,
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: BoardSpec.width,
                          maxWidth: BoardSpec.width,
                          minHeight: BoardSpec.height,
                          maxHeight: BoardSpec.height,
                          child: _BoardPaper(controller: _c),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The 1600×1200 board: paper, committed elements in z-order, then the live stroke.
class _BoardPaper extends StatelessWidget {
  final BoardController controller;
  const _BoardPaper({required this.controller});

  List<Widget> _layers(BoardState state, BoardInkPalette palette) {
    final out = <Widget>[];
    var batch = <InkStroke>[];
    void flush() {
      if (batch.isEmpty) return;
      out.add(
        Positioned.fill(
          key: ValueKey('strokes:${batch.first.id}'),
          child: RepaintBoundary(child: CustomPaint(painter: StrokesPainter(batch, palette))),
        ),
      );
      batch = <InkStroke>[];
    }

    for (final e in state.elements) {
      if (e is InkStroke) {
        batch.add(e);
      } else {
        flush();
        out.add(RichElementView(key: ValueKey(e.id), element: e));
      }
    }
    flush();
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: BoardSpec.width,
      height: BoardSpec.height,
      child: ColoredBox(
        color: colors.boardPaper,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            ValueListenableBuilder<BoardState>(
              valueListenable: controller.state,
              builder: (context, state, _) => Stack(fit: StackFit.expand, children: _layers(state, BoardInkPalette.of(colors))),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: LiveStrokePainter(
                    live: controller.live,
                    palette: BoardInkPalette.of(colors),
                    eraserColor: colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
