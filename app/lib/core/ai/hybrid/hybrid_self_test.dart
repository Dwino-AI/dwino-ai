// Self_Test of hybrid inference (Requirement 32.8, 32.9): a trivial prompt with a JSON schema. It passes when the
// answer is a JSON object with the requested key within the timeout. It needs a ready model: without one it throws,
// which leaves the feature unverified and is not cached.
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';

const String kHybridTestPrompt = 'Reply with a JSON object whose key "ok" is true.';
const String kHybridTestSchema = '{"type":"object","properties":{"ok":{"type":"boolean"}},"required":["ok"]}';

class HybridSelfTest implements SelfTestCase {
  final HybridBridge bridge;
  final Duration timeout;
  HybridSelfTest(this.bridge, {this.timeout = const Duration(seconds: 10)});

  @override
  Feature get feature => Feature.hybrid;

  @override
  Future<Verdict> run() async {
    if (bridge.status is! HybridReady) throw StateError('hybrid_not_ready');
    final text = await bridge.generate(
      HybridRequest(prompt: kHybridTestPrompt, jsonSchema: kHybridTestSchema, timeout: timeout),
    );
    return SelfTestJudges.json(HybridCodec.jsonObjectText(text), requiredKeys: {'ok'});
  }
}
