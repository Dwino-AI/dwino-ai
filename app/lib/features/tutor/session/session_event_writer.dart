// ignore_for_file: prefer_initializing_formals
// Allocates sequence numbers and appends Session_Events in order for one open session (Requirement 20).
import 'dart:async';

import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';

/// The single writer of a session on this device (the writer lease guarantees there is no other). Appends run one
/// at a time, in call order. Events of one group share a sequence number, so a Student_Turn's metadata and its
/// video part land together.
class SessionEventWriter {
  static const int _maxConflictRetries = 3;

  final EventRepository _events;
  final String sessionId;
  final String ownerId;
  final String deviceId;

  /// Time since the session started, stored as `t` for display and Replay.
  final Duration Function() _sinceStart;

  int _last;
  bool _needsResync;
  Future<void> _tail = Future.value();

  /// [lastSeq] is the session's `lastSeq`. Pass [resync] after a lease take-over, when another device may have
  /// written since.
  SessionEventWriter({
    required EventRepository events,
    required this.sessionId,
    required this.ownerId,
    required this.deviceId,
    required Duration Function() sinceStart,
    int lastSeq = 0,
    bool resync = false,
  }) : _events = events,
       _sinceStart = sinceStart,
       _last = lastSeq,
       _needsResync = resync;

  /// The newest sequence number handed out.
  int get lastSeq => _last;

  /// Appends [groups], each group sharing one new sequence number, and returns those numbers in order.
  /// [checkpointGroup] is the index of the `board_checkpoint` group: the session's `checkpointSeq` moves to it in
  /// the same batch. On failure nothing is assumed committed and the next call re-reads the highest stored number.
  Future<List<int>> append(List<List<EventPayload>> groups, {int? checkpointGroup}) {
    if (groups.isEmpty) return Future.value(const []);
    final done = Completer<List<int>>();
    _tail = _tail.then((_) async {
      try {
        done.complete(await _write(groups, checkpointGroup));
      } on Object catch (e, s) {
        done.completeError(e, s);
      }
    });
    return done.future;
  }

  Future<List<int>> _write(List<List<EventPayload>> groups, int? checkpointGroup) async {
    for (var attempt = 0;; attempt++) {
      if (_needsResync) {
        _last = await _events.highestSeq(sessionId);
        _needsResync = false;
      }
      final seqs = [for (var i = 0; i < groups.length; i++) _last + 1 + i];
      try {
        for (var start = 0; start < groups.length; start += EventRepository.maxSeqAdvance) {
          final end = (start + EventRepository.maxSeqAdvance).clamp(0, groups.length);
          final checkpoint = checkpointGroup != null && checkpointGroup >= start && checkpointGroup < end
              ? seqs[checkpointGroup]
              : null;
          await _events.appendBatch(
            sessionId: sessionId,
            events: [
              for (var g = start; g < end; g++)
                for (final payload in groups[g]) _event(seqs[g], payload),
            ],
            checkpointSeq: checkpoint,
          );
          _last = seqs[end - 1];
        }
        return seqs;
      } on SeqConflictException {
        _needsResync = true;
        if (attempt >= _maxConflictRetries) rethrow;
      } on Object {
        _needsResync = true;
        rethrow;
      }
    }
  }

  SessionEvent _event(int seq, EventPayload payload) {
    final id = switch (payload) {
      TurnVideoPayload(:final part) || BoardCheckpointPayload(:final part) => EventId.heavy(seq, part),
      _ => EventId.meta(seq),
    };
    return SessionEvent(
      id: id,
      ownerId: ownerId,
      deviceId: deviceId,
      seq: seq,
      t: _sinceStart().inMilliseconds,
      payload: payload,
    );
  }
}
