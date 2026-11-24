// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/search/search_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The Retrieval_Index of the signed-in user, or null while signed out. Opened on first use (after the first frame,
/// only when a feature needs it, Requirement 40.7) and closed when the user changes. Sign-out and account deletion
/// destroy it (`destroy()`).

@ProviderFor(retrievalIndex)
final retrievalIndexProvider = RetrievalIndexProvider._();

/// The Retrieval_Index of the signed-in user, or null while signed out. Opened on first use (after the first frame,
/// only when a feature needs it, Requirement 40.7) and closed when the user changes. Sign-out and account deletion
/// destroy it (`destroy()`).

final class RetrievalIndexProvider
    extends
        $FunctionalProvider<
          AsyncValue<RetrievalIndex?>,
          RetrievalIndex?,
          FutureOr<RetrievalIndex?>
        >
    with $FutureModifier<RetrievalIndex?>, $FutureProvider<RetrievalIndex?> {
  /// The Retrieval_Index of the signed-in user, or null while signed out. Opened on first use (after the first frame,
  /// only when a feature needs it, Requirement 40.7) and closed when the user changes. Sign-out and account deletion
  /// destroy it (`destroy()`).
  RetrievalIndexProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'retrievalIndexProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$retrievalIndexHash();

  @$internal
  @override
  $FutureProviderElement<RetrievalIndex?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<RetrievalIndex?> create(Ref ref) {
    return retrievalIndex(ref);
  }
}

String _$retrievalIndexHash() => r'd8a928baa161afc8cb5e9a7224a9391f6c31985e';

/// The embedder to use right now, or null: semantic search needs the Student's opt-in, a verified embedder
/// (capability probe and Self_Test) and the installed model.

@ProviderFor(semanticSource)
final semanticSourceProvider = SemanticSourceProvider._();

/// The embedder to use right now, or null: semantic search needs the Student's opt-in, a verified embedder
/// (capability probe and Self_Test) and the installed model.

final class SemanticSourceProvider
    extends $FunctionalProvider<SemanticSource, SemanticSource, SemanticSource>
    with $Provider<SemanticSource> {
  /// The embedder to use right now, or null: semantic search needs the Student's opt-in, a verified embedder
  /// (capability probe and Self_Test) and the installed model.
  SemanticSourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'semanticSourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$semanticSourceHash();

  @$internal
  @override
  $ProviderElement<SemanticSource> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SemanticSource create(Ref ref) {
    return semanticSource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SemanticSource value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SemanticSource>(value),
    );
  }
}

String _$semanticSourceHash() => r'68f8e1b8b928e566757277f7ac7c9c63e5c4a97b';

@ProviderFor(retrievalService)
final retrievalServiceProvider = RetrievalServiceProvider._();

final class RetrievalServiceProvider
    extends
        $FunctionalProvider<
          AsyncValue<RetrievalService?>,
          RetrievalService?,
          FutureOr<RetrievalService?>
        >
    with
        $FutureModifier<RetrievalService?>,
        $FutureProvider<RetrievalService?> {
  RetrievalServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'retrievalServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$retrievalServiceHash();

  @$internal
  @override
  $FutureProviderElement<RetrievalService?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<RetrievalService?> create(Ref ref) {
    return retrievalService(ref);
  }
}

String _$retrievalServiceHash() => r'299ffa16ec1c810efb22b0c099ac4bb7c4badea5';

/// Whether the keyword-search warning is on screen. Shown by `SemanticFallbackBanner` above every screen, so it is
/// not tied to a search UI.

@ProviderFor(SemanticFallbackWarning)
final semanticFallbackWarningProvider = SemanticFallbackWarningProvider._();

/// Whether the keyword-search warning is on screen. Shown by `SemanticFallbackBanner` above every screen, so it is
/// not tied to a search UI.
final class SemanticFallbackWarningProvider
    extends $NotifierProvider<SemanticFallbackWarning, bool> {
  /// Whether the keyword-search warning is on screen. Shown by `SemanticFallbackBanner` above every screen, so it is
  /// not tied to a search UI.
  SemanticFallbackWarningProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'semanticFallbackWarningProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$semanticFallbackWarningHash();

  @$internal
  @override
  SemanticFallbackWarning create() => SemanticFallbackWarning();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$semanticFallbackWarningHash() =>
    r'74d994b11caefccb8a48118dd3801e45c51c3593';

/// Whether the keyword-search warning is on screen. Shown by `SemanticFallbackBanner` above every screen, so it is
/// not tied to a search UI.

abstract class _$SemanticFallbackWarning extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Runs the retrieval probes without a warning, so a screen that offers semantic search knows whether it is
/// possible (Requirement 33.13) and whether this is Safari or an iOS browser. Watched by `semanticSearchStatus`.

@ProviderFor(semanticSearchProbe)
final semanticSearchProbeProvider = SemanticSearchProbeProvider._();

/// Runs the retrieval probes without a warning, so a screen that offers semantic search knows whether it is
/// possible (Requirement 33.13) and whether this is Safari or an iOS browser. Watched by `semanticSearchStatus`.

final class SemanticSearchProbeProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Runs the retrieval probes without a warning, so a screen that offers semantic search knows whether it is
  /// possible (Requirement 33.13) and whether this is Safari or an iOS browser. Watched by `semanticSearchStatus`.
  SemanticSearchProbeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'semanticSearchProbeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$semanticSearchProbeHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return semanticSearchProbe(ref);
  }
}

String _$semanticSearchProbeHash() =>
    r'54f96bc6131e31b098aa3a4423de75369eba5685';

/// What the Student can do about semantic search now: offered, downloading, opted out, ready or not possible.

@ProviderFor(semanticSearchStatus)
final semanticSearchStatusProvider = SemanticSearchStatusProvider._();

/// What the Student can do about semantic search now: offered, downloading, opted out, ready or not possible.

final class SemanticSearchStatusProvider
    extends $FunctionalProvider<SemanticStatus, SemanticStatus, SemanticStatus>
    with $Provider<SemanticStatus> {
  /// What the Student can do about semantic search now: offered, downloading, opted out, ready or not possible.
  SemanticSearchStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'semanticSearchStatusProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$semanticSearchStatusHash();

  @$internal
  @override
  $ProviderElement<SemanticStatus> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SemanticStatus create(Ref ref) {
    return semanticSearchStatus(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SemanticStatus value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SemanticStatus>(value),
    );
  }
}

String _$semanticSearchStatusHash() =>
    r'e6ad74fc96167bfa24399f4fcb408b19812e6059';
