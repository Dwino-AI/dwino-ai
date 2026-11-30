// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/models/model_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The platform file store. Opened lazily, after the first frame, when something first needs the Model_Pack.

@ProviderFor(modelFileStore)
final modelFileStoreProvider = ModelFileStoreProvider._();

/// The platform file store. Opened lazily, after the first frame, when something first needs the Model_Pack.

final class ModelFileStoreProvider
    extends
        $FunctionalProvider<
          AsyncValue<ModelFileStore>,
          ModelFileStore,
          FutureOr<ModelFileStore>
        >
    with $FutureModifier<ModelFileStore>, $FutureProvider<ModelFileStore> {
  /// The platform file store. Opened lazily, after the first frame, when something first needs the Model_Pack.
  ModelFileStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelFileStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelFileStoreHash();

  @$internal
  @override
  $FutureProviderElement<ModelFileStore> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ModelFileStore> create(Ref ref) {
    return modelFileStore(ref);
  }
}

String _$modelFileStoreHash() => r'57f876aa30d6ee48b8080901dfa2df9fa098cde2';

/// False when files vanish with the page (web without OPFS).

@ProviderFor(modelStorePersistent)
final modelStorePersistentProvider = ModelStorePersistentProvider._();

/// False when files vanish with the page (web without OPFS).

final class ModelStorePersistentProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// False when files vanish with the page (web without OPFS).
  ModelStorePersistentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelStorePersistentProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelStorePersistentHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return modelStorePersistent(ref);
  }
}

String _$modelStorePersistentHash() =>
    r'b9df259cf4ba52647bef35f0627f7f4d0eb3a01e';

/// The files of the Model_Pack that Remote_Config lists now, with build-time URL overrides applied.

@ProviderFor(modelPackSpecs)
final modelPackSpecsProvider = ModelPackSpecsProvider._();

/// The files of the Model_Pack that Remote_Config lists now, with build-time URL overrides applied.

final class ModelPackSpecsProvider
    extends
        $FunctionalProvider<List<ModelSpec>, List<ModelSpec>, List<ModelSpec>>
    with $Provider<List<ModelSpec>> {
  /// The files of the Model_Pack that Remote_Config lists now, with build-time URL overrides applied.
  ModelPackSpecsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelPackSpecsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelPackSpecsHash();

  @$internal
  @override
  $ProviderElement<List<ModelSpec>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<ModelSpec> create(Ref ref) {
    return modelPackSpecs(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<ModelSpec> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<ModelSpec>>(value),
    );
  }
}

String _$modelPackSpecsHash() => r'9eb06b70c14c5fe9d181dd46a6da1931176f5dcc';

@ProviderFor(modelProvisioner)
final modelProvisionerProvider = ModelProvisionerProvider._();

final class ModelProvisionerProvider
    extends
        $FunctionalProvider<
          AsyncValue<ModelProvisioner>,
          ModelProvisioner,
          FutureOr<ModelProvisioner>
        >
    with $FutureModifier<ModelProvisioner>, $FutureProvider<ModelProvisioner> {
  ModelProvisionerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelProvisionerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelProvisionerHash();

  @$internal
  @override
  $FutureProviderElement<ModelProvisioner> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ModelProvisioner> create(Ref ref) {
    return modelProvisioner(ref);
  }
}

String _$modelProvisionerHash() => r'df4250c1e009b4c08e0043f7538f417c2780f098';

/// Whether the device is on mobile data only. The web has no metered signal (Requirement 30.9). Tests override it.

@ProviderFor(meteredCheck)
final meteredCheckProvider = MeteredCheckProvider._();

/// Whether the device is on mobile data only. The web has no metered signal (Requirement 30.9). Tests override it.

final class MeteredCheckProvider
    extends
        $FunctionalProvider<
          Future<bool> Function(),
          Future<bool> Function(),
          Future<bool> Function()
        >
    with $Provider<Future<bool> Function()> {
  /// Whether the device is on mobile data only. The web has no metered signal (Requirement 30.9). Tests override it.
  MeteredCheckProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'meteredCheckProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$meteredCheckHash();

  @$internal
  @override
  $ProviderElement<Future<bool> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<bool> Function() create(Ref ref) {
    return meteredCheck(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<bool> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<bool> Function()>(value),
    );
  }
}

String _$meteredCheckHash() => r'dcc21d9f6caff00919b0030395187b907bc1a3b0';

/// State of the files for the setup UI and for features that wait for the Model_Pack.

@ProviderFor(ModelPackState)
final modelPackStateProvider = ModelPackStateProvider._();

/// State of the files for the setup UI and for features that wait for the Model_Pack.
final class ModelPackStateProvider
    extends $NotifierProvider<ModelPackState, Map<String, FileState>> {
  /// State of the files for the setup UI and for features that wait for the Model_Pack.
  ModelPackStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelPackStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelPackStateHash();

  @$internal
  @override
  ModelPackState create() => ModelPackState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, FileState> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, FileState>>(value),
    );
  }
}

String _$modelPackStateHash() => r'c09744e741fe5910e3f3889e10fc6ab7804f0fa7';

/// State of the files for the setup UI and for features that wait for the Model_Pack.

abstract class _$ModelPackState extends $Notifier<Map<String, FileState>> {
  Map<String, FileState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<Map<String, FileState>, Map<String, FileState>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, FileState>, Map<String, FileState>>,
              Map<String, FileState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// True when every required file of the pack is stored and verified.

@ProviderFor(modelPackReady)
final modelPackReadyProvider = ModelPackReadyProvider._();

/// True when every required file of the pack is stored and verified.

final class ModelPackReadyProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// True when every required file of the pack is stored and verified.
  ModelPackReadyProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelPackReadyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelPackReadyHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return modelPackReady(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$modelPackReadyHash() => r'6b83b0f0f40381b2299410a207e0806fb2657912';
