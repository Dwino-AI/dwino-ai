// Types of the speech output (design "Speech output"). Pure Dart.
import 'dart:async';
import 'dart:typed_data';

/// When a word of a chunk is spoken, from the start of the chunk. Local_TTS reports these; Cloud_TTS does not.
class WordTiming {
  final String word;
  final Duration start;
  final Duration end;
  const WordTiming(this.word, this.start, this.end);
}

/// The audio of one chunk, as WAV bytes.
class SynthesizedChunk {
  final Uint8List wav;
  final Duration duration;
  final List<WordTiming> words;
  const SynthesizedChunk({required this.wav, required this.duration, this.words = const []});
}

/// Turns one chunk of text into audio. Throws when synthesis fails.
abstract interface class SpeechSynthesizer {
  Future<SynthesizedChunk> synthesize(String chunk);

  /// Abandons the synthesis in flight, as far as the engine can (a web synthesis ends between chunks).
  void cancel();
}

/// Plays one chunk. [play] completes when the chunk has played or [stop] was called.
abstract interface class ChunkPlayer {
  Future<void> play(SynthesizedChunk chunk);
  Future<void> stop();
}

/// What the caption shows: exactly the chunk now playing.
class SpeechCaption {
  final String text;

  /// When the chunk started playing, for word highlighting.
  final DateTime startedAt;
  final List<WordTiming> words;

  /// True when synthesis of the chunk failed and the caption is all the Student gets (Requirement 29.7). It is
  /// shown even when captions are switched off.
  final bool forced;
  const SpeechCaption({required this.text, required this.startedAt, this.words = const [], this.forced = false});
}

/// A chunk that was spoken or shown, for the session journal (`speech` events).
class SpokenChunk {
  final String text;
  final DateTime startedAt;
  final Duration duration;
  const SpokenChunk({required this.text, required this.startedAt, required this.duration});
}

/// How a [SpeechPipeline.speak] run ended.
class SpeechOutcome {
  /// Every chunk was played or shown.
  final bool completed;

  /// Chunks finished before the run ended.
  final int finishedChunks;

  /// The chunk that was playing when the run was cancelled, or null when it ran to the end.
  final int? interruptedChunk;
  const SpeechOutcome({required this.completed, required this.finishedChunks, this.interruptedChunk});
}

/// What the playback engine needs from the speech side: speak chunks in order, and stop.
abstract interface class SpeechRunner {
  /// Speaks [chunks]. [onSpoken] hears each chunk that was spoken or shown (for the session journal).
  Future<SpeechOutcome> speak(List<String> chunks, {void Function(SpokenChunk chunk)? onSpoken});

  /// Stops the audio and ends the run in progress. The caption is cleared.
  Future<void> cancel();
}

/// Optional capability of a [SpeechSynthesizer]: whether the text of a step is split into sentences before it is
/// synthesised. Synthesizers without it are split.
abstract interface class TextSplitPolicy {
  bool get splitsText;
}

/// The audio of the first chunk of a step, being synthesised ahead of time. [ready] completes when that audio exists
/// or its synthesis failed; it never throws.
class SpeechPrefetch {
  final List<String> chunks;
  final Future<SynthesizedChunk?> first;
  final Completer<SynthesizedChunk?> _abandoned;
  SpeechPrefetch(this.chunks, this.first, this._abandoned);

  Future<void> get ready => first.then((_) {});

  /// Stops waiting for the synthesis, which a halt does.
  void abandon() {
    if (!_abandoned.isCompleted) _abandoned.complete(null);
  }
}

/// A [SpeechRunner] that can start synthesising a step before it is spoken, so the board and the voice of a step
/// start together, and the next step's voice is ready when the previous one ends.
abstract interface class PrefetchingSpeech implements SpeechRunner {
  /// Whether the text of a step is split into sentences. Cloud speech is not split, to send fewer requests.
  bool get splitsText;

  /// Starts synthesising the first of [chunks]. Null when there is nothing to speak.
  SpeechPrefetch? prefetch(List<String> chunks);

  /// Like [SpeechRunner.speak]; [prefetched] is what [prefetch] returned for the same [chunks].
  @override
  Future<SpeechOutcome> speak(
    List<String> chunks, {
    void Function(SpokenChunk chunk)? onSpoken,
    SpeechPrefetch? prefetched,
  });
}
