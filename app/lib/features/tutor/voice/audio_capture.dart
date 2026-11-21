import 'dart:async';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:record/record.dart';

/// 16 kHz mono PCM16, the format of the VAD, the Turn_Detector and the encoder.
const int kCaptureSampleRate = 16000;

enum MicPermission { granted, denied }

/// The microphone, behind an interface so the controller is tested with a fake.
abstract interface class AudioCapture {
  /// Asks for the permission when it is not decided yet.
  Future<MicPermission> ensurePermission();

  /// Starts the stream of PCM16 little-endian chunks. Throws when the recorder cannot start.
  Future<Stream<Uint8List>> start();

  /// Stops and releases the recorder (Requirement 22.12).
  Future<void> stop();
}

/// `record` with echo cancellation, noise suppression and auto gain, which the platforms apply where they can.
class RecordAudioCapture implements AudioCapture {
  AudioRecorder? _recorder;
  static bool _sessionConfigured = false;

  static const RecordConfig config = RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: kCaptureSampleRate,
    numChannels: 1,
    echoCancel: true,
    noiseSuppress: true,
    autoGain: true,
  );

  @override
  Future<MicPermission> ensurePermission() async {
    final recorder = _recorder ??= AudioRecorder();
    return await recorder.hasPermission() ? MicPermission.granted : MicPermission.denied;
  }

  @override
  Future<Stream<Uint8List>> start() async {
    final recorder = _recorder ??= AudioRecorder();
    // Once per run, when the first voice session starts: every plugin that touches audio has loaded by then.
    if (!_sessionConfigured) {
      _sessionConfigured = true;
      await configureVoiceAudioSession();
    }
    // The audio session is configured once by [configureVoiceAudioSession]; the recorder must not change it.
    await recorder.ios?.manageAudioSession(false);
    return recorder.startStream(config);
  }

  @override
  Future<void> stop() async {
    final recorder = _recorder;
    _recorder = null;
    if (recorder == null) return;
    try {
      await recorder.stop();
    } finally {
      await recorder.dispose();
    }
  }
}

/// iOS `playAndRecord` with `voiceChat`; Android `voiceCommunication` and `speech`. Call it once, after every plugin
/// that touches audio has loaded, because iOS has one session shared by all plugins.
Future<void> configureVoiceAudioSession() async {
  final session = await AudioSession.instance;
  await session.configure(
    AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.allowBluetooth |
          AVAudioSessionCategoryOptions.defaultToSpeaker |
          AVAudioSessionCategoryOptions.allowBluetoothA2dp,
      avAudioSessionMode: AVAudioSessionMode.voiceChat,
      androidAudioAttributes: const AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        usage: AndroidAudioUsage.voiceCommunication,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
      androidWillPauseWhenDucked: false,
    ),
  );
}
