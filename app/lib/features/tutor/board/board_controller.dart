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

/// Fixed sizes of the drawing tools, in board units.
abstract final class BoardTools {
  static const double penWidth = 4;
  static const double eraserRadius = 18;

  /// Points closer than this to the previous point are dropped (design: render performance).
  static const double minPointDistance = 1.5;
}

/// A stroke, line or eraser path that the Student is drawing right now.
@immutable
final class LiveStroke {
  final BoardTool tool;
  final List<Pt> points;
  final int argb;
  const LiveStroke(this.tool, this.points, this.argb);
}

class BoardController {
  final ValueNotifier<BoardState> state;
  final ValueNotifier<BoardTool> tool = ValueNotifier(BoardTool.pen);
  final ValueNotifier<int> color = ValueNotifier(BoardColor.ink.code);
  final ValueNotifier<LiveStroke?> live = ValueNotifier(null);
  final ViewportController viewport = ViewportController();

  /// Drawing is off while the session is read-only (lease lost, newer schema).
  final ValueNotifier<bool> readOnly = ValueNotifier(false);

  final StreamController<BoardOp> _applied = StreamController<BoardOp>.broadcast(sync: true);
  final StreamController<void> _inkStarted = StreamController<void>.broadcast(sync: true);
  final StreamController<BoardOp> _studentApplied = StreamController<BoardOp>.broadcast(sync: true);
  final String _idPrefix;
  int _counter = 0;

  /// The state before an eraser drag started, while the drag is previewed.
  BoardState? _eraseBase;
  List<Pt> _erasePath = const [];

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
  BoardState get committedState => _eraseBase ?? state.value;

  bool get canUndo => state.value.canUndo;
  bool get canRedo => state.value.canRedo;

  void undo() {
    if (!readOnly.value) _applyStudent(const Undo());
  }

  void redo() {
    if (!readOnly.value) _applyStudent(const Redo());
  }

  void clear() {
    if (!readOnly.value) _applyStudent(const Clear());
  }

  // --- Student input, in board units -----------------------------------------------------------------------

  void beginStroke(Pt at) {
    if (readOnly.value) return;
    final p = BoardGeometry.clampPoint(at);
    if (p == null) return;
    final t = tool.value;
    live.value = LiveStroke(t, [p], color.value);
    _inkStarted.add(null);
    if (t == BoardTool.eraser) {
      _eraseBase = state.value;
      _erasePath = [p];
      _previewErase();
    }
  }

  void extendStroke(Pt at) {
    final current = live.value;
    if (current == null) return;
    final p = BoardGeometry.clampPoint(at);
    if (p == null) return;
    final points = current.points;
    if (current.tool == BoardTool.line) {
      live.value = LiveStroke(current.tool, [points.first, p], current.argb);
      return;
    }
    final last = points.last;
    final dx = p.x - last.x, dy = p.y - last.y;
    if (dx * dx + dy * dy < BoardTools.minPointDistance * BoardTools.minPointDistance) return;
    live.value = LiveStroke(current.tool, [...points, p], current.argb);
    if (current.tool == BoardTool.eraser) {
      _erasePath = [..._erasePath, p];
      _previewErase();
    }
  }

  /// Finishes the drag and commits it as one undoable step.
  void endStroke() {
    final current = live.value;
    live.value = null;
    if (current == null) return;
    switch (current.tool) {
      case BoardTool.pen:
        _applyStudent(AddStroke(_stroke(current.points, current.argb)));
      case BoardTool.line:
        if (current.points.length == 2 && current.points[0] != current.points[1]) {
          _applyStudent(AddStroke(_stroke(current.points, current.argb)));
        }
      case BoardTool.eraser:
        final base = _eraseBase;
        _eraseBase = null;
        if (base == null) return;
        state.value = base;
        final op = Eraser.eraseBoard(base, _erasePath, BoardTools.eraserRadius);
        _erasePath = const [];
        if (op != null) _applyStudent(op);
      case BoardTool.pan:
        break;
    }
  }

  /// Drops the drag without changing the board (a second finger arrived, or the pointer was cancelled).
  void cancelStroke() {
    live.value = null;
    final base = _eraseBase;
    if (base != null) state.value = base;
    _eraseBase = null;
    _erasePath = const [];
  }

  void _previewErase() {
    final base = _eraseBase;
    if (base == null) return;
    final op = Eraser.eraseBoard(base, _erasePath, BoardTools.eraserRadius);
    state.value = op == null ? base : base.apply(op);
  }

  InkStroke _stroke(List<Pt> points, int argb) => InkStroke(
    id: _newId(),
    origin: Origin.student,
    points: List.unmodifiable(points),
    argb: argb,
    width: BoardTools.penWidth,
  );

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
    live.dispose();
    readOnly.dispose();
    viewport.dispose();
    _applied.close();
    _inkStarted.close();
    _studentApplied.close();
  }
}
