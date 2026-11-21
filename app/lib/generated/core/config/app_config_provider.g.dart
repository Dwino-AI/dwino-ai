// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/config/app_config_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Flavor constants. Overridden at the root `ProviderScope` by `bootstrap()`.

@ProviderFor(appConfig)
final appConfigProvider = AppConfigProvider._();

/// Flavor constants. Overridden at the root `ProviderScope` by `bootstrap()`.

final class AppConfigProvider
    extends $FunctionalProvider<AppConfig, AppConfig, AppConfig>
    with $Provider<AppConfig> {
  /// Flavor constants. Overridden at the root `ProviderScope` by `bootstrap()`.
  AppConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appConfigProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appConfigHash();

  @$internal
  @override
  $ProviderElement<AppConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppConfig create(Ref ref) {
    return appConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppConfig>(value),
    );
  }
}

String _$appConfigHash() => r'ad75250d8f9ede285fdfc31c2621a4b129a9a38d';

@ProviderFor(bootstrapState)
final bootstrapStateProvider = BootstrapStateProvider._();

final class BootstrapStateProvider
    extends $FunctionalProvider<BootstrapState, BootstrapState, BootstrapState>
    with $Provider<BootstrapState> {
  BootstrapStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bootstrapStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bootstrapStateHash();

  @$internal
  @override
  $ProviderElement<BootstrapState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BootstrapState create(Ref ref) {
    return bootstrapState(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BootstrapState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BootstrapState>(value),
    );
  }
}

String _$bootstrapStateHash() => r'0d7720dbbfbeb527837246149663b3d43595d8be';
