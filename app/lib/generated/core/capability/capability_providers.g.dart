// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/capability/capability_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Runs the probe stage. Overridden by `bootstrap()` with the platform implementation, so this file (and the unit
/// tests that import it) never pulls in the MediaPipe plugins.

@ProviderFor(probeRunner)
final probeRunnerProvider = ProbeRunnerProvider._();

/// Runs the probe stage. Overridden by `bootstrap()` with the platform implementation, so this file (and the unit
/// tests that import it) never pulls in the MediaPipe plugins.

final class ProbeRunnerProvider
    extends
        $FunctionalProvider<
          Future<ProbeSnapshot> Function(),
          Future<ProbeSnapshot> Function(),
          Future<ProbeSnapshot> Function()
        >
    with $Provider<Future<ProbeSnapshot> Function()> {
  /// Runs the probe stage. Overridden by `bootstrap()` with the platform implementation, so this file (and the unit
  /// tests that import it) never pulls in the MediaPipe plugins.
  ProbeRunnerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'probeRunnerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$probeRunnerHash();

  @$internal
  @override
  $ProviderElement<Future<ProbeSnapshot> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<ProbeSnapshot> Function() create(Ref ref) {
    return probeRunner(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<ProbeSnapshot> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<ProbeSnapshot> Function()>(
        value,
      ),
    );
  }
}

String _$probeRunnerHash() => r'2111aadde8e456c789f966b7482038395b79deae';

/// The Self_Tests of the features that exist. Each feature task adds its case here (VAD and Turn_Detector, the video
/// encoder, Local_TTS, the Retrieval_Index, hybrid inference).

@ProviderFor(selfTestCases)
final selfTestCasesProvider = SelfTestCasesProvider._();

/// The Self_Tests of the features that exist. Each feature task adds its case here (VAD and Turn_Detector, the video
/// encoder, Local_TTS, the Retrieval_Index, hybrid inference).

final class SelfTestCasesProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  /// The Self_Tests of the features that exist. Each feature task adds its case here (VAD and Turn_Detector, the video
  /// encoder, Local_TTS, the Retrieval_Index, hybrid inference).
  SelfTestCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selfTestCasesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selfTestCasesHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return selfTestCases(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$selfTestCasesHash() => r'f733d9d36ca1f9b6207bb8c045a22afd12d94668';

/// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
/// bridge is ready. A feature without a model is always installed.

@ProviderFor(modelInstalled)
final modelInstalledProvider = ModelInstalledFamily._();

/// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
/// bridge is ready. A feature without a model is always installed.

final class ModelInstalledProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
  /// bridge is ready. A feature without a model is always installed.
  ModelInstalledProvider._({
    required ModelInstalledFamily super.from,
    required Feature super.argument,
  }) : super(
         retry: null,
         name: r'modelInstalledProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$modelInstalledHash();

  @override
  String toString() {
    return r'modelInstalledProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as Feature;
    return modelInstalled(ref, argument);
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
    return other is ModelInstalledProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$modelInstalledHash() => r'5c48df7972b926507a474ed68dfb1c195b556a0c';

/// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
/// bridge is ready. A feature without a model is always installed.

final class ModelInstalledFamily extends $Family
    with $FunctionalFamilyOverride<bool, Feature> {
  ModelInstalledFamily._()
    : super(
        retry: null,
        name: r'modelInstalledProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
  /// bridge is ready. A feature without a model is always installed.

  ModelInstalledProvider call(Feature feature) =>
      ModelInstalledProvider._(argument: feature, from: this);

  @override
  String toString() => r'modelInstalledProvider';
}

/// Capability probes, self-tests and runtime demotion (Requirement 32). Nothing runs at start-up: a feature's probes
/// and Self_Test run when it is about to be used (`ensure`), off the route-guard path.

@ProviderFor(CapabilityController)
final capabilityControllerProvider = CapabilityControllerProvider._();

/// Capability probes, self-tests and runtime demotion (Requirement 32). Nothing runs at start-up: a feature's probes
/// and Self_Test run when it is about to be used (`ensure`), off the route-guard path.
final class CapabilityControllerProvider
    extends $NotifierProvider<CapabilityController, CapabilityState> {
  /// Capability probes, self-tests and runtime demotion (Requirement 32). Nothing runs at start-up: a feature's probes
  /// and Self_Test run when it is about to be used (`ensure`), off the route-guard path.
  CapabilityControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'capabilityControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$capabilityControllerHash();

  @$internal
  @override
  CapabilityController create() => CapabilityController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CapabilityState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CapabilityState>(value),
    );
  }
}

String _$capabilityControllerHash() =>
    r'a732de2b01a3a2dea59e5e11279c6fd7b293e3b0';

/// Capability probes, self-tests and runtime demotion (Requirement 32). Nothing runs at start-up: a feature's probes
/// and Self_Test run when it is about to be used (`ensure`), off the route-guard path.

abstract class _$CapabilityController extends $Notifier<CapabilityState> {
  CapabilityState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CapabilityState, CapabilityState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CapabilityState, CapabilityState>,
              CapabilityState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.

@ProviderFor(featureUsable)
final featureUsableProvider = FeatureUsableFamily._();

/// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.

final class FeatureUsableProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.
  FeatureUsableProvider._({
    required FeatureUsableFamily super.from,
    required Feature super.argument,
  }) : super(
         retry: null,
         name: r'featureUsableProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$featureUsableHash();

  @override
  String toString() {
    return r'featureUsableProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as Feature;
    return featureUsable(ref, argument);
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
    return other is FeatureUsableProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$featureUsableHash() => r'3d7211b5a88145138bb0a4cc2b9daa2b370481a9';

/// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.

final class FeatureUsableFamily extends $Family
    with $FunctionalFamilyOverride<bool, Feature> {
  FeatureUsableFamily._()
    : super(
        retry: null,
        name: r'featureUsableProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.

  FeatureUsableProvider call(Feature feature) =>
      FeatureUsableProvider._(argument: feature, from: this);

  @override
  String toString() => r'featureUsableProvider';
}
