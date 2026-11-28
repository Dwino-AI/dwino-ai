// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/tutor/voice/voice_models.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The VAD session: one per app run, created when the first voice session starts and released 60 s after the last
/// one closes (Requirement 40.8). Callers `acquire` on open and `release` on close.

@ProviderFor(vadResource)
final vadResourceProvider = VadResourceProvider._();

/// The VAD session: one per app run, created when the first voice session starts and released 60 s after the last
/// one closes (Requirement 40.8). Callers `acquire` on open and `release` on close.

final class VadResourceProvider
    extends
        $FunctionalProvider<
          IdleResource<VadModel>,
          IdleResource<VadModel>,
          IdleResource<VadModel>
        >
    with $Provider<IdleResource<VadModel>> {
  /// The VAD session: one per app run, created when the first voice session starts and released 60 s after the last
  /// one closes (Requirement 40.8). Callers `acquire` on open and `release` on close.
  VadResourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'vadResourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$vadResourceHash();

  @$internal
  @override
  $ProviderElement<IdleResource<VadModel>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  IdleResource<VadModel> create(Ref ref) {
    return vadResource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IdleResource<VadModel> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IdleResource<VadModel>>(value),
    );
  }
}

String _$vadResourceHash() => r'09f026d52e64f52a43c5e7945a39520394bfdfb3';

/// The Turn_Detector session, with the same lifetime rules as the VAD.

@ProviderFor(turnDetectorResource)
final turnDetectorResourceProvider = TurnDetectorResourceProvider._();

/// The Turn_Detector session, with the same lifetime rules as the VAD.

final class TurnDetectorResourceProvider
    extends
        $FunctionalProvider<
          IdleResource<TurnDetector>,
          IdleResource<TurnDetector>,
          IdleResource<TurnDetector>
        >
    with $Provider<IdleResource<TurnDetector>> {
  /// The Turn_Detector session, with the same lifetime rules as the VAD.
  TurnDetectorResourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'turnDetectorResourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$turnDetectorResourceHash();

  @$internal
  @override
  $ProviderElement<IdleResource<TurnDetector>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  IdleResource<TurnDetector> create(Ref ref) {
    return turnDetectorResource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IdleResource<TurnDetector> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IdleResource<TurnDetector>>(value),
    );
  }
}

String _$turnDetectorResourceHash() =>
    r'60083c5e33430779f80f555db5c25d175c820ab0';

/// A fresh gate from the Remote_Config thresholds.

@ProviderFor(vadThresholds)
final vadThresholdsProvider = VadThresholdsProvider._();

/// A fresh gate from the Remote_Config thresholds.

final class VadThresholdsProvider
    extends
        $FunctionalProvider<
          VadThresholdsView,
          VadThresholdsView,
          VadThresholdsView
        >
    with $Provider<VadThresholdsView> {
  /// A fresh gate from the Remote_Config thresholds.
  VadThresholdsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'vadThresholdsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$vadThresholdsHash();

  @$internal
  @override
  $ProviderElement<VadThresholdsView> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  VadThresholdsView create(Ref ref) {
    return vadThresholds(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(VadThresholdsView value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<VadThresholdsView>(value),
    );
  }
}

String _$vadThresholdsHash() => r'bf7de0fca54442a020625a1db3cfcfc6d0a8cfcf';

/// Self_Tests of the voice features (Requirement 32.8). Each needs the Model_Pack; without it the case throws, which
/// leaves the feature unverified and is not cached, and the test runs again once the pack is ready.

@ProviderFor(voiceSelfTests)
final voiceSelfTestsProvider = VoiceSelfTestsProvider._();

/// Self_Tests of the voice features (Requirement 32.8). Each needs the Model_Pack; without it the case throws, which
/// leaves the feature unverified and is not cached, and the test runs again once the pack is ready.

final class VoiceSelfTestsProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  /// Self_Tests of the voice features (Requirement 32.8). Each needs the Model_Pack; without it the case throws, which
  /// leaves the feature unverified and is not cached, and the test runs again once the pack is ready.
  VoiceSelfTestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'voiceSelfTestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$voiceSelfTestsHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return voiceSelfTests(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$voiceSelfTestsHash() => r'57f52d7ae71fe7651b85dcceb0fb1e64515846b7';
