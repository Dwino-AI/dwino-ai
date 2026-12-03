// The board canvas: layered rendering, drawing, pan and zoom (Requirement 21).
import 'dart:async';
import 'dart:math' as math;

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_overlays.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/rich_element_view.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Committed layer (repaints only when the board revision changes) under a live-stroke layer (repaints per
/// accepted point). One pointer draws; two pointers pan and zoom; the wheel and trackpad pinch zoom.
class BoardView extends StatefulWidget {
  final BoardController controller;

  /// Elements fading in and the Tutor's pointer. Absent when nothing animates (tests, read-only views).
  final BoardOverlays? overlays;
  const BoardView({super.key, required this.controller, this.overlays});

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

  /// Holds on the camera (Requirement 24.9): one while a pointer is down or a trackpad gesture runs, one during a
  /// burst of wheel or pinch signals (which have no end event, so it ends after [_wheelQuiet] without one).
  static const Duration _wheelQuiet = Duration(milliseconds: 300);
  bool _trackpad = false;
  bool _touchHold = false;
  Timer? _wheelHold;

  BoardController get _c => widget.controller;

  void _syncTouchHold() {
    final hold = _pointers.isNotEmpty || _trackpad;
    if (hold == _touchHold) return;
    _touchHold = hold;
    hold ? _c.viewport.holdByUser() : _c.viewport.releaseByUser();
  }

  void _holdForWheel() {
    if (_wheelHold == null) _c.viewport.holdByUser();
    _wheelHold?.cancel();
    _wheelHold = Timer(_wheelQuiet, () {
      _wheelHold = null;
      _c.viewport.releaseByUser();
    });
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    if (old.controller.viewport != widget.controller.viewport) _releaseHolds(old.controller);
  }

  @override
  void dispose() {
    _releaseHolds(_c);
    super.dispose();
  }

  void _releaseHolds(BoardController c) {
    if (_touchHold) c.viewport.releaseByUser();
    if (_wheelHold != null) c.viewport.releaseByUser();
    _touchHold = false;
    _wheelHold?.cancel();
    _wheelHold = null;
  }

  Pt _toBoard(Offset local) => _c.transformFor(_size).toBoard(local);

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    _syncTouchHold();
    if (_pointers.length == 1) {
      final mouse = e.kind == PointerDeviceKind.mouse;
      final middle = mouse && (e.buttons & kMiddleMouseButton) != 0;
      // A mouse draws with its primary button only; a right click must not leave ink behind.
      final primary = !mouse || (e.buttons & kPrimaryMouseButton) != 0;
      if (middle || _c.tool.value == BoardTool.pan) {
        _panning = true;
      } else if (primary && !_c.readOnly.value) {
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
    _syncTouchHold();
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(e, (event) {
        _holdForWheel();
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
        _holdForWheel();
        final scale = event as PointerScaleEvent;
        _c.viewport.zoomBy(scale.scale, scale.localPosition, _size);
      });
    }
  }

  void _trackpadStart(PointerPanZoomStartEvent e) {
    _lastTrackpadScale = 1;
    _lastTrackpadPan = Offset.zero;
    _trackpad = true;
    _syncTouchHold();
  }

  void _trackpadEnd(PointerPanZoomEndEvent e) {
    _trackpad = false;
    _syncTouchHold();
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
                onPointerPanZoomEnd: _trackpadEnd,
                child: ClipRect(
                  child: ColoredBox(
                    color: colors.surfaceSunken,
                    // The paper is built once and only transformed on pan and zoom.
                    child: ListenableBuilder(
                      listenable: _c.viewport,
                      builder: (context, paper) => Transform(transform: _c.transformFor(_size).matrix, child: paper),
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: BoardSpec.width,
                        maxWidth: BoardSpec.width,
                        minHeight: BoardSpec.height,
                        maxHeight: BoardSpec.height,
                        child: _BoardPaper(controller: _c, overlays: widget.overlays),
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
  final BoardOverlays? overlays;
  const _BoardPaper({required this.controller, this.overlays});

  /// Consecutive strokes are painted in batches of at most this many, each its own layer, so a new stroke repaints
  /// only the last batch instead of all the ink on the board.
  static const int _batchSize = 32;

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
        if (batch.length == _batchSize) flush();
      } else {
        flush();
        final reveal = overlays?.reveal;
        out.add(RichElementView(key: ValueKey(e.id), element: e, reveal: reveal));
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
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: BoardGridPainter(colors.boardInk.withValues(alpha: 0.16))),
              ),
            ),
            // While the eraser is dragged, its preview is shown in place of the board.
            ListenableBuilder(
              listenable: Listenable.merge([controller.state, controller.erasePreview]),
              builder: (context, _) => Stack(
                fit: StackFit.expand,
                children: _layers(controller.erasePreview.value ?? controller.state.value, BoardInkPalette.of(colors)),
              ),
            ),
            if (overlays != null) _PointerLayer(pointer: overlays!.pointer),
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

/// The Tutor's pointer: a ring with an optional label, drawn over the elements and under the live stroke.
class _PointerLayer extends StatelessWidget {
  final ValueListenable<TutorPointer?> pointer;
  const _PointerLayer({required this.pointer});

  static const double _ring = 56;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ValueListenableBuilder<TutorPointer?>(
      valueListenable: pointer,
      builder: (context, p, _) {
        if (p == null) return const SizedBox.shrink();
        return Positioned(
          left: p.at.x - _ring / 2,
          top: p.at.y - _ring / 2,
          child: IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _ring,
                  height: _ring,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.brand.withValues(alpha: 0.2),
                    border: Border.all(color: colors.brand, width: 4),
                  ),
                ),
                if (p.label != null && p.label!.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: colors.brand, borderRadius: BorderRadius.circular(8)),
                    child: Text(p.label!, style: TextStyle(color: colors.onBrand, fontSize: 28)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
