import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/remote_config/remote_settings_providers.g.dart';

/// Built and initialised by `bootstrap()` (from the cached values) and overridden at the root scope.
@Riverpod(keepAlive: true)
RemoteSettingsService remoteSettingsService(Ref ref) =>
    throw StateError('remoteSettingsServiceProvider must be overridden by bootstrap()');

/// The active configuration. Rebuilds when a fetched configuration is activated at a screen transition.
@Riverpod(keepAlive: true)
class RemoteSettingsController extends _$RemoteSettingsController {
  @override
  RemoteSettings build() {
    final service = ref.watch(remoteSettingsServiceProvider);
    final subscription = service.changes.listen((value) => state = value);
    ref.onDispose(subscription.cancel);
    return service.current;
  }
}

// Feature code reads typed sections through these, never raw Remote_Config values.

@riverpod
ModelsConfig modelsConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.models));

@riverpod
PricingConfig pricingConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.pricing));

@riverpod
CreditsConfig creditsConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.credits));

@riverpod
LimitsConfig limitsConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.limits));

@riverpod
ThresholdsConfig thresholdsConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.thresholds));

@riverpod
FlagsConfig flagsConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.flags));

@riverpod
AppSection appSection(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.app));

@riverpod
ConsentConfig consentConfig(Ref ref) => ref.watch(remoteSettingsControllerProvider.select((s) => s.consent));

@riverpod
BrowserSupportConfig browserSupportConfig(Ref ref) =>
    ref.watch(remoteSettingsControllerProvider.select((s) => s.browserSupport));

/// Whether one kill switch is on.
@riverpod
bool flagEnabled(Ref ref, Flag flag) => ref.watch(remoteSettingsControllerProvider.select((s) => s.flag(flag)));
