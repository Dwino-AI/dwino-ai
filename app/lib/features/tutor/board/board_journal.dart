// ignore_for_file: prefer_initializing_formals
// Autosave of the board as `board_ops` events and periodic checkpoints (Requirement 20.7, 21.7, Property 7).
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dwino_ai/core/constants.dart';
import 'package:dwino_ai/core/data/converters/blob_splitter.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/features/tutor/board/checkpoint_codec.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';

/// Collects the ops applied to a board and writes them with batched events.
///
/// * Timer-driven flushes are at least [flushInterval] apart while ops arrive.
/// * [flushNow] (pause, leaving the screen) writes immediately and takes a checkpoint.
/// * A checkpoint also follows [checkpointEveryOps] ops, or [checkpointEvery] of continuous change.
///
/// Undo and redo are stored as the delta they caused, because history is not part of a checkpoint.
class BoardJournal {
  static const Duration defaultFlushInterval = Duration(seconds: 5);
  static const Duration checkpointEvery = Duration(minutes: 5);
  static const int checkpointEveryOps = 200;

  final SessionEventWriter _writer;
  final Stream<BoardOp> _applied;

  /// The board as last committed (not an eraser preview) and its camera.
  final BoardState Function() _committed;
  final StoredViewport Function() _viewport;
  final DateTime Function() _now;
  final Future<Uint8List> Function(BoardState state, StoredViewport viewport) _encode;

  /// Minimum time between timer-driven flushes.
  final Duration flushInterval;
  final Random _random;

  StreamSubscription<BoardOp>? _sub;
  Timer? _timer;
  BoardState _previous;
  final List<BoardOp> _buffer = [];
  int? _fromRevision;
  int _toRevision = 0;
  int _opsSinceCheckpoint = 0;
  DateTime? _changingSince;
  bool _checkpointDue = false;
  int _failures = 0;
  Future<void> _inFlight = Future.value();
  bool _disposed = false;

  /// Called with a code when a write fails. The ops stay buffered and are retried.
  void Function(Object error)? onWriteError;

  BoardJournal({
    required SessionEventWriter writer,
    required Stream<BoardOp> applied,
    required BoardState Function() committed,
    required StoredViewport Function() viewport,
    DateTime Function()? now,
    Random? random,
    this.flushInterval = defaultFlushInterval,
    Future<Uint8List> Function(BoardState state, StoredViewport viewport)? encode,
  }) : _writer = writer,
       _applied = applied,
       _committed = committed,
       _viewport = viewport,
       _now = now ?? DateTime.now,
       _random = random ?? Random(),
       _encode = encode ?? CheckpointCodec.encode,
       _previous = committed() {
    _sub = _applied.listen(_onOp);
  }

  /// Ops waiting to be written.
  int get pending => _buffer.length;

  void _onOp(BoardOp op) {
    if (_disposed) return;
    final after = _committed();
    final BoardOp stored = switch (op) {
      Undo() || Redo() => _previous.deltaTo(after),
      _ => op,
    };
    _fromRevision ??= after.revision - 1;
    _toRevision = after.revision;
    _previous = after;
    if (stored is ApplyDelta && stored.isEmpty) return;
    _buffer.add(stored);
    _opsSinceCheckpoint++;
    _changingSince ??= _now();
    if (_opsSinceCheckpoint >= checkpointEveryOps || _now().difference(_changingSince!) >= checkpointEvery) {
      _checkpointDue = true;
    }
    _timer ??= Timer(flushInterval, () {
      _timer = null;
      unawaited(_flush(checkpoint: false));
    });
  }

  /// Writes everything now and takes a checkpoint. Completes when the write is in the local cache (a server
  /// rejection later puts the ops back in the buffer), or fails when it could not be issued.
  Future<void> flushNow() {
    _timer?.cancel();
    _timer = null;
    return _flush(checkpoint: true);
  }

  Future<void> _flush({required bool checkpoint}) {
    // Serialise flushes so two never overlap.
    final run = _inFlight.then((_) => _doFlush(checkpoint: checkpoint));
    _inFlight = run.catchError((Object _) {});
    return run;
  }

  Future<void> _doFlush({required bool checkpoint}) async {
    if (_disposed && _buffer.isEmpty) return;
    final wantCheckpoint = (checkpoint || _checkpointDue) && (_buffer.isNotEmpty || _opsSinceCheckpoint > 0);
    if (_buffer.isEmpty && !wantCheckpoint) return;

    final ops = List<BoardOp>.of(_buffer);
    final from = _fromRevision ?? _toRevision;
    final to = _toRevision;
    // Snapshot synchronously so the checkpoint matches exactly the ops taken from the buffer.
    final snapshotState = wantCheckpoint ? _committed() : null;
    final snapshotViewport = wantCheckpoint ? _viewport() : null;
    _buffer.clear();
    _fromRevision = null;

    try {
      final groups = <List<EventPayload>>[];
      if (ops.isNotEmpty) {
        groups.add([
          EventPayload.boardOps(ops: [for (final o in ops) o.toJson()], fromRevision: from, toRevision: to),
        ]);
      }
      int? checkpointGroup;
      if (snapshotState != null) {
        final bytes = await _encode(snapshotState, snapshotViewport!);
        final parts = BlobSplitter.split(bytes, maxPartBytes: kMaxBinaryFieldBytes);
        checkpointGroup = groups.length;
        groups.add([
          for (var i = 0; i < parts.length; i++)
            EventPayload.boardCheckpoint(part: i, parts: parts.length, data: parts[i]),
        ]);
      }
      final pending = _writer.append(groups, checkpointGroup: checkpointGroup);
      await pending.issued;
      if (snapshotState != null) {
        _opsSinceCheckpoint = _buffer.length;
        _checkpointDue = false;
        _changingSince = _buffer.isEmpty ? null : _now();
      }
      // The write is in the local cache now; the server acknowledges it whenever it is reachable.
      unawaited(
        pending.acked.then((_) => _failures = 0, onError: (Object e) {
          _requeue(ops, from, e);
        }),
      );
    } on Object catch (e) {
      _requeue(ops, from, e);
      rethrow;
    }
  }

  /// Keeps rejected ops, in order, in front of anything that arrived meanwhile, and retries with backoff.
  void _requeue(List<BoardOp> ops, int from, Object error) {
    if (ops.isEmpty && _opsSinceCheckpoint == 0) return;
    _buffer.insertAll(0, ops);
    _fromRevision = from;
    _failures++;
    onWriteError?.call(error);
    if (_disposed) return;
    _timer ??= Timer(flushInterval + Backoff.background.delay(_failures, _random), () {
      _timer = null;
      unawaited(_flush(checkpoint: false));
    });
  }

  /// Stops listening. Pending ops are written first when [flush] is true.
  Future<void> dispose({bool flush = true}) async {
    _timer?.cancel();
    _timer = null;
    await _sub?.cancel();
    _sub = null;
    if (flush) {
      try {
        await _flush(checkpoint: true);
      } on Object {
        // Offline or lease lost: the board is still in the Firestore cache or offered as discard or save.
      }
    }
    _disposed = true;
  }
}
