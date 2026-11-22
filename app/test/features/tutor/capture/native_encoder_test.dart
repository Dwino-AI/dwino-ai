import 'dart:io';

import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_quick_video_encoder/methods');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;
  late List<MethodCall> calls;
  String? failOn;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('encoder_test');
    calls = [];
    failOn = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (call) async => temp.path,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == failOn) throw PlatformException(code: 'boom');
      if (call.method == 'setup') {
        File((call.arguments as Map)['filepath'] as String).writeAsBytesSync([0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70]);
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, null);
    temp.deleteSync(recursive: true);
  });

  test('sets up each tier with one frame per second and mono 16 kHz audio', () async {
    for (final tier in EncoderTierSpec.ladder) {
      final encoder = NativeTurnVideoEncoder();
      await encoder.setup(tier);
      final args = calls.lastWhere((c) => c.method == 'setup').arguments as Map;
      expect([args['width'], args['height'], args['fps']], [tier.width, tier.height, 1]);
      expect(
        [args['videoBitrate'], args['audioBitrate'], args['sampleRate'], args['audioChannels']],
        [tier.videoBitrate, tier.audioBitrate, 16000, 1],
      );
      await encoder.abort();
    }
  });

  test('appends frames of the exact size, finishes, returns the bytes and removes the file', () async {
    final encoder = NativeTurnVideoEncoder();
    await encoder.setup(EncoderTierSpec.t0);
    await encoder.appendVideoFrame(Uint8List(EncoderTierSpec.t0.frameBytes));
    await encoder.appendAudioFrame(Uint8List(TurnAudioFormat.bytesPerSecond));
    expect(() => encoder.appendVideoFrame(Uint8List(10)), throwsArgumentError);
    expect(() => encoder.appendAudioFrame(Uint8List(31999)), throwsArgumentError);
    final bytes = await encoder.finish();
    expect(bytes.sublist(4, 8), [0x66, 0x74, 0x79, 0x70]);
    expect(temp.listSync().whereType<File>(), isEmpty);
    expect(calls.map((c) => c.method), containsAllInOrder(['setup', 'appendVideoFrame', 'appendAudioFrame', 'finish']));
  });

  test('only one native encode at a time, and the slot frees after abort or finish', () async {
    final a = NativeTurnVideoEncoder();
    final b = NativeTurnVideoEncoder();
    await a.setup(EncoderTierSpec.t1);
    await expectLater(
      b.setup(EncoderTierSpec.t1),
      throwsA(isA<EncoderException>().having((e) => e.code, 'code', 'encoder_busy')),
    );
    await a.abort();
    await b.setup(EncoderTierSpec.t1);
    await b.finish();
    await a.setup(EncoderTierSpec.t2);
    await a.abort();
  });

  test('a platform failure becomes a coded EncoderException and cleans up', () async {
    final encoder = NativeTurnVideoEncoder();
    failOn = 'setup';
    await expectLater(encoder.setup(EncoderTierSpec.t0), throwsA(isA<EncoderException>()));
    failOn = null;
    await encoder.setup(EncoderTierSpec.t0); // the slot was released
    failOn = 'appendVideoFrame';
    await expectLater(
      encoder.appendVideoFrame(Uint8List(EncoderTierSpec.t0.frameBytes)),
      throwsA(isA<EncoderException>()),
    );
    expect(temp.listSync().whereType<File>(), isEmpty);
  });

  test('using the encoder before setup is an error, and leftover files are cleaned', () async {
    expect(() => NativeTurnVideoEncoder().appendVideoFrame(Uint8List(1)), throwsStateError);
    File('${temp.path}/dwino_turn_old.mp4').writeAsBytesSync([1]);
    File('${temp.path}/other.txt').writeAsBytesSync([1]);
    await cleanTurnEncodingFiles();
    expect(temp.listSync().map((e) => e.uri.pathSegments.last), ['other.txt']);
  });
}
