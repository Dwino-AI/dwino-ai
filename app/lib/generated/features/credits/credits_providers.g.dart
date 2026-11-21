// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/credits/credits_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).

@ProviderFor(LedgerList)
final ledgerListProvider = LedgerListFamily._();

/// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).
final class LedgerListProvider
    extends $NotifierProvider<LedgerList, LedgerListState> {
  /// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).
  LedgerListProvider._({
    required LedgerListFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'ledgerListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerListHash();

  @override
  String toString() {
    return r'ledgerListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  LedgerList create() => LedgerList();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerListState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerListState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerListHash() => r'38ebedfe365f1cca77c4732cf56e53a84299f12f';

/// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).

final class LedgerListFamily extends $Family
    with
        $ClassFamilyOverride<
          LedgerList,
          LedgerListState,
          LedgerListState,
          LedgerListState,
          String
        > {
  LedgerListFamily._()
    : super(
        retry: null,
        name: r'ledgerListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).

  LedgerListProvider call(String workspaceId) =>
      LedgerListProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'ledgerListProvider';
}

/// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).

abstract class _$LedgerList extends $Notifier<LedgerListState> {
  late final _$args = ref.$arg as String;
  String get workspaceId => _$args;

  LedgerListState build(String workspaceId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LedgerListState, LedgerListState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LedgerListState, LedgerListState>,
              LedgerListState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
/// the month or of the week, whichever is earlier, at most 20 pages.

@ProviderFor(spending)
final spendingProvider = SpendingFamily._();

/// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
/// the month or of the week, whichever is earlier, at most 20 pages.

final class SpendingProvider
    extends
        $FunctionalProvider<
          AsyncValue<SpendingSummary>,
          SpendingSummary,
          FutureOr<SpendingSummary>
        >
    with $FutureModifier<SpendingSummary>, $FutureProvider<SpendingSummary> {
  /// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
  /// the month or of the week, whichever is earlier, at most 20 pages.
  SpendingProvider._({
    required SpendingFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'spendingProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$spendingHash();

  @override
  String toString() {
    return r'spendingProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<SpendingSummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SpendingSummary> create(Ref ref) {
    final argument = this.argument as String;
    return spending(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SpendingProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$spendingHash() => r'3330325a39affc8dd6bf0b79361f732e8781655b';

/// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
/// the month or of the week, whichever is earlier, at most 20 pages.

final class SpendingFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<SpendingSummary>, String> {
  SpendingFamily._()
    : super(
        retry: null,
        name: r'spendingProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
  /// the month or of the week, whichever is earlier, at most 20 pages.

  SpendingProvider call(String workspaceId) =>
      SpendingProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'spendingProvider';
}

/// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.

@ProviderFor(sessionTitle)
final sessionTitleProvider = SessionTitleFamily._();

/// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.

final class SessionTitleProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  /// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.
  SessionTitleProvider._({
    required SessionTitleFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'sessionTitleProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$sessionTitleHash();

  @override
  String toString() {
    return r'sessionTitleProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    final argument = this.argument as String;
    return sessionTitle(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SessionTitleProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$sessionTitleHash() => r'30f40dbbefc54fabd56a1310df8a6e5756ad069f';

/// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.

final class SessionTitleFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<String?>, String> {
  SessionTitleFamily._()
    : super(
        retry: null,
        name: r'sessionTitleProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.

  SessionTitleProvider call(String sessionId) =>
      SessionTitleProvider._(argument: sessionId, from: this);

  @override
  String toString() => r'sessionTitleProvider';
}
