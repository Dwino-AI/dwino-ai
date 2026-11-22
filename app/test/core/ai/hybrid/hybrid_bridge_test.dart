import 'dart:typed_data';

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_hybrid_native.dart';
import 'hybrid_conformance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('codec', () {
    test('status maps every state and turns unknown shapes into a bad_message failure', () {
      expect(HybridCodec.status({'state': 'unsupported'}), const HybridUnsupported());
      expect(HybridCodec.status({'state': 'downloadable'}), const HybridDownloadable());
      expect(HybridCodec.status({'state': 'downloading', 'progress': 0.4}), const HybridDownloading(0.4));
      expect(HybridCodec.status({'state': 'downloading'}), const HybridDownloading());
      expect(HybridCodec.status({'state': 'downloading', 'progress': 7}), const HybridDownloading(1));
      expect(HybridCodec.status({'state': 'ready'}), const HybridReady());
      expect(
        HybridCodec.status({'state': 'failed', 'code': 'no_space', 'retryable': true}),
        const HybridFailed(HybridFailure('no_space', retryable: true)),
      );
      for (final bad in [
        null,
        3,
        'ready',
        <String, Object?>{},
        {'state': 'weird'},
      ]) {
        expect(HybridCodec.status(bad), const HybridFailed(HybridFailure(kHybridBadMessage)));
      }
    });

    test('capabilities need all three typed fields, else nothing is supported', () {
      expect(
        HybridCodec.capabilities({'supportsImage': true, 'maxInputTokens': 9216, 'structuredOutput': false}),
        const HybridCapabilities(supportsImage: true, maxInputTokens: 9216, structuredOutput: false),
      );
      expect(
        HybridCodec.capabilities({'supportsImage': 1, 'maxInputTokens': 9, 'structuredOutput': true}),
        HybridCapabilities.none,
      );
      expect(
        HybridCodec.capabilities({'supportsImage': true, 'maxInputTokens': -1, 'structuredOutput': true}),
        HybridCapabilities.none,
      );
      expect(HybridCodec.capabilities(null), HybridCapabilities.none);
    });

    test('text and stream events', () {
      expect(HybridCodec.text({'text': 'hi'}), 'hi');
      expect(() => HybridCodec.text({'error': 'model_error'}), throwsA(isA<HybridException>()));
      expect(() => HybridCodec.text('hi'), throwsA(isA<HybridException>()));
      expect(HybridCodec.streamEvent({'done': true}), isNull);
      expect(HybridCodec.streamEvent({'text': 'x'}), 'x');
    });

    test('a request carries only what the native side needs', () {
      final map = HybridCodec.request(
        HybridRequest(
          prompt: 'p',
          jsonSchema: '{}',
          image: HybridImage(Uint8List.fromList([1]), 'image/png'),
          timeout: const Duration(seconds: 3),
        ),
        id: 'h1',
      );
      expect(map['id'], 'h1');
      expect(map['timeoutMs'], 3000);
      expect(map['imageMime'], 'image/png');
      expect(HybridCodec.request(const HybridRequest(prompt: 'p'), id: 'h2').containsKey('imageBytes'), isFalse);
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

    test('without a native side the bridge is unsupported and never throws', () async {
      native.missing = true;
      expect(await bridge.refresh(), isA<HybridUnsupported>());
      expect(await bridge.prepare(), isA<HybridUnsupported>());
    });

    test('refresh reads the status and the capabilities', () async {
      native.statusReply = {'state': 'downloadable'};
      expect(await bridge.refresh(), isA<HybridDownloadable>());
      expect(bridge.capabilities.maxInputTokens, 9216);
    });

    test('prepare reports progress events and ends ready', () async {
      native.statusReply = {'state': 'downloadable'};
      await bridge.refresh();
      final seen = <HybridStatus>[];
      final sub = bridge.statuses.listen(seen.add);
      native.prepareDelay = const Duration(milliseconds: 30);
      final done = bridge.prepare();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      native.emitStatus({'state': 'downloading', 'progress': 0.5});
      expect(await done, isA<HybridReady>());
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(seen.first, isA<HybridDownloading>());
      expect(seen, contains(const HybridDownloading(0.5)));
      expect(seen.last, isA<HybridReady>());
    });

    test('prepare that the platform refuses becomes failed with the platform code', () async {
      native.statusReply = {'state': 'downloadable'};
      native.prepareReply = {'state': 'failed', 'code': 'download_failed', 'retryable': true};
      await bridge.refresh();
      final status = await bridge.prepare();
      expect(status, const HybridFailed(HybridFailure('download_failed', retryable: true)));
    });

    test('generate before the model is ready is refused', () async {
      native.statusReply = {'state': 'downloadable'};
      await bridge.refresh();
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x')),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridNotReady)),
      );
    });

    test('an image or a schema the model cannot take is refused before the native call', () async {
      native.capabilitiesReply = {'supportsImage': false, 'maxInputTokens': 4096, 'structuredOutput': false};
      await bridge.refresh();
      await expectLater(
        bridge.generate(HybridRequest(prompt: 'x', image: HybridImage(Uint8List(1), 'image/png'))),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridUnsupportedInput)),
      );
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x', jsonSchema: '{}')),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridUnsupportedInput)),
      );
      expect(native.requests, isEmpty);
    });

    test('a native error map becomes a HybridException with its code', () async {
      await bridge.refresh();
      native.onGenerate = (_) => {'error': 'model_error', 'retryable': true};
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x')),
        throwsA(
          isA<HybridException>().having(
            (e) => e.failure,
            'failure',
            const HybridFailure('model_error', retryable: true),
          ),
        ),
      );
    });

    test('a reply of an unknown shape is a bad_message error', () async {
      await bridge.refresh();
      native.onGenerate = (_) => 42;
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x')),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridBadMessage)),
      );
    });

    test('a native side that never answers times out and is told to cancel', () async {
      await bridge.refresh();
      native.generateDelay = const Duration(seconds: 2);
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x', timeout: Duration(milliseconds: 20))),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridTimeout)),
      );
      expect(native.cancelled, hasLength(1));
    });

    test('cancelling in flight stops generate and tells the native side', () async {
      await bridge.refresh();
      native.generateDelay = const Duration(seconds: 2);
      final token = HybridCancelToken();
      final result = bridge.generate(const HybridRequest(prompt: 'x'), cancel: token);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      token.cancel();
      await expectLater(result, throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)));
      expect(native.cancelled, hasLength(1));
    });

    test('a stream error event ends the stream with the error', () async {
      await bridge.refresh();
      native.streamEvents = [
        {'text': 'a'},
        {'error': 'model_error'},
      ];
      final seen = <String>[];
      await expectLater(
        bridge.generateStream(const HybridRequest(prompt: 'x')).forEach(seen.add),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', 'model_error')),
      );
      expect(seen, ['a']);
    });

    test('cancelling a stream listener cancels the native stream', () async {
      await bridge.refresh();
      native.streamEvents = [
        {'text': 'a'},
      ];
      final sub = bridge.generateStream(const HybridRequest(prompt: 'x')).listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await sub.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(native.streamCancelled, isTrue);
      expect(native.cancelled, hasLength(1));
    });
  });

  late FakeHybridNative conformanceNative;
  runHybridConformance('channel bridge with a fake native side', () async {
    conformanceNative = FakeHybridNative()..install();
    return ChannelHybridBridge(grace: const Duration(milliseconds: 50));
  }, tearDownBridge: () async => conformanceNative.uninstall());

  runHybridConformance('unsupported bridge', () async => const UnsupportedHybridBridge(), expectUnsupported: true);
}
