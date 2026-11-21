// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/credits/credit_request_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.

@ProviderFor(creditRequest)
final creditRequestProvider = CreditRequestFamily._();

/// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.

final class CreditRequestProvider
    extends
        $FunctionalProvider<
          AsyncValue<CreditRequest?>,
          CreditRequest?,
          Stream<CreditRequest?>
        >
    with $FutureModifier<CreditRequest?>, $StreamProvider<CreditRequest?> {
  /// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.
  CreditRequestProvider._({
    required CreditRequestFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'creditRequestProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$creditRequestHash();

  @override
  String toString() {
    return r'creditRequestProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<CreditRequest?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CreditRequest?> create(Ref ref) {
    final argument = this.argument as String;
    return creditRequest(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CreditRequestProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$creditRequestHash() => r'3d26b7858c332c2b53b774aa12445644635af2de';

/// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.

final class CreditRequestFamily extends $Family
    with $FunctionalFamilyOverride<Stream<CreditRequest?>, String> {
  CreditRequestFamily._()
    : super(
        retry: null,
        name: r'creditRequestProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.

  CreditRequestProvider call(String workspaceId) =>
      CreditRequestProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'creditRequestProvider';
}

/// True while the signed-in user is a minor without recorded parental consent.

@ProviderFor(needsParentalConsent)
final needsParentalConsentProvider = NeedsParentalConsentProvider._();

/// True while the signed-in user is a minor without recorded parental consent.

final class NeedsParentalConsentProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// True while the signed-in user is a minor without recorded parental consent.
  NeedsParentalConsentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'needsParentalConsentProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$needsParentalConsentHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return needsParentalConsent(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$needsParentalConsentHash() =>
    r'f93eec43c23e540202958bf353c887e4ddd07161';

/// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.

@ProviderFor(creditRequestInputs)
final creditRequestInputsProvider = CreditRequestInputsFamily._();

/// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.

final class CreditRequestInputsProvider
    extends
        $FunctionalProvider<
          CreditRequestInputs?,
          CreditRequestInputs?,
          CreditRequestInputs?
        >
    with $Provider<CreditRequestInputs?> {
  /// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.
  CreditRequestInputsProvider._({
    required CreditRequestInputsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'creditRequestInputsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$creditRequestInputsHash();

  @override
  String toString() {
    return r'creditRequestInputsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<CreditRequestInputs?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CreditRequestInputs? create(Ref ref) {
    final argument = this.argument as String;
    return creditRequestInputs(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreditRequestInputs? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreditRequestInputs?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CreditRequestInputsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$creditRequestInputsHash() =>
    r'906842385a4e87ba1e37b7dc438caaeb84988f59';

/// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.

final class CreditRequestInputsFamily extends $Family
    with $FunctionalFamilyOverride<CreditRequestInputs?, String> {
  CreditRequestInputsFamily._()
    : super(
        retry: null,
        name: r'creditRequestInputsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.

  CreditRequestInputsProvider call(String workspaceId) =>
      CreditRequestInputsProvider._(argument: workspaceId, from: this);

  @override
  String toString() => r'creditRequestInputsProvider';
}

/// Remembers that the dialog after onboarding was shown (user-scoped, so it is cleared at sign-out).

@ProviderFor(CreditRequestDialogShown)
final creditRequestDialogShownProvider = CreditRequestDialogShownProvider._();

/// Remembers that the dialog after onboarding was shown (user-scoped, so it is cleared at sign-out).
final class CreditRequestDialogShownProvider
    extends $NotifierProvider<CreditRequestDialogShown, bool> {
  /// Remembers that the dialog after onboarding was shown (user-scoped, so it is cleared at sign-out).
  CreditRequestDialogShownProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creditRequestDialogShownProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creditRequestDialogShownHash();

  @$internal
  @override
  CreditRequestDialogShown create() => CreditRequestDialogShown();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$creditRequestDialogShownHash() =>
    r'2ceafd4be11c5b2e20a20d55797ca6c0120ab021';

/// Remembers that the dialog after onboarding was shown (user-scoped, so it is cleared at sign-out).

abstract class _$CreditRequestDialogShown extends $Notifier<bool> {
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
