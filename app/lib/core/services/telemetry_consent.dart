import 'package:dwino_ai/bootstrap/consent_storage.dart';
import 'package:dwino_ai/bootstrap/telemetry.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/services/telemetry_consent.g.dart';

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now.
@Riverpod(keepAlive: true)
class TelemetryConsent extends _$TelemetryConsent {
  @override
  StoredConsent build() => ConsentStorage(ref.watch(sharedPreferencesProvider)).read();

  Future<void> apply(StoredConsent consent) async {
    await ConsentStorage(ref.read(sharedPreferencesProvider)).write(consent);
    state = consent;
    await configureTelemetry(CollectionPolicy.resolve(ref.read(appConfigProvider), consent));
  }
}
