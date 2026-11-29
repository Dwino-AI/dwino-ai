// ignore_for_file: prefer_initializing_formals
// Cloud_TTS: the `tutor_tts` model through the AI gateway (design "Speech output", "Bundled calls"). Each chunk is
// one call of the turn's Turn_Bundle, so a reply costs one settlement and one request of the daily cap. This file is
// the only place that knows the speech surface of the cloud SDK (design Open Item 1).
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart' show HybridCancelToken;
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/speech/wav.dart';

/// The voice used for Tutor speech.
const String kCloudSpeechVoice = 'Kore';

/// A chunk could not be synthesised in the cloud. The pipeline shows it as a caption.
class CloudSpeechUnavailable implements Exception {
  final AppError error;
  const CloudSpeechUnavailable(this.error);
  @override
  String toString() => 'CloudSpeechUnavailable($error)';
}

class CloudSpeech implements SpeechSynthesizer {
  /// The bundle of the Tutor turn being spoken.
  final AiBundle Function() _bundle;
  final String workspaceId;
  final String actorId;
  final String? sessionId;
  final String voiceName;
  final String? languageCode;

  /// Told why a chunk failed (for example no credits left), so the screen can say so once.
  final void Function(AppError error)? onError;

  /// Stops every synthesis in flight when [cancel] is called; each call after it gets a new token.
  HybridCancelToken _cancel = HybridCancelToken();

  CloudSpeech({
    required AiBundle Function() bundle,
    required this.workspaceId,
    required this.actorId,
    this.sessionId,
    this.voiceName = kCloudSpeechVoice,
    this.languageCode,
    this.onError,
  }) : _bundle = bundle;

  static Future<bool> _acceptCost(int maxCostMicro) async => true;

  @override
  Future<SynthesizedChunk> synthesize(String chunk) async {
    final cancel = _cancel;
    final outcome = await _bundle().generate(
      AiRequest(
        role: ModelRole.tutorTts,
        turns: [
          PromptTurn.user([TextPart(chunk)]),
        ],
        workspaceId: workspaceId,
        actorId: actorId,
        sessionId: sessionId,
        reason: LedgerReason.tts,
        flag: Flag.cloudTts,
        audioOutput: AudioOutput(voiceName: voiceName, languageCode: languageCode),
        cancel: cancel,
      ),
      // The reply is already on screen when its speech is made, so asking then would interrupt it. The user chose
      // the voice in settings, and the balance check still runs.
      confirm: _acceptCost,
    );
    switch (outcome) {
      case AiSuccess(:final response):
        final audio = response.audio;
        if (audio == null || audio.isEmpty) {
          throw const CloudSpeechUnavailable(Unknown(detail: 'the cloud TTS reply held no audio'));
        }
        return chunkFromAudio(audio);
      case AiFailure(:final error):
        // A synthesis that was stopped (Stop, an interruption) is not a failure to tell the Student about.
        if (error is! Cancelled) onError?.call(error);
        throw CloudSpeechUnavailable(error);
      case AiDeclined():
        throw const CloudSpeechUnavailable(Unknown(detail: 'the cost confirmation for cloud TTS was declined'));
    }
  }

  /// The model returns raw 16-bit PCM at [kCloudSpeechSampleRate]; a reply that already is a WAV is used as it is.
  static SynthesizedChunk chunkFromAudio(Uint8List audio) {
    final isWav = audio.length > 44 && audio[0] == 0x52 && audio[1] == 0x49 && audio[2] == 0x46 && audio[3] == 0x46;
    if (isWav) {
      final rate = ByteData.sublistView(audio).getUint32(24, Endian.little);
      return SynthesizedChunk(
        wav: audio,
        duration: pcm16Duration(audio.length - 44, rate > 0 ? rate : kCloudSpeechSampleRate),
      );
    }
    return SynthesizedChunk(
      wav: wavFromPcm16(audio, kCloudSpeechSampleRate),
      duration: pcm16Duration(audio.length, kCloudSpeechSampleRate),
    );
  }

  @override
  void cancel() {
    _cancel.cancel();
    _cancel = HybridCancelToken();
  }
}
