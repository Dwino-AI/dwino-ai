// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/account/account_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(accountAuth)
final accountAuthProvider = AccountAuthProvider._();

final class AccountAuthProvider
    extends $FunctionalProvider<AccountAuth, AccountAuth, AccountAuth>
    with $Provider<AccountAuth> {
  AccountAuthProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountAuthProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountAuthHash();

  @$internal
  @override
  $ProviderElement<AccountAuth> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AccountAuth create(Ref ref) {
    return accountAuth(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountAuth value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountAuth>(value),
    );
  }
}

String _$accountAuthHash() => r'f2a5d83792342f6b32caa4595b6cc5372ffc39d4';

@ProviderFor(accountService)
final accountServiceProvider = AccountServiceProvider._();

final class AccountServiceProvider
    extends $FunctionalProvider<AccountService, AccountService, AccountService>
    with $Provider<AccountService> {
  AccountServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountServiceHash();

  @$internal
  @override
  $ProviderElement<AccountService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AccountService create(Ref ref) {
    return accountService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountService>(value),
    );
  }
}

String _$accountServiceHash() => r'aa015d8194f1440b94fcdeeb9a4af1ab63a1a1b4';

/// The methods this build offers: those that bootstrap configured for the sign-in screen, so dev and staging (email
/// and password only) never offer Google or Apple.

@ProviderFor(availableSignInMethods)
final availableSignInMethodsProvider = AvailableSignInMethodsProvider._();

/// The methods this build offers: those that bootstrap configured for the sign-in screen, so dev and staging (email
/// and password only) never offer Google or Apple.

final class AvailableSignInMethodsProvider
    extends
        $FunctionalProvider<
          Set<SignInMethod>,
          Set<SignInMethod>,
          Set<SignInMethod>
        >
    with $Provider<Set<SignInMethod>> {
  /// The methods this build offers: those that bootstrap configured for the sign-in screen, so dev and staging (email
  /// and password only) never offer Google or Apple.
  AvailableSignInMethodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'availableSignInMethodsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$availableSignInMethodsHash();

  @$internal
  @override
  $ProviderElement<Set<SignInMethod>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Set<SignInMethod> create(Ref ref) {
    return availableSignInMethods(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<SignInMethod> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<SignInMethod>>(value),
    );
  }
}

String _$availableSignInMethodsHash() =>
    r'02cd8dd6e28cfaf0ebd37083c5dc100043df3852';
