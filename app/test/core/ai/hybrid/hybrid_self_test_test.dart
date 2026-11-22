import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_self_test.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_hybrid_bridge.dart';

HybridResponse _device(String text) => HybridResponse(text: text, source: InferenceSource.onDevice);

void main() {
  test('jsonObjectText cuts a JSON object out of fences and chatter', () {
    expect(HybridCodec.jsonObjectText('```json\n{"ok": true}\n```'), '{"ok": true}');
    expect(HybridCodec.jsonObjectText('Sure! {"a":{"b":1}} Done.'), '{"a":{"b":1}}');
    expect(HybridCodec.jsonObjectText('  no object  '), 'no object');
  });

  test('a JSON answer from the device with the requested key passes; it runs on the device only', () async {
    final bridge = FakeHybridBridge(answer: (_) => _device('```json\n{"ok": true}\n```'));
    final verdict = await HybridSelfTest(bridge).run();
    expect(verdict.passed, isTrue);
    expect(bridge.requests.single.mode, HybridMode.onlyOnDevice);
    expect(bridge.requests.single.prompt, contains('"ok"'));
  });

  test('free text, a missing key, a non-object and a cloud answer fail', () async {
    for (final answer in [
      _device('hello'),
      _device('{"other": 1}'),
      _device('[1]'),
      FakeHybridBridge.cloudAnswer('{"ok":true}'),
    ]) {
      final verdict = await HybridSelfTest(FakeHybridBridge(answer: (_) => answer)).run();
      expect(verdict.passed, isFalse, reason: answer.text);
    }
  });

  test('without a ready model or a bridge the test throws so the feature stays unverified', () async {
    final test = HybridSelfTest(FakeHybridBridge(status: const HybridDownloadable()));
    expect(test.feature, Feature.hybrid);
    await expectLater(test.run(), throwsStateError);
    await expectLater(HybridSelfTest(FakeHybridBridge(available: false)).run(), throwsStateError);
  });
}
