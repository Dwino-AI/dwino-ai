// ignore_for_file: prefer_initializing_formals
// Plays chunks one after the other with the next chunk synthesised while the current one plays (Requirement 29.2,
// 29.5, 29.7, Property 20). Pure Dart: synthesis and playback are injected.
import 'dart:async';

import 'package:dwino_ai/features/tutor/speech/speech_types.dart';

/// How long a chunk whose synthesis failed stays on screen: 60 ms per character, at least 1.2 s.
Duration captionOnlyDuration(String chunk) {
  final ms = chunk.length * 60;
  return Duration(milliseconds: ms < 1200 ? 1200 : ms);
}

class SpeechPipeline implements PrefetchingSpeech {
  final SpeechSynthesizer _synth;
  final ChunkPlayer _player;
  final void Function(SpeechCaption? caption) _onCaption;
  final void Function(SpokenChunk chunk)? _onSpoken;
  final DateTime Function() _now;
  _Run? _run;
  final List<SpeechPrefetch> _prefetches = [];

  SpeechPipeline({
    required SpeechSynthesizer synthesizer,
    required ChunkPlayer player,
    required void Function(SpeechCaption? caption) onCaption,
    void Function(SpokenChunk chunk)? onSpoken,
    DateTime Function()? now,
  }) : _synth = synthesizer,
       _player = player,
       _onCaption = onCaption,
       _onSpoken = onSpoken,
       _now = now ?? DateTime.now;

  bool get isSpeaking => _run != null;

  @override
  bool get splitsText {
    final synth = _synth;
    return synth is TextSplitPolicy ? (synth as TextSplitPolicy).splitsText : true;
  }

  Future<SynthesizedChunk?> _synthesize(String chunk) async {
    try {
      return await _synth.synthesize(chunk);
    } on Object {
      return null; // shown as a caption instead
    }
  }

  @override
  SpeechPrefetch? prefetch(List<String> chunks) {
    if (chunks.isEmpty) return null;
    final abandoned = Completer<SynthesizedChunk?>();
    final first = Future.any([_synthesize(chunks.first), abandoned.future]);
    final prefetch = SpeechPrefetch(List.unmodifiable(chunks), first, abandoned);
    _prefetches.add(prefetch);
    return prefetch;
  }

  /// Speaks [chunks] in order. At most one run is active: a new call cancels the previous one.
  @override
  Future<SpeechOutcome> speak(
    List<String> chunks, {
    void Function(SpokenChunk chunk)? onSpoken,
    SpeechPrefetch? prefetched,
  }) async {
    await _cancelRun();
    final run = _Run();
    _run = run;
    var finished = 0;
    int? interrupted;
    Future<SynthesizedChunk?> start(int i) async {
      if (i >= chunks.length) return null;
      return _synthesize(chunks[i]);
    }

    final usable = prefetched != null && _prefetches.remove(prefetched) && _sameChunks(prefetched.chunks, chunks);
    var next = usable ? prefetched.first : start(0);
    for (var i = 0; i < chunks.length; i++) {
      final audio = await Future.any([next, run.cancelled.future.then((_) => null)]);
      if (run.isCancelled) {
        interrupted = i;
        break;
      }
      // The chunk starts now, so the one after it can be synthesised.
      next = start(i + 1);
      final startedAt = _now();
      _onCaption(
        SpeechCaption(text: chunks[i], startedAt: startedAt, words: audio?.words ?? const [], forced: audio == null),
      );
      if (audio != null) {
        await Future.any([_player.play(audio), run.cancelled.future]);
      } else {
        await Future.any([Future<void>.delayed(captionOnlyDuration(chunks[i])), run.cancelled.future]);
      }
      if (run.isCancelled) {
        interrupted = i;
        break;
      }
      _onCaption(null);
      finished++;
      final spoken = SpokenChunk(text: chunks[i], startedAt: startedAt, duration: _now().difference(startedAt));
      _onSpoken?.call(spoken);
      onSpoken?.call(spoken);
    }
    if (_run == run) _run = null;
    if (run.isCancelled) _onCaption(null);
    return SpeechOutcome(completed: interrupted == null, finishedChunks: finished, interruptedChunk: interrupted);
  }

  static bool _sameChunks(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Stops the audio and ends the current run, and drops every synthesis that was started ahead. The caption is
  /// cleared.
  @override
  Future<void> cancel() async {
    final ahead = _prefetches.toList();
    _prefetches.clear();
    for (final p in ahead) {
      p.abandon();
    }
    if (ahead.isNotEmpty && _run == null) _synth.cancel();
    await _cancelRun();
  }

  Future<void> _cancelRun() async {
    final run = _run;
    if (run == null) return;
    run.cancel();
    _synth.cancel();
    await _player.stop();
    _onCaption(null);
  }
}

class _Run {
  final Completer<void> cancelled = Completer<void>();
  bool get isCancelled => cancelled.isCompleted;
  void cancel() {
    if (!cancelled.isCompleted) cancelled.complete();
  }
}
