// The conformance suite of the Hybrid_Bridge (design "Typed contract"): the behaviour every adapter must have. CI
// runs it against the channel bridge with a test double of the native side; the same suite runs against each real
// adapter on a device, by passing a bridge whose on-device model is ready (or [expectUnavailable] where the platform
// has no hybrid SDK).
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:flutter_test/flutter_test.dart';

void runHybridConformance(
  String name,
  Future<HybridBridge> Function() create, {
  bool expectUnavailable = false,
  Future<void> Function()? tearDownBridge,
}) {
  group('conformance: $name', () {
    late HybridBridge bridge;

    setUp(() async {
      bridge = await create();
      await bridge.refresh();
    });

    tearDown(() async {
      await bridge.dispose();
      await tearDownBridge?.call();
    });

    if (expectUnavailable) {
      test('a platform without the hybrid SDK is not available and refuses to generate', () async {
        expect(bridge.available, isFalse);
        expect(bridge.status, isA<HybridUnsupported>());
        expect(await bridge.prepare(), isA<HybridUnsupported>());
        await expectLater(
          bridge.generate(const HybridRequest(prompt: 'hi', mode: HybridMode.onlyOnDevice)),
          throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridNotReady)),
        );
      });
      return;
    }

    test('a ready bridge is available and reports capabilities', () {
      expect(bridge.available, isTrue);
      expect(bridge.status, isA<HybridReady>());
      expect(bridge.capabilities.maxInputTokens, greaterThan(0));
    });

    test('an on-device-only answer comes from the device and carries no usage', () async {
      final answer = await bridge.generate(const HybridRequest(prompt: 'Say hello.', mode: HybridMode.onlyOnDevice));
      expect(answer.text, isNotEmpty);
      expect(answer.source, InferenceSource.onDevice);
      expect(answer.usage, isNull);
    });

    test('generateStream grows the text and ends with the source', () async {
      final chunks = await bridge
          .generateStream(const HybridRequest(prompt: 'Say hello.', mode: HybridMode.onlyOnDevice))
          .toList();
      expect(chunks, isNotEmpty);
      expect(chunks.last.done, isNotNull);
      expect(chunks.last.done!.text, chunks.last.text);
    });

    test('a cancelled token stops generate and generateStream with the code cancelled', () async {
      final token = HybridCancelToken()..cancel();
      const request = HybridRequest(prompt: 'x', mode: HybridMode.onlyOnDevice);
      await expectLater(
        bridge.generate(request, cancel: token),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)),
      );
      await expectLater(
        bridge.generateStream(request, cancel: token).toList(),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)),
      );
    });
  });
}
