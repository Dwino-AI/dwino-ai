// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/remote_config/remote_settings_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Built and initialised by `bootstrap()` (from the cached values) and overridden at the root scope.

@ProviderFor(remoteSettingsService)
final remoteSettingsServiceProvider = RemoteSettingsServiceProvider._();

/// Built and initialised by `bootstrap()` (from the cached values) and overridden at the root scope.

final class RemoteSettingsServiceProvider
    extends
        $FunctionalProvider<
          RemoteSettingsService,
          RemoteSettingsService,
          RemoteSettingsService
        >
    with $Provider<RemoteSettingsService> {
  /// Built and initialised by `bootstrap()` (from the cached values) and overridden at the root scope.
  RemoteSettingsServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'remoteSettingsServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$remoteSettingsServiceHash();

  @$internal
  @override
  $ProviderElement<RemoteSettingsService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RemoteSettingsService create(Ref ref) {
    return remoteSettingsService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RemoteSettingsService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RemoteSettingsService>(value),
    );
  }
}

String _$remoteSettingsServiceHash() =>
    r'b476167d6402130e126b5b6aa03f9f6695c34c76';

/// The active configuration. Rebuilds when a fetched configuration is activated at a screen transition.

@ProviderFor(RemoteSettingsController)
final remoteSettingsControllerProvider = RemoteSettingsControllerProvider._();

/// The active configuration. Rebuilds when a fetched configuration is activated at a screen transition.
final class RemoteSettingsControllerProvider
    extends $NotifierProvider<RemoteSettingsController, RemoteSettings> {
  /// The active configuration. Rebuilds when a fetched configuration is activated at a screen transition.
  RemoteSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'remoteSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$remoteSettingsControllerHash();

  @$internal
  @override
  RemoteSettingsController create() => RemoteSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RemoteSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RemoteSettings>(value),
    );
  }
}

String _$remoteSettingsControllerHash() =>
    r'd6c307e4618d140a0ba81059980906b16dfda831';

/// The active configuration. Rebuilds when a fetched configuration is activated at a screen transition.

abstract class _$RemoteSettingsController extends $Notifier<RemoteSettings> {
  RemoteSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RemoteSettings, RemoteSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RemoteSettings, RemoteSettings>,
              RemoteSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(modelsConfig)
final modelsConfigProvider = ModelsConfigProvider._();

final class ModelsConfigProvider
    extends $FunctionalProvider<ModelsConfig, ModelsConfig, ModelsConfig>
    with $Provider<ModelsConfig> {
  ModelsConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelsConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelsConfigHash();

  @$internal
  @override
  $ProviderElement<ModelsConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ModelsConfig create(Ref ref) {
    return modelsConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ModelsConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ModelsConfig>(value),
    );
  }
}

String _$modelsConfigHash() => r'64b87f7b859882ea5320dbb69022236e4df8d6d2';

@ProviderFor(pricingConfig)
final pricingConfigProvider = PricingConfigProvider._();

final class PricingConfigProvider
    extends $FunctionalProvider<PricingConfig, PricingConfig, PricingConfig>
    with $Provider<PricingConfig> {
  PricingConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pricingConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pricingConfigHash();

  @$internal
  @override
  $ProviderElement<PricingConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PricingConfig create(Ref ref) {
    return pricingConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PricingConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PricingConfig>(value),
    );
  }
}

String _$pricingConfigHash() => r'133942a62cc588e4aba45339c5dac4bee8fa64b1';

@ProviderFor(creditsConfig)
final creditsConfigProvider = CreditsConfigProvider._();

final class CreditsConfigProvider
    extends $FunctionalProvider<CreditsConfig, CreditsConfig, CreditsConfig>
    with $Provider<CreditsConfig> {
  CreditsConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creditsConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creditsConfigHash();

  @$internal
  @override
  $ProviderElement<CreditsConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CreditsConfig create(Ref ref) {
    return creditsConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreditsConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreditsConfig>(value),
    );
  }
}

String _$creditsConfigHash() => r'bcd18736f9178b801f7d4e9300a4f5c9f986721e';

@ProviderFor(limitsConfig)
final limitsConfigProvider = LimitsConfigProvider._();

final class LimitsConfigProvider
    extends $FunctionalProvider<LimitsConfig, LimitsConfig, LimitsConfig>
    with $Provider<LimitsConfig> {
  LimitsConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'limitsConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$limitsConfigHash();

  @$internal
  @override
  $ProviderElement<LimitsConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LimitsConfig create(Ref ref) {
    return limitsConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LimitsConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LimitsConfig>(value),
    );
  }
}

String _$limitsConfigHash() => r'788a4a81c135caec90ceb976d100a31850ffb74c';

@ProviderFor(thresholdsConfig)
final thresholdsConfigProvider = ThresholdsConfigProvider._();

final class ThresholdsConfigProvider
    extends
        $FunctionalProvider<
          ThresholdsConfig,
          ThresholdsConfig,
          ThresholdsConfig
        >
    with $Provider<ThresholdsConfig> {
  ThresholdsConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'thresholdsConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$thresholdsConfigHash();

  @$internal
  @override
  $ProviderElement<ThresholdsConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ThresholdsConfig create(Ref ref) {
    return thresholdsConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ThresholdsConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ThresholdsConfig>(value),
    );
  }
}

String _$thresholdsConfigHash() => r'a4ed9b4b3b0928dca362e9ed7ac3ead48a5d7077';

@ProviderFor(flagsConfig)
final flagsConfigProvider = FlagsConfigProvider._();

final class FlagsConfigProvider
    extends $FunctionalProvider<FlagsConfig, FlagsConfig, FlagsConfig>
    with $Provider<FlagsConfig> {
  FlagsConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'flagsConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$flagsConfigHash();

  @$internal
  @override
  $ProviderElement<FlagsConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FlagsConfig create(Ref ref) {
    return flagsConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FlagsConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FlagsConfig>(value),
    );
  }
}

String _$flagsConfigHash() => r'54217a7608e833c16d3a5d8ee14b278b1debd965';

@ProviderFor(appSection)
final appSectionProvider = AppSectionProvider._();

final class AppSectionProvider
    extends $FunctionalProvider<AppSection, AppSection, AppSection>
    with $Provider<AppSection> {
  AppSectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appSectionProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appSectionHash();

  @$internal
  @override
  $ProviderElement<AppSection> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppSection create(Ref ref) {
    return appSection(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppSection value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppSection>(value),
    );
  }
}

String _$appSectionHash() => r'374384736e6fd5f1c9dc0ef2b313f9105e17159e';

@ProviderFor(consentConfig)
final consentConfigProvider = ConsentConfigProvider._();

final class ConsentConfigProvider
    extends $FunctionalProvider<ConsentConfig, ConsentConfig, ConsentConfig>
    with $Provider<ConsentConfig> {
  ConsentConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'consentConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$consentConfigHash();

  @$internal
  @override
  $ProviderElement<ConsentConfig> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ConsentConfig create(Ref ref) {
    return consentConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConsentConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConsentConfig>(value),
    );
  }
}

String _$consentConfigHash() => r'e0bea3cad2f2b06e1f7498ef2e42a52f77ce90b4';

@ProviderFor(browserSupportConfig)
final browserSupportConfigProvider = BrowserSupportConfigProvider._();

final class BrowserSupportConfigProvider
    extends
        $FunctionalProvider<
          BrowserSupportConfig,
          BrowserSupportConfig,
          BrowserSupportConfig
        >
    with $Provider<BrowserSupportConfig> {
  BrowserSupportConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'browserSupportConfigProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$browserSupportConfigHash();

  @$internal
  @override
  $ProviderElement<BrowserSupportConfig> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BrowserSupportConfig create(Ref ref) {
    return browserSupportConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BrowserSupportConfig value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BrowserSupportConfig>(value),
    );
  }
}

String _$browserSupportConfigHash() =>
    r'8f84d0bb089af0577050275c5e8e40fb2efa6d45';

/// Whether one kill switch is on.

@ProviderFor(flagEnabled)
final flagEnabledProvider = FlagEnabledFamily._();

/// Whether one kill switch is on.

final class FlagEnabledProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether one kill switch is on.
  FlagEnabledProvider._({
    required FlagEnabledFamily super.from,
    required Flag super.argument,
  }) : super(
         retry: null,
         name: r'flagEnabledProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$flagEnabledHash();

  @override
  String toString() {
    return r'flagEnabledProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as Flag;
    return flagEnabled(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FlagEnabledProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$flagEnabledHash() => r'b29d3e525305b14393bee4598c44f64cccb3f5dc';

/// Whether one kill switch is on.

final class FlagEnabledFamily extends $Family
    with $FunctionalFamilyOverride<bool, Flag> {
  FlagEnabledFamily._()
    : super(
        retry: null,
        name: r'flagEnabledProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether one kill switch is on.

  FlagEnabledProvider call(Flag flag) =>
      FlagEnabledProvider._(argument: flag, from: this);

  @override
  String toString() => r'flagEnabledProvider';
}
