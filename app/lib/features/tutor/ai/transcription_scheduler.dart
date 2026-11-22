// ignore_for_file: prefer_initializing_formals
// Transcribes the Student_Turns that fall out of the video window, once each (design "Transcribe-ahead",
// Requirement 25.2 to 25.6, Property 14). Pure Dart: the request itself is injected.
import 'dart:async';
import 'dart:collection';

import 'package:dwino_ai/core/data/models/enums.dart';

/// What the stored metadata says about one Student_Turn.
class TurnTranscriptState {
  final int seq;
  final TranscriptStatus status;
  final String? transcript;
  const TurnTranscriptState(this.seq, this.status, [this.transcript]);
}

/// Runs the transcription request of one turn. Returns the transcript, or null when it failed. Must not throw
/// content into logs.
typedef TranscribeTurn = Future<String?> Function(int seq);

/// Writes the status (and the transcript, when done) to the turn's metadata event.
typedef PersistTranscript = Future<void> Function(int seq, TranscriptStatus status, {String? transcript});

class TranscriptionScheduler {
  final TranscribeTurn _transcribe;
  final PersistTranscript _persist;
  final int Function() _window;

  final Map<int, String> _done = {};
  final Set<int> _inFlight = {}; // queued or running in this run
  final Map<int, int> _failedAtSend = {};
  final Map<int, List<Completer<String?>>> _waiters = {};
  final Queue<int> _queue = Queue();
  final List<int> _requests = []; // every request made, for tests and diagnostics
  int _sends = 0;
  bool _running = false;
  bool _disposed = false;

  TranscriptionScheduler({
    required TranscribeTurn transcribe,
    required PersistTranscript persist,
    required int Function() window,
  }) : _transcribe = transcribe,
       _persist = persist,
       _window = window;

  /// Every turn a request was made for, in order. A turn appears once per attempt.
  List<int> get requested => List.unmodifiable(_requests);

  /// Call when a Student_Turn is sent. [turns] is every Student_Turn of the session, oldest first, the new one
  /// included. Schedules the turns outside the next request's window and the one about to fall out of it, each
  /// at most once: a turn that is queued, running or done is skipped, and a turn that failed is retried only at a
  /// later send.
  void onSend(List<TurnTranscriptState> turns) {
    _sends++;
    _schedule(turns);
  }

  /// Call when a session is resumed: fills in missing transcripts, oldest first, one at a time.
  void backfill(List<TurnTranscriptState> turns) => _schedule(turns);

  void _schedule(List<TurnTranscriptState> turns) {
    if (_disposed) return;
    final sorted = [...turns]..sort((a, b) => a.seq.compareTo(b.seq));
    // Learn finished transcripts from the stored state.
    for (final t in sorted) {
      if (t.status == TranscriptStatus.done && (t.transcript?.isNotEmpty ?? false)) _done[t.seq] = t.transcript!;
    }
    final window = _window();
    final last = sorted.length - window; // index of the oldest turn of the window
    if (last < 0) return;
    for (var i = 0; i <= last; i++) {
      final seq = sorted[i].seq;
      if (_done.containsKey(seq) || _inFlight.contains(seq)) continue;
      final failedAt = _failedAtSend[seq];
      if (failedAt != null && failedAt >= _sends) continue; // retried at a later send
      _inFlight.add(seq);
      _queue.add(seq);
    }
    _pump();
  }

  /// The transcript of [seq] as soon as it is available. Completes at once with the known transcript, or with
  /// null when the turn is not being transcribed. While it is queued or running, completes when it finishes.
  Future<String?> awaitTranscript(int seq) {
    final known = _done[seq];
    if (known != null) return Future.value(known);
    if (!_inFlight.contains(seq)) return Future.value();
    final c = Completer<String?>();
    (_waiters[seq] ??= []).add(c);
    return c.future;
  }

  void _pump() {
    if (_running) return;
    _running = true;
    unawaited(_run());
  }

  Future<void> _run() async {
    while (_queue.isNotEmpty && !_disposed) {
      final seq = _queue.removeFirst();
      _requests.add(seq);
      unawaited(_persist(seq, TranscriptStatus.pending).catchError((Object _) {}));
      String? text;
      try {
        text = await _transcribe(seq);
      } on Object {
        text = null;
      }
      if (_disposed) break;
      final ok = text != null && text.trim().isNotEmpty;
      if (ok) {
        _done[seq] = text.trim();
        unawaited(_persist(seq, TranscriptStatus.done, transcript: text.trim()).catchError((Object _) {}));
      } else {
        _failedAtSend[seq] = _sends;
        unawaited(_persist(seq, TranscriptStatus.failed).catchError((Object _) {}));
      }
      _inFlight.remove(seq);
      for (final c in _waiters.remove(seq) ?? const <Completer<String?>>[]) {
        c.complete(ok ? text.trim() : null);
      }
    }
    _running = false;
  }

  void dispose() {
    _disposed = true;
    _queue.clear();
    for (final list in _waiters.values) {
      for (final c in list) {
        if (!c.isCompleted) c.complete();
      }
    }
    _waiters.clear();
  }
}
