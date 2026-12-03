import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_bridge_factory.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/ai/hybrid/hybrid_providers.g.dart';

/// The Hybrid_Bridge of this platform. Tests replace it with a fake.
@Riverpod(keepAlive: true)
HybridBridge hybridBridge(Ref ref) {
  final config = ref.watch(appConfigProvider);
  final backend = ref.watch(remoteSettingsControllerProvider.select((s) => s.models.aiBackend));
  final bridge = createPlatformHybridBridge(backend: backend.wire, location: config.aiLocation);
  // The bridge starts with an unknown status. Read it once now (it only reads, nothing is downloaded), so the
  // expected-model chips and the run gates know the real state before the settings page is ever opened.
  if (bridge.available && bridge.status is HybridUnknown) {
    unawaited(bridge.refresh().then((_) {}, onError: (_) {}));
  }
  ref.onDispose(bridge.dispose);
  return bridge;
}

/// The status of the on-device model, now and as it changes.
@Riverpod(keepAlive: true)
Stream<HybridStatus> hybridStatus(Ref ref) {
  final bridge = ref.watch(hybridBridgeProvider);
  // Listens before reading the current status, so a change in between (the start-up refresh) is never lost.
  final out = StreamController<HybridStatus>();
  final sub = bridge.statuses.listen(out.add, onError: out.addError);
  out.add(bridge.status);
  ref.onDispose(() {
    unawaited(sub.cancel());
    unawaited(out.close());
  });
  return out.stream;
}
