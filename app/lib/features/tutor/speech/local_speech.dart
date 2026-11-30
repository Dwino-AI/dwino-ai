// ignore_for_file: prefer_initializing_formals
// Local_TTS: Phonon through `mediapipe_audio` (design "Speech output", A10). Streaming synthesis is used so a
// cancel lands between chunks; the audio of one text chunk is joined into one WAV.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/utils/run_at_base_url.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/speech/tts_number_text.dart';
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
bool localTtsCovers(String languageTag) =>
    localTtsVoiceFor(languageTag) != null;

/// Opens Phonon from [modelPath], the file the app's model store holds. The package never downloads anything.
Future<TextToSpeech> openPhonon({required String modelPath}) => runAtBaseUrl(
  () => TextToSpeech.create(TextToSpeechOptions(modelPath: modelPath)),
);

/// Clears the old package model cache once. [clear] runs only when [alreadyCleared] is false; [markCleared] runs
/// after it succeeded. A throw is swallowed and leaves the flag unset, so the next call tries again.
Future<void> clearLegacyPackageCache({
  required bool alreadyCleared,
  required Future<void> Function() markCleared,
  Future<void> Function()? clear,
}) async {
  if (alreadyCleared) return;
  try {
    await (clear ?? () => ModelStore().clear())();
    await markCleared();
  } catch (_) {}
}

class PhononSpeech implements SpeechSynthesizer {
  final Future<TextToSpeech> Function() _open;
  final String voiceId;
  final String? locale;
  Future<TextToSpeech>? _task;

  PhononSpeech({
    required Future<TextToSpeech> Function() open,
    required this.voiceId,
    this.locale,
  }) : _open = open;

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
  Future<SynthesizedChunk> synthesize(String text) async {
    // A number that ends the sentence is spoken as words; the voice reads "1." as a thousand. Word offsets refer
    // to the text the voice was given.
    final chunk = spellEndingNumber(text);
    final tts = await _tts;
    final samples = <double>[];
    final words = <WordTiming>[];
    var rate = 0;
    await for (final piece in tts.synthesizeStream(
      chunk,
      voiceId: voiceId,
      locale: locale,
    )) {
      rate = piece.sampleRateHz;
      samples.addAll(piece.samples);
      for (final w in piece.wordTimestamps) {
        words.add(
          WordTiming(
            chunk.substring(
              w.start.clamp(0, chunk.length),
              w.end.clamp(0, chunk.length),
            ),
            Duration(microseconds: (w.startSeconds * 1e6).round()),
            Duration(microseconds: (w.endSeconds * 1e6).round()),
          ),
        );
      }
    }
    if (samples.isEmpty || rate <= 0) throw StateError('no_audio');
    final pcm = pcm16FromFloat(samples);
    return SynthesizedChunk(
      wav: wavFromPcm16(pcm, rate),
      duration: pcm16Duration(pcm.length, rate),
      words: words,
    );
  }

  /// The samples of [text] with their rate, for the Self_Test. Plays nothing.
  Future<({Float32List samples, int sampleRate})> samplesOf(String text) async {
    final tts = await _tts;
    final out = <double>[];
    var rate = 0;
    await for (final piece in tts.synthesizeStream(
      spellEndingNumber(text),
      voiceId: voiceId,
      locale: locale,
    )) {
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
