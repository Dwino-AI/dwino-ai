// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/device_preferences.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(DevicePreferencesController)
final devicePreferencesControllerProvider =
    DevicePreferencesControllerProvider._();

final class DevicePreferencesControllerProvider
    extends $NotifierProvider<DevicePreferencesController, DevicePreferences> {
  DevicePreferencesControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'devicePreferencesControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$devicePreferencesControllerHash();

  @$internal
  @override
  DevicePreferencesController create() => DevicePreferencesController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DevicePreferences value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DevicePreferences>(value),
    );
  }
}

String _$devicePreferencesControllerHash() =>
    r'ad5fe19f157faae8f3d93b6f9dd8c88344f3283f';

abstract class _$DevicePreferencesController
    extends $Notifier<DevicePreferences> {
  DevicePreferences build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DevicePreferences, DevicePreferences>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DevicePreferences, DevicePreferences>,
              DevicePreferences,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
