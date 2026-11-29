// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/models/model_setup_flow.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ModelSetupFlow)
final modelSetupFlowProvider = ModelSetupFlowProvider._();

final class ModelSetupFlowProvider
    extends $NotifierProvider<ModelSetupFlow, ModelSetupFlowState> {
  ModelSetupFlowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelSetupFlowProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelSetupFlowHash();

  @$internal
  @override
  ModelSetupFlow create() => ModelSetupFlow();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ModelSetupFlowState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ModelSetupFlowState>(value),
    );
  }
}

String _$modelSetupFlowHash() => r'a923e25048a4b5be911d2df844eda558724d4b10';

abstract class _$ModelSetupFlow extends $Notifier<ModelSetupFlowState> {
  ModelSetupFlowState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ModelSetupFlowState, ModelSetupFlowState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ModelSetupFlowState, ModelSetupFlowState>,
              ModelSetupFlowState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The result of the last check of the setup, live.

@ProviderFor(setupCheckResult)
final setupCheckResultProvider = SetupCheckResultProvider._();

/// The result of the last check of the setup, live.

final class SetupCheckResultProvider
    extends
        $FunctionalProvider<
          SetupCheckResult,
          SetupCheckResult,
          SetupCheckResult
        >
    with $Provider<SetupCheckResult> {
  /// The result of the last check of the setup, live.
  SetupCheckResultProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'setupCheckResultProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$setupCheckResultHash();

  @$internal
  @override
  $ProviderElement<SetupCheckResult> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SetupCheckResult create(Ref ref) {
    return setupCheckResult(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SetupCheckResult value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SetupCheckResult>(value),
    );
  }
}

String _$setupCheckResultHash() => r'37b7e14703b7289e3e1ce152c77d23ed8dcccf9d';

/// The checked features that are not usable, in a stable order.

@ProviderFor(setupFailedFeatures)
final setupFailedFeaturesProvider = SetupFailedFeaturesProvider._();

/// The checked features that are not usable, in a stable order.

final class SetupFailedFeaturesProvider
    extends $FunctionalProvider<List<Feature>, List<Feature>, List<Feature>>
    with $Provider<List<Feature>> {
  /// The checked features that are not usable, in a stable order.
  SetupFailedFeaturesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'setupFailedFeaturesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$setupFailedFeaturesHash();

  @$internal
  @override
  $ProviderElement<List<Feature>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<Feature> create(Ref ref) {
    return setupFailedFeatures(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Feature> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Feature>>(value),
    );
  }
}

String _$setupFailedFeaturesHash() =>
    r'585ca403bd368ddbdf4ba3e16adf5fef842f794b';

/// The voice models are stored, but the VAD has no check result (none stored, for example after an app update) and
/// no check is running: the screen offers the check instead of a silent "Voice off".

@ProviderFor(voiceCheckNeeded)
final voiceCheckNeededProvider = VoiceCheckNeededProvider._();

/// The voice models are stored, but the VAD has no check result (none stored, for example after an app update) and
/// no check is running: the screen offers the check instead of a silent "Voice off".

final class VoiceCheckNeededProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// The voice models are stored, but the VAD has no check result (none stored, for example after an app update) and
  /// no check is running: the screen offers the check instead of a silent "Voice off".
  VoiceCheckNeededProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'voiceCheckNeededProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$voiceCheckNeededHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return voiceCheckNeeded(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$voiceCheckNeededHash() => r'eae125763a52a5c365a41e673301ee494cdbde20';

/// Runs [prepareVoiceModels] at start-up (watched by the app) and again when Remote_Config changes the listed files.

@ProviderFor(voiceModelsStartup)
final voiceModelsStartupProvider = VoiceModelsStartupProvider._();

/// Runs [prepareVoiceModels] at start-up (watched by the app) and again when Remote_Config changes the listed files.

final class VoiceModelsStartupProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Runs [prepareVoiceModels] at start-up (watched by the app) and again when Remote_Config changes the listed files.
  VoiceModelsStartupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'voiceModelsStartupProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$voiceModelsStartupHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return voiceModelsStartup(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$voiceModelsStartupHash() =>
    r'4ceccef6447dea064640557eb24ed3d91b591665';
