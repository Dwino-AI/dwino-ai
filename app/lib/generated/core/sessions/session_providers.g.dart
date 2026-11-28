// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/sessions/session_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(sessionDeletionService)
final sessionDeletionServiceProvider = SessionDeletionServiceProvider._();

final class SessionDeletionServiceProvider
    extends
        $FunctionalProvider<
          SessionDeletionService?,
          SessionDeletionService?,
          SessionDeletionService?
        >
    with $Provider<SessionDeletionService?> {
  SessionDeletionServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionDeletionServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionDeletionServiceHash();

  @$internal
  @override
  $ProviderElement<SessionDeletionService?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SessionDeletionService? create(Ref ref) {
    return sessionDeletionService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SessionDeletionService? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SessionDeletionService?>(value),
    );
  }
}

String _$sessionDeletionServiceHash() =>
    r'1e7db8320704e6adce708015b9e7a89cc12d163f';

/// Finishes interrupted deletions once per signed-in user, at start and before any list is shown. Watched by the
/// app root.

@ProviderFor(sessionDeletionResume)
final sessionDeletionResumeProvider = SessionDeletionResumeProvider._();

/// Finishes interrupted deletions once per signed-in user, at start and before any list is shown. Watched by the
/// app root.

final class SessionDeletionResumeProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Finishes interrupted deletions once per signed-in user, at start and before any list is shown. Watched by the
  /// app root.
  SessionDeletionResumeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionDeletionResumeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionDeletionResumeHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return sessionDeletionResume(ref);
  }
}

String _$sessionDeletionResumeHash() =>
    r'c2fcdeaccb82811d9d7426faa88dee72b3ea7010';

/// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.

@ProviderFor(SessionList)
final sessionListProvider = SessionListFamily._();

/// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.
final class SessionListProvider
    extends $AsyncNotifierProvider<SessionList, SessionListState> {
  /// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.
  SessionListProvider._({
    required SessionListFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'sessionListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$sessionListHash();

  @override
  String toString() {
    return r'sessionListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  SessionList create() => SessionList();

  @override
  bool operator ==(Object other) {
    return other is SessionListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$sessionListHash() => r'82804058814dc9982c5644983b4eea248297ccfd';

/// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.

final class SessionListFamily extends $Family
    with
        $ClassFamilyOverride<
          SessionList,
          AsyncValue<SessionListState>,
          SessionListState,
          FutureOr<SessionListState>,
          String
        > {
  SessionListFamily._()
    : super(
        retry: null,
        name: r'sessionListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.

  SessionListProvider call(String workspaceId) =>
      SessionListProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'sessionListProvider';
}

/// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.

abstract class _$SessionList extends $AsyncNotifier<SessionListState> {
  late final _$args = ref.$arg as String;
  String get workspaceId => _$args;

  FutureOr<SessionListState> build(String workspaceId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<SessionListState>, SessionListState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<SessionListState>, SessionListState>,
              AsyncValue<SessionListState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// Creates a session in the Active_Workspace and returns its id (Requirement 18.2). Kept alive so a creation that
/// outlives the button (navigation, rebuild) still completes.

@ProviderFor(SessionStarter)
final sessionStarterProvider = SessionStarterProvider._();

/// Creates a session in the Active_Workspace and returns its id (Requirement 18.2). Kept alive so a creation that
/// outlives the button (navigation, rebuild) still completes.
final class SessionStarterProvider
    extends $NotifierProvider<SessionStarter, bool> {
  /// Creates a session in the Active_Workspace and returns its id (Requirement 18.2). Kept alive so a creation that
  /// outlives the button (navigation, rebuild) still completes.
  SessionStarterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionStarterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionStarterHash();

  @$internal
  @override
  SessionStarter create() => SessionStarter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$sessionStarterHash() => r'dd4a713c7a11031e152d8a8ac12448818cd7acab';

/// Creates a session in the Active_Workspace and returns its id (Requirement 18.2). Kept alive so a creation that
/// outlives the button (navigation, rebuild) still completes.

abstract class _$SessionStarter extends $Notifier<bool> {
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

/// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.

@ProviderFor(pastSummary)
final pastSummaryProvider = PastSummaryFamily._();

/// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.

final class PastSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<SessionSummary?>,
          SessionSummary?,
          FutureOr<SessionSummary?>
        >
    with $FutureModifier<SessionSummary?>, $FutureProvider<SessionSummary?> {
  /// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.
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

/// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.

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

  /// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.

  PastSummaryProvider call(String sessionId) =>
      PastSummaryProvider._(argument: sessionId, from: this);

  @override
  String toString() => r'pastSummaryProvider';
}
