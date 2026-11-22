// The conformance suite of the Hybrid_Bridge (design "Typed contract"): the behaviour every adapter must have. CI
// runs it against the channel bridge with a fake native side; the same suite runs against each real adapter on a
// device, by passing a bridge that is ready (or [expectUnsupported] on devices without an on-device model).
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:flutter_test/flutter_test.dart';

void runHybridConformance(
  String name,
  Future<HybridBridge> Function() create, {
  bool expectUnsupported = false,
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

    if (expectUnsupported) {
      test('an unsupported platform stays unsupported and refuses to generate', () async {
        expect(bridge.status, isA<HybridUnsupported>());
        expect(await bridge.prepare(), isA<HybridUnsupported>());
        expect(bridge.capabilities, HybridCapabilities.none);
        await expectLater(
          bridge.generate(const HybridRequest(prompt: 'hi')),
          throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridNotReady)),
        );
      });
      return;
    }

    test('a ready bridge reports capabilities', () {
      expect(bridge.status, isA<HybridReady>());
      expect(bridge.capabilities.maxInputTokens, greaterThan(0));
    });

    test('generate returns text', () async {
      final text = await bridge.generate(const HybridRequest(prompt: 'Say hello.'));
      expect(text, isNotEmpty);
    });

    test('generateStream emits text and then ends', () async {
      final pieces = await bridge.generateStream(const HybridRequest(prompt: 'Say hello.')).toList();
      expect(pieces, isNotEmpty);
      expect(pieces.last, isNotEmpty);
    });

    test('a cancelled token stops generate with the code cancelled', () async {
      final token = HybridCancelToken()..cancel();
      await expectLater(
        bridge.generate(const HybridRequest(prompt: 'x'), cancel: token),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)),
      );
    });

    test('a cancelled token stops generateStream with the code cancelled', () async {
      final token = HybridCancelToken()..cancel();
      await expectLater(
        bridge.generateStream(const HybridRequest(prompt: 'x'), cancel: token).toList(),
        throwsA(isA<HybridException>().having((e) => e.code, 'code', kHybridCancelled)),
      );
    });
  });
}
