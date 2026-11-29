// ignore_for_file: prefer_initializing_formals
// Transcribes Student_Turns in batches (design "Transcription of every turn", Requirement 25.2 to 25.6). A turn keeps
// its video too. One request carries several turns, so a session makes far fewer calls to the shared API. Pure Dart:
// the request itself is injected.
import 'dart:async';

import 'package:dwino_ai/core/data/models/enums.dart';

/// The most turns one request carries.
const int kMaxTranscriptionBatch = 10;

/// What the stored metadata says about one Student_Turn.
class TurnTranscriptState {
  final int seq;
  final TranscriptStatus status;
  final String? transcript;
  const TurnTranscriptState(this.seq, this.status, [this.transcript]);

  bool get hasTranscript => transcript?.trim().isNotEmpty ?? false;
}

/// Runs the transcription request of [seqs] (one request). Returns the transcripts that were made, by sequence
/// number. A turn that is missing from the result failed. Must not throw content into logs.
typedef TranscribeBatch = Future<Map<int, String>> Function(List<int> seqs);

/// Writes the status (and the transcript, when done) to the turn's metadata event.
typedef PersistTranscript = Future<void> Function(int seq, TranscriptStatus status, {String? transcript});

class TranscriptionBatcher {
  final TranscribeBatch _transcribe;
  final PersistTranscript _persist;
  Future<void>? _running;
  bool _disposed = false;

  TranscriptionBatcher({required TranscribeBatch transcribe, required PersistTranscript persist})
    : _transcribe = transcribe,
      _persist = persist;

  /// The turns that still need a transcript, oldest first. Includes turns whose last attempt failed.
  static List<int> missing(Iterable<TurnTranscriptState> turns) =>
      ([for (final t in turns) if (!t.hasTranscript) t.seq]..sort());

  /// Whether a batch is due: [window] or more turns have not been tried yet. A turn that failed does not count, so
  /// a failing service is asked again with the next batch and not after every turn.
  static bool due(Iterable<TurnTranscriptState> turns, int window) =>
      turns.where((t) => !t.hasTranscript && t.status != TranscriptStatus.failed).length >= window;

  /// Transcribes [seqs], at most [kMaxTranscriptionBatch] to a request, one request at a time. Completes when every
  /// request has finished. A call while another run is going waits for that run and then does nothing.
  Future<void> run(List<int> seqs) {
    final running = _running;
    if (running != null) return running;
    final future = _run(seqs).whenComplete(() => _running = null);
    return _running = future;
  }

  Future<void> _run(List<int> seqs) async {
    for (var i = 0; i < seqs.length && !_disposed; i += kMaxTranscriptionBatch) {
      final batch = seqs.sublist(i, i + kMaxTranscriptionBatch > seqs.length ? seqs.length : i + kMaxTranscriptionBatch);
      for (final seq in batch) {
        unawaited(_persist(seq, TranscriptStatus.pending).catchError((Object _) {}));
      }
      Map<int, String> made;
      try {
        made = await _transcribe(batch);
      } on Object {
        made = const {};
      }
      if (_disposed) return;
      for (final seq in batch) {
        final text = made[seq]?.trim();
        if (text != null && text.isNotEmpty) {
          unawaited(_persist(seq, TranscriptStatus.done, transcript: text).catchError((Object _) {}));
        } else {
          unawaited(_persist(seq, TranscriptStatus.failed).catchError((Object _) {}));
        }
      }
    }
  }

  void dispose() => _disposed = true;
}
