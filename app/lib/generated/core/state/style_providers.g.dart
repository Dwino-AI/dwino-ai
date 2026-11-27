// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/style_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The look a signed-in user picked before their profile exists (during onboarding). It is written to the profile
/// when onboarding completes. Kept in a user-scoped preference so it survives a restart in the middle of onboarding
/// and is removed on sign-out.

@ProviderFor(PendingUiStyle)
final pendingUiStyleProvider = PendingUiStyleProvider._();

/// The look a signed-in user picked before their profile exists (during onboarding). It is written to the profile
/// when onboarding completes. Kept in a user-scoped preference so it survives a restart in the middle of onboarding
/// and is removed on sign-out.
final class PendingUiStyleProvider
    extends $NotifierProvider<PendingUiStyle, UiStyle> {
  /// The look a signed-in user picked before their profile exists (during onboarding). It is written to the profile
  /// when onboarding completes. Kept in a user-scoped preference so it survives a restart in the middle of onboarding
  /// and is removed on sign-out.
  PendingUiStyleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingUiStyleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingUiStyleHash();

  @$internal
  @override
  PendingUiStyle create() => PendingUiStyle();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UiStyle value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UiStyle>(value),
    );
  }
}

String _$pendingUiStyleHash() => r'f9bb6940cd916ef46e5891d7fb422bcef3cc6f16';

/// The look a signed-in user picked before their profile exists (during onboarding). It is written to the profile
/// when onboarding completes. Kept in a user-scoped preference so it survives a restart in the middle of onboarding
/// and is removed on sign-out.

abstract class _$PendingUiStyle extends $Notifier<UiStyle> {
  UiStyle build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<UiStyle, UiStyle>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<UiStyle, UiStyle>,
              UiStyle,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Counts the failures to save the look. The app shell shows a toast each time it grows.

@ProviderFor(UiStyleSaveFailures)
final uiStyleSaveFailuresProvider = UiStyleSaveFailuresProvider._();

/// Counts the failures to save the look. The app shell shows a toast each time it grows.
final class UiStyleSaveFailuresProvider
    extends $NotifierProvider<UiStyleSaveFailures, int> {
  /// Counts the failures to save the look. The app shell shows a toast each time it grows.
  UiStyleSaveFailuresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'uiStyleSaveFailuresProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$uiStyleSaveFailuresHash();

  @$internal
  @override
  UiStyleSaveFailures create() => UiStyleSaveFailures();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$uiStyleSaveFailuresHash() =>
    r'510b7fd101cbcdd93b3ebbe358fb93c133feb2b3';

/// Counts the failures to save the look. The app shell shows a toast each time it grows.

abstract class _$UiStyleSaveFailures extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The look of the app.
///
/// While nobody is signed in, or the account is not known yet (loading, sign-in, email verification), it is the
/// device copy (key `uiStyle`, not user-scoped, so it applies from the first frame). While a user is signed in the
/// profile is the source of truth and the device copy only follows it: a profile without a valid `uiStyle`, or no
/// profile yet (onboarding), means the Standard style. Brightness is separate and never leaves the device.

@ProviderFor(UiStyleChoice)
final uiStyleChoiceProvider = UiStyleChoiceProvider._();

/// The look of the app.
///
/// While nobody is signed in, or the account is not known yet (loading, sign-in, email verification), it is the
/// device copy (key `uiStyle`, not user-scoped, so it applies from the first frame). While a user is signed in the
/// profile is the source of truth and the device copy only follows it: a profile without a valid `uiStyle`, or no
/// profile yet (onboarding), means the Standard style. Brightness is separate and never leaves the device.
final class UiStyleChoiceProvider
    extends $NotifierProvider<UiStyleChoice, UiStyle> {
  /// The look of the app.
  ///
  /// While nobody is signed in, or the account is not known yet (loading, sign-in, email verification), it is the
  /// device copy (key `uiStyle`, not user-scoped, so it applies from the first frame). While a user is signed in the
  /// profile is the source of truth and the device copy only follows it: a profile without a valid `uiStyle`, or no
  /// profile yet (onboarding), means the Standard style. Brightness is separate and never leaves the device.
  UiStyleChoiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'uiStyleChoiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$uiStyleChoiceHash();

  @$internal
  @override
  UiStyleChoice create() => UiStyleChoice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UiStyle value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UiStyle>(value),
    );
  }
}

String _$uiStyleChoiceHash() => r'bcc595fd4b6e6228374b84a0d3bca56a1c7afb34';

/// The look of the app.
///
/// While nobody is signed in, or the account is not known yet (loading, sign-in, email verification), it is the
/// device copy (key `uiStyle`, not user-scoped, so it applies from the first frame). While a user is signed in the
/// profile is the source of truth and the device copy only follows it: a profile without a valid `uiStyle`, or no
/// profile yet (onboarding), means the Standard style. Brightness is separate and never leaves the device.

abstract class _$UiStyleChoice extends $Notifier<UiStyle> {
  UiStyle build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<UiStyle, UiStyle>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<UiStyle, UiStyle>,
              UiStyle,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
