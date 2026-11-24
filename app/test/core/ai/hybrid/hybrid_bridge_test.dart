import 'dart:typed_data';

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_prompt.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_hybrid_native.dart';
import 'hybrid_conformance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('codec', () {
    test('status reads the Android and Chrome names and turns anything else into bad_message', () {
      expect(HybridCodec.status({'status': 'AVAILABLE'}), const HybridReady());
      expect(HybridCodec.status({'status': 'downloadable'}), const HybridDownloadable());
      expect(HybridCodec.status({'status': 'DOWNLOADING'}), const HybridDownloading());
      expect(HybridCodec.status({'status': 'unavailable'}), const HybridUnsupported(kHybridDeviceNotEligible));
      for (final bad in [
        null,
        3,
        'ready',
        <String, Object?>{},
        {'status': 'weird'},
        {'error': 'x'},
      ]) {
        expect(HybridCodec.status(bad), const HybridFailed(HybridFailure(kHybridBadMessage)));
      }
    });

    test('the Apple availability maps to the same statuses', () {
      expect(HybridCodec.status({'status': 'available'}), const HybridReady());
      expect(HybridCodec.status({'status': 'deviceNotEligible'}), const HybridUnsupported(kHybridDeviceNotEligible));
      expect(HybridCodec.status({'status': 'unknown'}), const HybridUnsupported());
      expect(HybridCodec.status({'status': 'modelNotReady'}), const HybridDownloading());
      expect(
        HybridCodec.status({'status': 'appleIntelligenceNotEnabled'}),
        const HybridFailed(HybridFailure(kHybridAppleIntelligenceOff, retryable: true)),
      );
    });

    test('an Apple answer tells its source by the model name', () {
      final device = HybridCodec.response({'text': 'a', 'modelVersion': kAppleSystemModelName});
      expect(device.source, InferenceSource.onDevice);
      final cloud = HybridCodec.response({
        'text': 'a',
        'modelVersion': 'gemini-x',
        'usage': {'promptTokenCount': 4, 'candidatesTokenCount': 2},
      });
      expect(cloud.source, InferenceSource.inCloud);
      expect(cloud.usage!.prompt, {Modality.text: 4});
      expect(() => HybridCodec.response({'text': 'a', 'modelVersion': ''}), throwsA(isA<HybridException>()));
    });

    test('Apple stream snapshots replace the text, and done reads the model name', () {
      final a = HybridCodec.chunk({'snapshot': 'Hel'}, '');
      final b = HybridCodec.chunk({'snapshot': 'Hello'}, a.text);
      expect(b.text, 'Hello');
      final done = HybridCodec.chunk({'done': true, 'modelVersion': kAppleSystemModelName}, b.text);
      expect(done.done!.source, InferenceSource.onDevice);
      expect(done.done!.text, 'Hello');
    });

    test('download events map to progress, ready and failed', () {
      expect(HybridCodec.downloadEvent({'event': 'started'}), const HybridDownloading(0));
      expect(
        HybridCodec.downloadEvent({'event': 'progress', 'bytesDownloaded': 25}, total: 100),
        const HybridDownloading(0.25),
      );
      expect(HybridCodec.downloadEvent({'event': 'progress', 'fraction': 0.5}), const HybridDownloading(0.5));
      expect(HybridCodec.downloadEvent({'event': 'progress'}), const HybridDownloading());
      expect(HybridCodec.downloadEvent({'event': 'completed'}), const HybridReady());
      expect(HybridCodec.downloadEvent({'event': 'failed'}), isA<HybridFailed>());
      expect(HybridCodec.downloadEvent({'event': '??'}), isNull);
    });

    test('a response carries the source, and usage only for a cloud answer', () {
      final device = HybridCodec.response({
        'text': 'hi',
        'inferenceSource': 'ON_DEVICE',
        'usage': {'promptTokenCount': 3},
      });
      expect(device.source, InferenceSource.onDevice);
      expect(device.usage, isNull);
      final cloud = HybridCodec.response({
        'text': 'hi',
        'inferenceSource': 'in_cloud',
        'usage': {
          'promptTokenCount': 30,
          'candidatesTokenCount': 7,
          'thoughtsTokenCount': 2,
          'toolUsePromptTokenCount': 1,
          'promptTokensDetails': [
            {'modality': 'TEXT', 'tokenCount': 10},
            {'modality': 'IMAGE', 'tokenCount': 20},
          ],
        },
      });
      expect(cloud.source, InferenceSource.inCloud);
      expect(cloud.usage!.prompt, {Modality.text: 11, Modality.image: 20});
      expect(cloud.usage!.candidates, {Modality.text: 7});
      expect(cloud.usage!.thoughts, 2);
      expect(() => HybridCodec.response({'error': 'model_error'}), throwsA(isA<HybridException>()));
      expect(() => HybridCodec.response({'text': 'x'}), throwsA(isA<HybridException>()));
      expect(() => HybridCodec.response('x'), throwsA(isA<HybridException>()));
    });

    test('stream chunks grow the text and the done event carries the source', () {
      final a = HybridCodec.chunk({'text': 'ab'}, '');
      final b = HybridCodec.chunk({'text': 'c'}, a.text);
      expect(b.text, 'abc');
      final done = HybridCodec.chunk({
        'done': true,
        'inferenceSource': 'IN_CLOUD',
        'usage': {'candidatesTokenCount': 4},
      }, 'abc');
      expect(done.done!.text, 'abc');
      expect(done.done!.usage!.candidates, {Modality.text: 4});
      expect(() => HybridCodec.chunk({'done': true}, ''), throwsA(isA<HybridException>()));
    });

    test('a request carries the mode, the cloud model and only what is set', () {
      final map = HybridCodec.request(
        HybridRequest(
          prompt: 'p',
          mode: HybridMode.preferOnDevice,
          cloudModel: 'm1',
          maxOutputTokens: 100,
          image: HybridImage(Uint8List.fromList([1]), 'image/png'),
          timeout: const Duration(seconds: 3),
        ),
        id: 'h1',
      );
      expect(map['mode'], 'prefer_on_device');
      expect(map['cloudModel'], 'm1');
      expect(map['maxOutputTokens'], 100);
      expect(map['timeoutMs'], 3000);
      expect(map['imageMime'], 'image/png');
      final bare = HybridCodec.request(
        const HybridRequest(prompt: 'p', mode: HybridMode.onlyOnDevice),
        id: 'h2',
      );
      expect(bare.containsKey('cloudModel'), isFalse);
      expect(bare.containsKey('imageBytes'), isFalse);
    });

    test('the prompt holds the system instruction and the schema', () {
      expect(hybridPrompt('Q'), 'Q');
      final p = hybridPrompt('Q', systemInstruction: 'Be brief.', responseSchema: {'type': 'object'});
      expect(p, startsWith('Be brief.\n\nQ'));
      expect(p, contains('{"type":"object"}'));
    });
  });

  group('channel bridge', () {
    late FakeHybridNative native;
    late ChannelHybridBridge bridge;

    setUp(() {
      native = FakeHybridNative()..install();
      bridge = ChannelHybridBridge(grace: const Duration(milliseconds: 50));
    });

    tearDown(() async {
      await bridge.dispose();
      native.uninstall();
    });

    test('without a native side the status is unsupported and nothing throws', () async {
      native.missing = true;
      expect(await bridge.refresh(), isA<HybridUnsupported>());
      expect(await bridge.prepare(), isA<HybridUnsupported>());
      expect(bridge.capabilities, HybridCapabilities.none);
    });

    test('prepare downloads with progress, warms the model up and ends ready', () async {
      native.statusReply = {'status': 'DOWNLOADABLE'};
      await bridge.refresh();
      final seen = <HybridStatus>[];
      final sub = bridge.statuses.listen(seen.add);
      expect(await bridge.prepare(), isA<HybridReady>());
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(seen, contains(const HybridDownloading(0.5)));
      expect(seen.last, isA<HybridReady>());
      expect(native.warmUps, 1);
    });

    test('a failed download ends failed, without a warm-up', () async {
      native.statusReply = {'status': 'DOWNLOADABLE'};
      native.downloadEvents = [
        {'event': 'started', 'bytesToDownload': 10},
        {'event': 'failed'},
      ];
      await bridge.refresh();
      final status = await bridge.prepare();
      expect(status, isA<HybridFailed>());
      expect(native.warmUps, 0);
    });

    test('a ready model is only warmed up', () async {
      await bridge.refresh();
      expect(await bridge.prepare(), isA<HybridReady>());
      expect(native.warmUps, 1);
    });

    test('generate sends the mode and the cloud model, and reads the source and usage', () async {
      await bridge.refresh();
      final answer = await bridge.generate(
        const HybridRequest(prompt: 'x', mode: HybridMode.onlyInCloud, cloudModel: 'gemini-x'),
      );
      expect(native.requests.single['mode'], 'only_in_cloud');
      expect(native.requests.single['cloudModel'], 'gemini-x');
      expect(answer.source, InferenceSource.inCloud);
      expect(answer.usage!.prompt, {Modality.text: 10});
    });

    test('a native error map becomes a HybridException with its code', () async {
      native.onGenerate = (_) => {'error': 'model_error', 'retryable': true};
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x', mode: HybridMode.preferOnDevice)),
        throwsA(
          isA<HybridException>().having(
            (e) => e.failure,
            'failure',
            const HybridFailure('model_error', retryable: true),
          ),
        ),
      );
    });

    test('a native side that never answers times out and is told to cancel', () async {
      native.generateDelay = const Duration(seconds: 2);
      await expectLater(
        bridge.generate(
          const HybridRequest(prompt: 'x', mode: HybridMode.onlyOnDevice, timeout: Duration(milliseconds: 20)),
        ),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridTimeout)),
      );
      expect(native.cancelled, hasLength(1));
    });

    test('cancelling in flight stops generate and tells the native side', () async {
      native.generateDelay = const Duration(seconds: 2);
      final token = HybridCancelToken();
      final result = bridge.generate(
        const HybridRequest(prompt: 'x', mode: HybridMode.onlyOnDevice),
        cancel: token,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      token.cancel();
      await expectLater(result, throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)));
      expect(native.cancelled, hasLength(1));
    });

    test('a stream error event ends the stream with the error', () async {
      native.streamEvents = [
        {'text': 'a'},
        {'error': 'model_error'},
      ];
      final seen = <String>[];
      await expectLater(
        bridge
            .generateStream(const HybridRequest(prompt: 'x', mode: HybridMode.onlyOnDevice))
            .forEach((c) => seen.add(c.text)),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', 'model_error')),
      );
      expect(seen, ['a']);
    });

    test('cancelling a stream listener cancels the native stream', () async {
      native.streamEvents = [
        {'text': 'a'},
      ];
      final sub = bridge.generateStream(const HybridRequest(prompt: 'x', mode: HybridMode.onlyOnDevice)).listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await sub.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(native.streamCancelled, isTrue);
      expect(native.cancelled, hasLength(1));
    });
  });

  late FakeHybridNative conformanceNative;
  runHybridConformance('channel bridge with a test double of the native side', () async {
    conformanceNative = FakeHybridNative()..install();
    return ChannelHybridBridge(grace: const Duration(milliseconds: 50));
  }, tearDownBridge: () async => conformanceNative.uninstall());

  runHybridConformance('unsupported bridge', () async => const UnsupportedHybridBridge(), expectUnavailable: true);
}
