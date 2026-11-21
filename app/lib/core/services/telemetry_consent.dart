import 'package:dwino_ai/bootstrap/consent_storage.dart';
import 'package:dwino_ai/bootstrap/telemetry.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/telemetry/telemetry_services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/services/telemetry_consent.g.dart';

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now, each from its own choice.
@Riverpod(keepAlive: true)
class TelemetryConsent extends _$TelemetryConsent {
  @override
  StoredConsent build() => ConsentStorage(ref.watch(sharedPreferencesProvider)).read();

  Future<void> apply(StoredConsent consent) async {
    await ConsentStorage(ref.read(sharedPreferencesProvider)).write(consent);
    state = consent;
    await configureTelemetry(
      CollectionPolicy.resolve(ref.read(appConfigProvider), consent),
      analyticsFlag: ref.read(flagEnabledProvider(Flag.analytics)),
    );
  }
}

/// Re-applies collection when the `analytics` kill switch changes. Watched by the app root.
@Riverpod(keepAlive: true)
Future<void> telemetrySync(Ref ref) async {
  final flag = ref.watch(flagEnabledProvider(Flag.analytics));
  final consent = ref.read(telemetryConsentProvider);
  await configureTelemetry(CollectionPolicy.resolve(ref.read(appConfigProvider), consent), analyticsFlag: flag);
}

@Riverpod(keepAlive: true)
AnalyticsService analyticsService(Ref ref) => Telemetry.instance.analytics;

@Riverpod(keepAlive: true)
CrashService crashService(Ref ref) => Telemetry.instance.crash;
