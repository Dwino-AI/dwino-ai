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

  /// Reads the highest stored number before the next append. Call it when the writer role was lost and regained, since
  /// another device may have written meanwhile.
  void resync() => _needsResync = true;

  /// The newest sequence number handed out.
  int get lastSeq => _last;

  /// Appends [groups], each group sharing one new sequence number. [checkpointGroup] is the index of the
  /// `board_checkpoint` group: the session's `checkpointSeq` moves to it in the same batch.
  ///
  /// Writes are issued in call order without waiting for the server: the Firestore offline cache applies them
  /// locally at once and uploads them in order, so drawing offline keeps queuing (Requirement 34.2). [PendingAppend]
  /// tells when the write is issued (it is then in the local cache) and when the server acknowledged it. After a
  /// rejected write, the next append re-reads the highest stored number.
  PendingAppend append(List<List<EventPayload>> groups, {int? checkpointGroup}) {
    if (groups.isEmpty) return PendingAppend._(Future.value(const []), Future.value());
    final issued = Completer<List<int>>();
    final acked = Completer<void>();
    _tail = _tail.then((_) async {
      try {
        if (_needsResync) {
          _last = await _events.highestSeq(sessionId);
          _needsResync = false;
        }
        final seqs = [for (var i = 0; i < groups.length; i++) _last + 1 + i];
        final acks = <Future<void>>[];
        for (var start = 0; start < groups.length; start += EventRepository.maxSeqAdvance) {
          final end = (start + EventRepository.maxSeqAdvance).clamp(0, groups.length);
          final checkpoint = checkpointGroup != null && checkpointGroup >= start && checkpointGroup < end
              ? seqs[checkpointGroup]
              : null;
          acks.add(
            _events.appendBatch(
              sessionId: sessionId,
              events: [
                for (var g = start; g < end; g++)
                  for (final payload in groups[g]) _event(seqs[g], payload),
              ],
              checkpointSeq: checkpoint,
            ),
          );
        }
        _last = seqs.last;
        issued.complete(seqs);
        Future.wait(acks).then(
          (_) => acked.complete(),
          onError: (Object e, StackTrace s) {
            _needsResync = true;
            acked.completeError(e, s);
          },
        );
      } on Object catch (e, s) {
        _needsResync = true;
        issued.completeError(e, s);
        acked.completeError(e, s);
      }
    });
    // Callers that only care about issuance must not see an unhandled acknowledgement error.
    acked.future.ignore();
    return PendingAppend._(issued.future, acked.future);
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

/// A write handed to [SessionEventWriter.append].
final class PendingAppend {
  /// The sequence numbers, once the write is in the local cache.
  final Future<List<int>> issued;

  /// Completes when the server accepted the write, or fails when it was rejected (for example a lost lease).
  final Future<void> acked;

  const PendingAppend._(this.issued, this.acked);
}
