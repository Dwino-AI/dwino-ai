// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/workspace/workspace_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Active Memberships of the signed-in user across Workspaces (collection-group query).

@ProviderFor(memberships)
final membershipsProvider = MembershipsProvider._();

/// Active Memberships of the signed-in user across Workspaces (collection-group query).

final class MembershipsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Membership>>,
          List<Membership>,
          Stream<List<Membership>>
        >
    with $FutureModifier<List<Membership>>, $StreamProvider<List<Membership>> {
  /// Active Memberships of the signed-in user across Workspaces (collection-group query).
  MembershipsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'membershipsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$membershipsHash();

  @$internal
  @override
  $StreamProviderElement<List<Membership>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Membership>> create(Ref ref) {
    return memberships(ref);
  }
}

String _$membershipsHash() => r'8e4d5f16024aa57c875a857e8c1745e5cbf1e440';

/// The Workspace document, for names and types. Auto-disposed with its screen.

@ProviderFor(workspace)
final workspaceProvider = WorkspaceFamily._();

/// The Workspace document, for names and types. Auto-disposed with its screen.

final class WorkspaceProvider
    extends
        $FunctionalProvider<
          AsyncValue<Workspace?>,
          Workspace?,
          Stream<Workspace?>
        >
    with $FutureModifier<Workspace?>, $StreamProvider<Workspace?> {
  /// The Workspace document, for names and types. Auto-disposed with its screen.
  WorkspaceProvider._({
    required WorkspaceFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'workspaceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$workspaceHash();

  @override
  String toString() {
    return r'workspaceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Workspace?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Workspace?> create(Ref ref) {
    final argument = this.argument as String;
    return workspace(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WorkspaceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$workspaceHash() => r'd1d14e16941a3772ee519399bc98c62757e22f9a';

/// The Workspace document, for names and types. Auto-disposed with its screen.

final class WorkspaceFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Workspace?>, String> {
  WorkspaceFamily._()
    : super(
        retry: null,
        name: r'workspaceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Workspace document, for names and types. Auto-disposed with its screen.

  WorkspaceProvider call(String workspaceId) =>
      WorkspaceProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'workspaceProvider';
}

@ProviderFor(creditBalance)
final creditBalanceProvider = CreditBalanceFamily._();

final class CreditBalanceProvider
    extends
        $FunctionalProvider<
          AsyncValue<CreditBalanceView>,
          CreditBalanceView,
          Stream<CreditBalanceView>
        >
    with
        $FutureModifier<CreditBalanceView>,
        $StreamProvider<CreditBalanceView> {
  CreditBalanceProvider._({
    required CreditBalanceFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'creditBalanceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$creditBalanceHash();

  @override
  String toString() {
    return r'creditBalanceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<CreditBalanceView> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CreditBalanceView> create(Ref ref) {
    final argument = this.argument as String;
    return creditBalance(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CreditBalanceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$creditBalanceHash() => r'f470cf017791a6ea4e4727a6f878230ad4e14638';

final class CreditBalanceFamily extends $Family
    with $FunctionalFamilyOverride<Stream<CreditBalanceView>, String> {
  CreditBalanceFamily._()
    : super(
        retry: null,
        name: r'creditBalanceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  CreditBalanceProvider call(String workspaceId) =>
      CreditBalanceProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'creditBalanceProvider';
}

/// The Active_Workspace for the workspace id in the current route (null on routes without one).

@ProviderFor(activeWorkspace)
final activeWorkspaceProvider = ActiveWorkspaceFamily._();

/// The Active_Workspace for the workspace id in the current route (null on routes without one).

final class ActiveWorkspaceProvider
    extends
        $FunctionalProvider<
          ActiveWorkspaceResolution?,
          ActiveWorkspaceResolution?,
          ActiveWorkspaceResolution?
        >
    with $Provider<ActiveWorkspaceResolution?> {
  /// The Active_Workspace for the workspace id in the current route (null on routes without one).
  ActiveWorkspaceProvider._({
    required ActiveWorkspaceFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'activeWorkspaceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$activeWorkspaceHash();

  @override
  String toString() {
    return r'activeWorkspaceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<ActiveWorkspaceResolution?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ActiveWorkspaceResolution? create(Ref ref) {
    final argument = this.argument as String?;
    return activeWorkspace(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ActiveWorkspaceResolution? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ActiveWorkspaceResolution?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActiveWorkspaceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$activeWorkspaceHash() => r'31108ee6b36b3e7a094fa914ad7c9845fbfc4c0f';

/// The Active_Workspace for the workspace id in the current route (null on routes without one).

final class ActiveWorkspaceFamily extends $Family
    with $FunctionalFamilyOverride<ActiveWorkspaceResolution?, String?> {
  ActiveWorkspaceFamily._()
    : super(
        retry: null,
        name: r'activeWorkspaceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Active_Workspace for the workspace id in the current route (null on routes without one).

  ActiveWorkspaceProvider call(String? routedWorkspaceId) =>
      ActiveWorkspaceProvider._(argument: routedWorkspaceId, from: this);

  @override
  String toString() => r'activeWorkspaceProvider';
}
