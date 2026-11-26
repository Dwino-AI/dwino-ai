// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/companion/companion_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.

@ProviderFor(companionResults)
final companionResultsProvider = CompanionResultsFamily._();

/// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.

final class CompanionResultsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<CompanionResult>>,
          List<CompanionResult>,
          FutureOr<List<CompanionResult>>
        >
    with
        $FutureModifier<List<CompanionResult>>,
        $FutureProvider<List<CompanionResult>> {
  /// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.
  CompanionResultsProvider._({
    required CompanionResultsFamily super.from,
    required (String, CompanionTool) super.argument,
  }) : super(
         retry: null,
         name: r'companionResultsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$companionResultsHash();

  @override
  String toString() {
    return r'companionResultsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<CompanionResult>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<CompanionResult>> create(Ref ref) {
    final argument = this.argument as (String, CompanionTool);
    return companionResults(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is CompanionResultsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$companionResultsHash() => r'68e649313176da10c8f9fd21ecaaaceb503c9e95';

/// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.

final class CompanionResultsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<CompanionResult>>,
          (String, CompanionTool)
        > {
  CompanionResultsFamily._()
    : super(
        retry: null,
        name: r'companionResultsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.

  CompanionResultsProvider call(String workspaceId, CompanionTool tool) =>
      CompanionResultsProvider._(argument: (workspaceId, tool), from: this);

  @override
  String toString() => r'companionResultsProvider';
}

/// The target language of Translate, remembered per user (Requirement 42.6).

@ProviderFor(TranslateTarget)
final translateTargetProvider = TranslateTargetProvider._();

/// The target language of Translate, remembered per user (Requirement 42.6).
final class TranslateTargetProvider
    extends $NotifierProvider<TranslateTarget, CompanionLanguage> {
  /// The target language of Translate, remembered per user (Requirement 42.6).
  TranslateTargetProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'translateTargetProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$translateTargetHash();

  @$internal
  @override
  TranslateTarget create() => TranslateTarget();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CompanionLanguage value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CompanionLanguage>(value),
    );
  }
}

String _$translateTargetHash() => r'be81275180856a03390f422a0130cd1017fce5c8';

/// The target language of Translate, remembered per user (Requirement 42.6).

abstract class _$TranslateTarget extends $Notifier<CompanionLanguage> {
  CompanionLanguage build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CompanionLanguage, CompanionLanguage>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CompanionLanguage, CompanionLanguage>,
              CompanionLanguage,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(companionRunGate)
final companionRunGateProvider = CompanionRunGateProvider._();

final class CompanionRunGateProvider
    extends
        $FunctionalProvider<
          CompanionRunGate,
          CompanionRunGate,
          CompanionRunGate
        >
    with $Provider<CompanionRunGate> {
  CompanionRunGateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'companionRunGateProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$companionRunGateHash();

  @$internal
  @override
  $ProviderElement<CompanionRunGate> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CompanionRunGate create(Ref ref) {
    return companionRunGate(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CompanionRunGate value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CompanionRunGate>(value),
    );
  }
}

String _$companionRunGateHash() => r'1e239e067015c0ca0acb4abaf7c402dd63c57221';

/// The summary text of a past session, or null when it has none yet.

@ProviderFor(pastSummary)
final pastSummaryProvider = PastSummaryFamily._();

/// The summary text of a past session, or null when it has none yet.

final class PastSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<SessionSummary?>,
          SessionSummary?,
          FutureOr<SessionSummary?>
        >
    with $FutureModifier<SessionSummary?>, $FutureProvider<SessionSummary?> {
  /// The summary text of a past session, or null when it has none yet.
  PastSummaryProvider._({
    required PastSummaryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'pastSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$pastSummaryHash();

  @override
  String toString() {
    return r'pastSummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<SessionSummary?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SessionSummary?> create(Ref ref) {
    final argument = this.argument as String;
    return pastSummary(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PastSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$pastSummaryHash() => r'aa76b9cc9361c7cbce2aa23bf1a09ac030395539';

/// The summary text of a past session, or null when it has none yet.

final class PastSummaryFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<SessionSummary?>, String> {
  PastSummaryFamily._()
    : super(
        retry: null,
        name: r'pastSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The summary text of a past session, or null when it has none yet.

  PastSummaryProvider call(String sessionId) =>
      PastSummaryProvider._(argument: sessionId, from: this);

  @override
  String toString() => r'pastSummaryProvider';
}
