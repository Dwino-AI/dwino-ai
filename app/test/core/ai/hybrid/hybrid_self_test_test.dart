import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_self_test.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_hybrid_bridge.dart';

void main() {
  test('jsonObjectText cuts a JSON object out of fences and chatter', () {
    expect(HybridCodec.jsonObjectText('```json\n{"ok": true}\n```'), '{"ok": true}');
    expect(HybridCodec.jsonObjectText('Sure! {"a":{"b":1}} Done.'), '{"a":{"b":1}}');
    expect(HybridCodec.jsonObjectText('  no object  '), 'no object');
  });

  test('a JSON answer with the requested key passes', () async {
    final bridge = FakeHybridBridge(answer: (_) => '```json\n{"ok": true}\n```');
    final verdict = await HybridSelfTest(bridge).run();
    expect(verdict.passed, isTrue);
    expect(bridge.requests.single.jsonSchema, kHybridTestSchema);
  });

  test('free text, a missing key and an unusable answer fail', () async {
    for (final answer in ['hello', '{"other": 1}', '[1]']) {
      final verdict = await HybridSelfTest(FakeHybridBridge(answer: (_) => answer)).run();
      expect(verdict.passed, isFalse, reason: answer);
    }
  });

  test('without a ready model the test throws so the feature stays unverified', () async {
    final test = HybridSelfTest(FakeHybridBridge(status: const HybridDownloadable()));
    expect(test.feature, Feature.hybrid);
    await expectLater(test.run(), throwsStateError);
  });
}
