import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/features/tutor/speech/cloud_speech.dart';
import 'package:dwino_ai/features/tutor/speech/local_speech.dart';
import 'package:dwino_ai/features/tutor/speech/local_tts_self_test.dart';
import 'package:dwino_ai/features/tutor/speech/speech_engine_selection.dart';
import 'package:dwino_ai/features/tutor/speech/wav.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a WAV has a valid header and keeps the samples', () {
    final pcm = Uint8List.fromList([1, 0, 2, 0, 3, 0]);
    final wav = wavFromPcm16(pcm, 24000);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 16)), 'WAVEfmt ');
    final h = ByteData.sublistView(wav);
    expect(h.getUint32(24, Endian.little), 24000);
    expect(h.getUint32(40, Endian.little), 6);
    expect(wav.sublist(44), pcm);
    expect(pcm16Duration(48000, 24000), const Duration(seconds: 1));
  });

  test('float samples convert to 16-bit PCM with clipping', () {
    final pcm = pcm16FromFloat([0, 1, -1, 2, double.nan]);
    final d = ByteData.sublistView(pcm);
    expect([for (var i = 0; i < 5; i++) d.getInt16(i * 2, Endian.little)], [0, 32767, -32767, 32767, 0]);
  });

  test('cloud audio is wrapped as 24 kHz PCM, and a WAV is kept as it is', () {
    final chunk = CloudSpeech.chunkFromAudio(Uint8List(48000));
    expect(chunk.duration, const Duration(seconds: 1));
    expect(chunk.wav.length, 48044);
    final wav = wavFromPcm16(Uint8List(16000), 8000);
    final kept = CloudSpeech.chunkFromAudio(wav);
    expect(kept.wav, wav);
    expect(kept.duration, const Duration(seconds: 1));
    expect(kCloudSpeechSampleRate, 24000);
  });

  test('Local_TTS covers English only', () {
    expect(localTtsCovers('en'), isTrue);
    expect(localTtsCovers('en-GB'), isTrue);
    expect(localTtsCovers('fr'), isFalse);
  });

  test('the Local_TTS self-test passes real-looking speech and rejects silence', () async {
    Future<({Float32List samples, int sampleRate})> speech(String _) async => (
      samples: Float32List.fromList([
        for (var i = 0; i < 24000 * 3; i++) 0.3 * (i % 100 < 50 ? 1 : -1) * (i % 7000 < 5000 ? 1 : 0.2),
      ]),
      sampleRate: 24000,
    );
    Future<({Float32List samples, int sampleRate})> silence(String _) async =>
        (samples: Float32List(24000 * 3), sampleRate: 24000);
    LocalTtsSelfTest test(Future<({Float32List samples, int sampleRate})> Function(String) s) =>
        LocalTtsSelfTest(synthesize: s, rmsFloor: 0.001, minRatio: 0.5, maxRatio: 2);
    expect((await test(speech).run()).passed, isTrue);
    final Verdict bad = await test(silence).run();
    expect(bad.passed, isFalse);
  });

  group('engine selection', () {
    SpeechEngineInputs i({
      bool available = true,
      bool covers = true,
      bool enabled = true,
      bool cloud = true,
      bool affordable = true,
    }) => SpeechEngineInputs(
      localAvailable: available,
      localCoversLocale: covers,
      localEnabled: enabled,
      cloudAvailable: cloud,
      cloudAffordable: affordable,
    );

    test('local when available, covering and enabled; otherwise cloud', () {
      expect(selectSpeechEngine(i()), SpeechEngine.local);
      expect(selectSpeechEngine(i(available: false)), SpeechEngine.cloud);
      expect(selectSpeechEngine(i(covers: false)), SpeechEngine.cloud);
      expect(selectSpeechEngine(i(enabled: false)), SpeechEngine.cloud);
    });
    test('without credits an installed Local_TTS still speaks, else captions only (Requirement 13.8)', () {
      expect(selectSpeechEngine(i(enabled: false, affordable: false)), SpeechEngine.local);
      expect(selectSpeechEngine(i(available: false, affordable: false)), SpeechEngine.captionsOnly);
      expect(selectSpeechEngine(i(available: false, cloud: false)), SpeechEngine.captionsOnly);
    });
  });
}
