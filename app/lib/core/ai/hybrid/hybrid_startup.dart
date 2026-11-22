import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/ai/hybrid/hybrid_startup.g.dart';

/// Reads the on-device model status once the probes ran, and keeps the hybrid probe and its Self_Test current. It
/// never downloads or initialises a model: only an explicit user action does (Requirement 40.7, design Hybrid_Bridge).
@Riverpod(keepAlive: true)
void hybridStartup(Ref ref) {
  final bridge = ref.watch(hybridBridgeProvider);
  var wasReady = false;
  void apply(HybridStatus status) {
    final capability = ref.read(capabilityControllerProvider.notifier);
    capability.updateProbe(Probe.hybrid, status is! HybridUnsupported);
    // The Self_Test needs a ready model: it runs when the model becomes ready.
    if (status is HybridReady && !wasReady) unawaited(capability.retestUnverified());
    wasReady = status is HybridReady;
  }

  final sub = bridge.statuses.listen(apply);
  ref.onDispose(sub.cancel);
  ref.listen(capabilityControllerProvider.select((s) => s.probed), (_, probed) {
    if (probed) unawaited(bridge.refresh().then(apply));
  }, fireImmediately: true);
}
