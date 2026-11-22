// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/tutor/capture/capture_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Creates a fresh encoder for one turn. Tests replace it with a fake.

@ProviderFor(turnVideoEncoderFactory)
final turnVideoEncoderFactoryProvider = TurnVideoEncoderFactoryProvider._();

/// Creates a fresh encoder for one turn. Tests replace it with a fake.

final class TurnVideoEncoderFactoryProvider
    extends
        $FunctionalProvider<
          TurnVideoEncoder Function(),
          TurnVideoEncoder Function(),
          TurnVideoEncoder Function()
        >
    with $Provider<TurnVideoEncoder Function()> {
  /// Creates a fresh encoder for one turn. Tests replace it with a fake.
  TurnVideoEncoderFactoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'turnVideoEncoderFactoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$turnVideoEncoderFactoryHash();

  @$internal
  @override
  $ProviderElement<TurnVideoEncoder Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TurnVideoEncoder Function() create(Ref ref) {
    return turnVideoEncoderFactory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TurnVideoEncoder Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TurnVideoEncoder Function()>(value),
    );
  }
}

String _$turnVideoEncoderFactoryHash() =>
    r'402e4db1467b3e7d17ab1a8622c9638e992924eb';

@ProviderFor(captureSelfTests)
final captureSelfTestsProvider = CaptureSelfTestsProvider._();

final class CaptureSelfTestsProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  CaptureSelfTestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'captureSelfTestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$captureSelfTestsHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return captureSelfTests(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$captureSelfTestsHash() => r'b1504f1dae2f308a6e4ea017c799c7bfe88a85fd';
