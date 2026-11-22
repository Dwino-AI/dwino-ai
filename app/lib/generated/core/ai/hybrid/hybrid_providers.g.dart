// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/ai/hybrid/hybrid_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The Hybrid_Bridge of this platform. Tests replace it with a fake.

@ProviderFor(hybridBridge)
final hybridBridgeProvider = HybridBridgeProvider._();

/// The Hybrid_Bridge of this platform. Tests replace it with a fake.

final class HybridBridgeProvider
    extends $FunctionalProvider<HybridBridge, HybridBridge, HybridBridge>
    with $Provider<HybridBridge> {
  /// The Hybrid_Bridge of this platform. Tests replace it with a fake.
  HybridBridgeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hybridBridgeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hybridBridgeHash();

  @$internal
  @override
  $ProviderElement<HybridBridge> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HybridBridge create(Ref ref) {
    return hybridBridge(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HybridBridge value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HybridBridge>(value),
    );
  }
}

String _$hybridBridgeHash() => r'a4189492dd74e6b9256478b56c9426ad0f2a58e0';

/// The status of the on-device model, now and as it changes.

@ProviderFor(hybridStatus)
final hybridStatusProvider = HybridStatusProvider._();

/// The status of the on-device model, now and as it changes.

final class HybridStatusProvider
    extends
        $FunctionalProvider<
          AsyncValue<HybridStatus>,
          HybridStatus,
          Stream<HybridStatus>
        >
    with $FutureModifier<HybridStatus>, $StreamProvider<HybridStatus> {
  /// The status of the on-device model, now and as it changes.
  HybridStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hybridStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hybridStatusHash();

  @$internal
  @override
  $StreamProviderElement<HybridStatus> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HybridStatus> create(Ref ref) {
    return hybridStatus(ref);
  }
}

String _$hybridStatusHash() => r'49f0a98bfd4549d9eaa16e30c903f670cf0a5d25';

@ProviderFor(hybridSelfTests)
final hybridSelfTestsProvider = HybridSelfTestsProvider._();

final class HybridSelfTestsProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  HybridSelfTestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hybridSelfTestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hybridSelfTestsHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return hybridSelfTests(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$hybridSelfTestsHash() => r'4075854b8e12cd7098fdfd17fb995c6dce30edc4';
