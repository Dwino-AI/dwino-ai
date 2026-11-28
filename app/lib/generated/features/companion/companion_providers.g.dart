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

/// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
/// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.

@ProviderFor(recentStudyContext)
final recentStudyContextProvider = RecentStudyContextFamily._();

/// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
/// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.

final class RecentStudyContextProvider
    extends
        $FunctionalProvider<
          AsyncValue<StudyContext>,
          StudyContext,
          FutureOr<StudyContext>
        >
    with $FutureModifier<StudyContext>, $FutureProvider<StudyContext> {
  /// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
  /// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.
  RecentStudyContextProvider._({
    required RecentStudyContextFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'recentStudyContextProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$recentStudyContextHash();

  @override
  String toString() {
    return r'recentStudyContextProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<StudyContext> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<StudyContext> create(Ref ref) {
    final argument = this.argument as String;
    return recentStudyContext(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RecentStudyContextProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$recentStudyContextHash() =>
    r'7fc9aab47f101ba45610ef98b119190ba002cc79';

/// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
/// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.

final class RecentStudyContextFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<StudyContext>, String> {
  RecentStudyContextFamily._()
    : super(
        retry: null,
        name: r'recentStudyContextProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
  /// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.

  RecentStudyContextProvider call(String workspaceId) =>
      RecentStudyContextProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'recentStudyContextProvider';
}
