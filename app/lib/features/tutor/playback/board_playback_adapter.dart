// ignore_for_file: prefer_initializing_formals
// Connects the playback engine to the live board: ops, the camera, reveal animations and the pointer (design
// "Playback engine"). The engine stays pure Dart; this adapter is the Flutter side of [PlaybackBoard].
import 'dart:async';

import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_overlays.dart';
import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:flutter/animation.dart';

class BoardPlaybackAdapter implements PlaybackBoard {
  final BoardController board;
  final CameraDirector camera;
  final BoardOverlays overlays;
  final TickerProvider _vsync;
  final bool Function() _reducedMotion;
  final Set<_Reveal> _running = {};

  BoardPlaybackAdapter({
    required this.board,
    required this.camera,
    required this.overlays,
    required TickerProvider vsync,
    bool Function()? reducedMotion,
  }) : _vsync = vsync,
       _reducedMotion = reducedMotion ?? (() => false);

  @override
  BoardState get state => board.committedState;

  @override
  SkipReason? apply(BoardOp op) => board.apply(op);

  @override
  void beginReply() => camera.beginReply();

  @override
  Future<void> frame(BRect rect) => camera.frame(rect);

  @override
  Future<void> reveal(List<String> ids, Duration duration) {
    if (_reducedMotion() || duration <= Duration.zero) return Future.value();
    final r = _Reveal(this, ids, duration);
    _running.add(r);
    return r.run();
  }

  @override
  void showPointer(Pt at, String? label) => overlays.pointer.value = TutorPointer(at, label);

  @override
  void clearPointer() => overlays.pointer.value = null;

  /// Stops the camera and every reveal where they are. Revealed elements show in full.
  @override
  void freeze() {
    camera.cancel();
    for (final r in _running.toList()) {
      r.finish();
    }
  }

  void dispose() {
    freeze();
    overlays.pointer.value = null;
  }

  void _setOpacity(Iterable<String> ids, double? value) {
    final next = {...overlays.reveal.value};
    for (final id in ids) {
      if (value == null) {
        next.remove(id);
      } else {
        next[id] = value;
      }
    }
    overlays.reveal.value = next;
  }
}

class _Reveal {
  final BoardPlaybackAdapter _owner;
  final List<String> _ids;
  final Duration _duration;
  final Completer<void> _done = Completer<void>();
  AnimationController? _controller;

  _Reveal(this._owner, this._ids, this._duration);

  Future<void> run() {
    final c = _controller = AnimationController(vsync: _owner._vsync, duration: _duration);
    _owner._setOpacity(_ids, 0);
    c.addListener(() => _owner._setOpacity(_ids, Curves.easeOut.transform(c.value)));
    c.forward().whenComplete(finish);
    return _done.future;
  }

  void finish() {
    if (_done.isCompleted) return;
    _owner._running.remove(this);
    _owner._setOpacity(_ids, null);
    _controller?.dispose();
    _controller = null;
    _done.complete();
  }
}
