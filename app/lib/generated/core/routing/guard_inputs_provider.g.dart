// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/routing/guard_inputs_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(targetPathStore)
final targetPathStoreProvider = TargetPathStoreProvider._();

final class TargetPathStoreProvider
    extends
        $FunctionalProvider<TargetPathStore, TargetPathStore, TargetPathStore>
    with $Provider<TargetPathStore> {
  TargetPathStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'targetPathStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$targetPathStoreHash();

  @$internal
  @override
  $ProviderElement<TargetPathStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TargetPathStore create(Ref ref) {
    return targetPathStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TargetPathStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TargetPathStore>(value),
    );
  }
}

String _$targetPathStoreHash() => r'e1e1632336422c13fad2bc45018427cc2b4ff53d';

/// The installed version (for the minimum-version gate).

@ProviderFor(appVersion)
final appVersionProvider = AppVersionProvider._();

/// The installed version (for the minimum-version gate).

final class AppVersionProvider
    extends $FunctionalProvider<AsyncValue<String>, String, FutureOr<String>>
    with $FutureModifier<String>, $FutureProvider<String> {
  /// The installed version (for the minimum-version gate).
  AppVersionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appVersionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appVersionHash();

  @$internal
  @override
  $FutureProviderElement<String> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String> create(Ref ref) {
    return appVersion(ref);
  }
}

String _$appVersionHash() => r'59b58cc8214f60571dfe517b1f68cfc1aed29718';

/// Combines every source the Route_Guard reads into one immutable snapshot. The stored Target_Path is read by the
/// redirect itself, so storing or clearing it never triggers a refresh.

@ProviderFor(guardInputs)
final guardInputsProvider = GuardInputsProvider._();

/// Combines every source the Route_Guard reads into one immutable snapshot. The stored Target_Path is read by the
/// redirect itself, so storing or clearing it never triggers a refresh.

final class GuardInputsProvider
    extends $FunctionalProvider<GuardInputs, GuardInputs, GuardInputs>
    with $Provider<GuardInputs> {
  /// Combines every source the Route_Guard reads into one immutable snapshot. The stored Target_Path is read by the
  /// redirect itself, so storing or clearing it never triggers a refresh.
  GuardInputsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'guardInputsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$guardInputsHash();

  @$internal
  @override
  $ProviderElement<GuardInputs> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GuardInputs create(Ref ref) {
    return guardInputs(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GuardInputs value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GuardInputs>(value),
    );
  }
}

String _$guardInputsHash() => r'df2d39daeaf6088a8e911e686982a5c7f3abb92b';
