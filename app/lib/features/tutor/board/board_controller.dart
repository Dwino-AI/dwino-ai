// Owns the live board: state, tools, the camera, and the stream of applied ops (Requirement 21).
import 'dart:async';
import 'dart:ui' show Size;

import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/eraser.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/viewport.dart';
import 'package:flutter/foundation.dart';

enum BoardTool { pen, line, eraser, pan }

/// Sizes of the drawing tools, in board units: the defaults and the range the Student can choose from.
abstract final class BoardTools {
  static const double penWidth = 4;
  static const double minPenWidth = 2;
  static const double maxPenWidth = 12;
  static const double eraserRadius = 18;
  static const double minEraserRadius = 8;
  static const double maxEraserRadius = 48;

  /// Points closer than this to the previous point are dropped (design: render performance).
  static const double minPointDistance = 1.5;
}

/// A stroke, line or eraser path that the Student is drawing right now. [width] is the pen width, or the eraser
/// radius for the eraser, as chosen when the drag started.
@immutable
final class LiveStroke {
  final BoardTool tool;
  final List<Pt> points;
  final int argb;
  final double width;
  const LiveStroke(this.tool, this.points, this.argb, {this.width = BoardTools.penWidth});

  LiveStroke withPoints(List<Pt> next) => LiveStroke(tool, next, argb, width: width);
}

class BoardController {
  final ValueNotifier<BoardState> state;
  final ValueNotifier<BoardTool> tool = ValueNotifier(BoardTool.pen);
  final ValueNotifier<int> color = ValueNotifier(BoardColor.ink.code);

  /// Pen and line width, and eraser radius, in board units. A change applies from the next drag.
  final ValueNotifier<double> penWidth = ValueNotifier(BoardTools.penWidth);
  final ValueNotifier<double> eraserRadius = ValueNotifier(BoardTools.eraserRadius);
  final ValueNotifier<LiveStroke?> live = ValueNotifier(null);
  final ViewportController viewport = ViewportController();

  /// Drawing is off while the session is read-only (lease lost, newer schema).
  final ValueNotifier<bool> readOnly = ValueNotifier(false);

  final StreamController<BoardOp> _applied = StreamController<BoardOp>.broadcast(sync: true);
  final StreamController<void> _inkStarted = StreamController<void>.broadcast(sync: true);
  final StreamController<BoardOp> _studentApplied = StreamController<BoardOp>.broadcast(sync: true);
  final String _idPrefix;
  int _counter = 0;

  /// What an eraser drag would leave, shown instead of [state] while the drag lasts. [state] itself only changes when
  /// the drag ends, so Tutor ops that arrive meanwhile are kept and the history sees one step.
  final ValueNotifier<BoardState?> erasePreview = ValueNotifier(null);

  /// The board as the eraser drag has left it so far. Each new path segment is erased from it, so a move costs the
  /// new segment only, however long the drag already is.
  BoardState? _eraseWork;
  Set<String> _eraseStartIds = const {};

  /// The points of the live pen or eraser stroke. Grown in place; [LiveStroke.points] refers to it.
  List<Pt> _livePoints = [];

  BoardController({BoardState initial = const BoardState.empty(), String? idPrefix})
    : state = ValueNotifier(initial),
      _idPrefix = idPrefix ?? DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// Every op that changed the board, in order: Student drawing and ops applied through [apply].
  Stream<BoardOp> get applied => _applied.stream;

  /// Fires when the Student puts the pen down (or erases): the Tutor halts at once (Requirement 24.10).
  Stream<void> get studentInk => _inkStarted.stream;

  /// Ops that the Student's own drawing and history actions changed the board with. Tutor ops are not in it.
  Stream<BoardOp> get studentApplied => _studentApplied.stream;

  SkipReason? _applyStudent(BoardOp op) {
    final why = apply(op);
    if (why == null) _studentApplied.add(op);
    return why;
  }

  String _newId() => 's$_idPrefix-${_counter++}';

  /// Applies an op (Student or Tutor). Returns why it was skipped, or null when it changed the board.
  SkipReason? apply(BoardOp op) {
    final result = state.value.tryApply(op);
    if (result.skipped != null) return result.skipped;
    state.value = result.state;
    _applied.add(op);
    return null;
  }

  /// The board without an eraser preview: what has actually been applied.
  BoardState get committedState => state.value;

  bool get canUndo => state.value.canUndo;
  bool get canRedo => state.value.canRedo;

  /// History actions wait while a drag is in progress: an undo in the middle of an eraser preview would be lost when
  /// the drag ends and puts the pre-drag board back.
  bool get _busy => live.value != null;

  void undo() {
    if (!readOnly.value && !_busy) _applyStudent(const Undo());
  }

  void redo() {
    if (!readOnly.value && !_busy) _applyStudent(const Redo());
  }

  void clear() {
    if (!readOnly.value && !_busy) _applyStudent(const Clear());
  }

  // --- Student input, in board units -----------------------------------------------------------------------

  void beginStroke(Pt at) {
    if (readOnly.value) return;
    final p = BoardGeometry.clampPoint(at);
    if (p == null) return;
    final t = tool.value;
    final width = t == BoardTool.eraser ? eraserRadius.value : penWidth.value;
    _livePoints = [p];
    live.value = LiveStroke(t, _livePoints, color.value, width: width);
    _inkStarted.add(null);
    if (t == BoardTool.eraser) {
      _eraseWork = state.value;
      _eraseStartIds = {for (final e in state.value.elements) e.id};
      _eraseAlong([p], width);
    }
  }

  void extendStroke(Pt at) {
    final current = live.value;
    if (current == null) return;
    final p = BoardGeometry.clampPoint(at);
    if (p == null) return;
    if (current.tool == BoardTool.line) {
      live.value = current.withPoints([current.points.first, p]);
      return;
    }
    final last = _livePoints.last;
    final dx = p.x - last.x, dy = p.y - last.y;
    if (dx * dx + dy * dy < BoardTools.minPointDistance * BoardTools.minPointDistance) return;
    _livePoints.add(p);
    // A new LiveStroke over the same list: listeners are notified without copying the points.
    live.value = current.withPoints(_livePoints);
    if (current.tool == BoardTool.eraser) _eraseAlong([last, p], current.width);
  }

  /// Finishes the drag and commits it as one undoable step.
  void endStroke() {
    final current = live.value;
    live.value = null;
    if (current == null) return;
    switch (current.tool) {
      case BoardTool.pen:
        _applyStudent(AddStroke(_stroke(current.points, current.argb, current.width)));
      case BoardTool.line:
        if (current.points.length == 2 && current.points[0] != current.points[1]) {
          _applyStudent(AddStroke(_stroke(current.points, current.argb, current.width)));
        }
      case BoardTool.eraser:
        final op = _eraseResult();
        _resetErase();
        if (op != null) _applyStudent(op);
      case BoardTool.pan:
        break;
    }
    _livePoints = [];
  }

  /// Drops the drag without changing the board (a second finger arrived, or the pointer was cancelled).
  void cancelStroke() {
    live.value = null;
    _livePoints = [];
    _resetErase();
  }

  void _eraseAlong(List<Pt> segment, double radius) {
    final work = _eraseWork;
    if (work == null) return;
    final op = Eraser.eraseBoard(work, segment, radius);
    if (op == null) return;
    _eraseWork = work.apply(op);
    erasePreview.value = _eraseWork;
  }

  /// The whole drag as one op: the elements it removed from the board as it was when the drag started, and the
  /// pieces of strokes it left.
  ReplaceStrokes? _eraseResult() {
    final work = _eraseWork;
    if (work == null || erasePreview.value == null) return null;
    final kept = {for (final e in work.elements) e.id};
    final removed = [
      for (final id in _eraseStartIds)
        if (!kept.contains(id)) id,
    ];
    final added = [
      for (final e in work.elements)
        if (e is InkStroke && !_eraseStartIds.contains(e.id)) e,
    ];
    if (removed.isEmpty && added.isEmpty) return null;
    return ReplaceStrokes(removedIds: removed, added: added);
  }

  void _resetErase() {
    _eraseWork = null;
    _eraseStartIds = const {};
    erasePreview.value = null;
  }

  InkStroke _stroke(List<Pt> points, int argb, double width) =>
      InkStroke(id: _newId(), origin: Origin.student, points: List.unmodifiable(points), argb: argb, width: width);

  /// Replaces the whole board, for resume. Does not announce an op.
  void restore(BoardState restored) {
    cancelStroke();
    state.value = restored;
  }

  /// Convenience for tests and the camera: current transform for a widget size.
  BoardTransform transformFor(Size size) => BoardTransform(size, viewport.zoom, viewport.center);

  void dispose() {
    state.dispose();
    tool.dispose();
    color.dispose();
    penWidth.dispose();
    eraserRadius.dispose();
    live.dispose();
    erasePreview.dispose();
    readOnly.dispose();
    viewport.dispose();
    _applied.close();
    _inkStarted.close();
    _studentApplied.close();
  }
}
