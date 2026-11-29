import 'package:dwino_ai/core/ai/hybrid/hybrid_bridge_factory.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_self_test.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/ai/hybrid/hybrid_providers.g.dart';

/// The Hybrid_Bridge of this platform. Tests replace it with a fake.
@Riverpod(keepAlive: true)
HybridBridge hybridBridge(Ref ref) {
  final config = ref.watch(appConfigProvider);
  final bridge = createPlatformHybridBridge(backend: config.aiBackend.wire, location: config.aiLocation);
  ref.onDispose(bridge.dispose);
  return bridge;
}

/// The status of the on-device model, now and as it changes.
@Riverpod(keepAlive: true)
Stream<HybridStatus> hybridStatus(Ref ref) async* {
  final bridge = ref.watch(hybridBridgeProvider);
  yield bridge.status;
  yield* bridge.statuses;
}

@Riverpod(keepAlive: true)
List<SelfTestCase> hybridSelfTests(Ref ref) => [HybridSelfTest(ref.watch(hybridBridgeProvider))];
