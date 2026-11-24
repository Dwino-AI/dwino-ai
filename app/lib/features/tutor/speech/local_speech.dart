// ignore_for_file: prefer_initializing_formals
// Local_TTS: Phonon through `mediapipe_audio` (design "Speech output", A10). Streaming synthesis is used so a
// cancel lands between chunks; the audio of one text chunk is joined into one WAV.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/speech/wav.dart';
import 'package:mediapipe_audio/mediapipe_audio.dart';

/// Phonon's voice per language. Its voices speak US English; Google labels others, but its guide documents English
/// only, so only English is enabled (Open Item 5 of the design confirms more).
const Map<String, String> kLocalTtsVoices = {'en': 'freya'};

/// The voice for a language tag such as `en` or `en-GB`, or null when Local_TTS does not cover it.
String? localTtsVoiceFor(String languageTag) {
  final language = languageTag.split(RegExp('[-_]')).first.toLowerCase();
  return kLocalTtsVoices[language];
}

/// Whether Local_TTS can speak [languageTag].
bool localTtsCovers(String languageTag) => localTtsVoiceFor(languageTag) != null;

/// Opens Phonon. [modelPath] is the file the app's model store holds; without it the package's own pinned download
/// is used, which the user has opted in to (it is never started without that).
Future<TextToSpeech> openPhonon({String? modelPath}) {
  if (modelPath != null) return TextToSpeech.create(TextToSpeechOptions(modelPath: modelPath));
  ModelStore.allowDownloads = true;
  return TextToSpeech.create(TextToSpeechOptions(model: AudioModels.phonon));
}

/// Whether the package already holds the Phonon model (so opening it needs no download).
Future<bool> phononInstalled() async => await ModelStore().find(AudioModels.phonon) != null;

class PhononSpeech implements SpeechSynthesizer {
  final Future<TextToSpeech> Function() _open;
  final String voiceId;
  final String? locale;
  Future<TextToSpeech>? _task;

  PhononSpeech({required Future<TextToSpeech> Function() open, required this.voiceId, this.locale}) : _open = open;

  /// A failed open is not kept: the next call opens again (a retry must not see the old error).
  Future<TextToSpeech> get _tts {
    final existing = _task;
    if (existing != null) return existing;
    final opening = _open();
    _task = opening;
    opening.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_task, opening)) _task = null;
      },
    );
    return opening;
  }

  /// Drops the open voice and any failed open, so the next call opens again.
  Future<void> reset() async {
    final task = _task;
    _task = null;
    if (task != null) {
      try {
        await (await task).dispose();
      } catch (_) {}
    }
  }

  @override
  Future<SynthesizedChunk> synthesize(String chunk) async {
    final tts = await _tts;
    final samples = <double>[];
    final words = <WordTiming>[];
    var rate = 0;
    await for (final piece in tts.synthesizeStream(chunk, voiceId: voiceId, locale: locale)) {
      rate = piece.sampleRateHz;
      samples.addAll(piece.samples);
      for (final w in piece.wordTimestamps) {
        words.add(
          WordTiming(
            chunk.substring(w.start.clamp(0, chunk.length), w.end.clamp(0, chunk.length)),
            Duration(microseconds: (w.startSeconds * 1e6).round()),
            Duration(microseconds: (w.endSeconds * 1e6).round()),
          ),
        );
      }
    }
    if (samples.isEmpty || rate <= 0) throw StateError('no_audio');
    final pcm = pcm16FromFloat(samples);
    return SynthesizedChunk(wav: wavFromPcm16(pcm, rate), duration: pcm16Duration(pcm.length, rate), words: words);
  }

  /// The samples of [text] with their rate, for the Self_Test. Plays nothing.
  Future<({Float32List samples, int sampleRate})> samplesOf(String text) async {
    final tts = await _tts;
    final out = <double>[];
    var rate = 0;
    await for (final piece in tts.synthesizeStream(text, voiceId: voiceId, locale: locale)) {
      rate = piece.sampleRateHz;
      out.addAll(piece.samples);
    }
    return (samples: Float32List.fromList(out), sampleRate: rate);
  }

  @override
  void cancel() {
    final task = _task;
    if (task == null) return;
    unawaited(task.then((t) => t.cancel()).catchError((Object _) {}));
  }

  Future<void> dispose() async {
    final task = _task;
    _task = null;
    if (task != null) await (await task).dispose();
  }
}
