import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/firebase_ai_endpoint.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/credits/credit_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/ai/ai_providers.g.dart';

@Riverpod(keepAlive: true)
ModelEndpoint modelEndpoint(Ref ref) {
  final config = ref.watch(appConfigProvider);
  final backend = ref.watch(remoteSettingsControllerProvider.select((s) => s.models.aiBackend));
  return FirebaseAiEndpoint(FirebaseAiEndpoint.forBackend(backend, config.aiLocation));
}

/// One client per signed-in user, so failure counts and fallbacks never carry over to another account.
@Riverpod(keepAlive: true)
CloudClient cloudClient(Ref ref) {
  ref.watch(currentUidProvider);
  final client = CloudClient(
    endpoint: ref.watch(modelEndpointProvider),
    models: () => ref.read(modelsConfigProvider),
    pricing: () => ref.read(pricingConfigProvider),
  );
  // Each switch to a fallback is an Analytics_Event (Requirement 31.6); the session records its own event.
  final analytics = ref.watch(analyticsServiceProvider);
  final sub = client.fallbacks.listen(
    (f) => analytics.log(ModelFallbackEvent(role: f.role.wire, reason: f.reason.name)),
  );
  ref.onDispose(sub.cancel);
  ref.onDispose(client.dispose);
  return client;
}

@Riverpod(keepAlive: true)
AiGateway aiGateway(Ref ref) {
  final markers = ref.watch(clientCreditServiceProvider);
  return AiGateway(
    cloud: ref.watch(cloudClientProvider),
    credits: ref.watch(creditServiceProvider),
    markers: markers,
    pricing: () => ref.read(pricingConfigProvider),
    creditsConfig: () => ref.read(creditsConfigProvider),
    flag: (f) => ref.read(flagEnabledProvider(f)),
    online: () => ref.read(onlineProvider).value ?? true,
    onEvent: ref.watch(analyticsServiceProvider).log,
  );
}

/// Recovers credit markers once per signed-in user, at start (Requirement 52.7). Watched by the app root.
@Riverpod(keepAlive: true)
Future<void> creditRecovery(Ref ref) async {
  if (ref.watch(currentUidProvider) == null) return;
  await ref.watch(aiGatewayProvider).recover();
}
