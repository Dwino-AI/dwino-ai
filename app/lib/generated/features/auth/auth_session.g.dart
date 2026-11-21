// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/auth/auth_session.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Cleanup steps that features register for sign-out (for example the Retrieval_Index in task 33).

@ProviderFor(signOutHooks)
final signOutHooksProvider = SignOutHooksProvider._();

/// Cleanup steps that features register for sign-out (for example the Retrieval_Index in task 33).

final class SignOutHooksProvider
    extends $FunctionalProvider<SignOutHooks, SignOutHooks, SignOutHooks>
    with $Provider<SignOutHooks> {
  /// Cleanup steps that features register for sign-out (for example the Retrieval_Index in task 33).
  SignOutHooksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signOutHooksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signOutHooksHash();

  @$internal
  @override
  $ProviderElement<SignOutHooks> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SignOutHooks create(Ref ref) {
    return signOutHooks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SignOutHooks value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SignOutHooks>(value),
    );
  }
}

String _$signOutHooksHash() => r'd29924c0ed4ebc263c1bfc9ecdcdb685ce05e98b';

@ProviderFor(signOutCoordinator)
final signOutCoordinatorProvider = SignOutCoordinatorProvider._();

final class SignOutCoordinatorProvider
    extends
        $FunctionalProvider<
          SignOutCoordinator,
          SignOutCoordinator,
          SignOutCoordinator
        >
    with $Provider<SignOutCoordinator> {
  SignOutCoordinatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signOutCoordinatorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signOutCoordinatorHash();

  @$internal
  @override
  $ProviderElement<SignOutCoordinator> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SignOutCoordinator create(Ref ref) {
    return signOutCoordinator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SignOutCoordinator value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SignOutCoordinator>(value),
    );
  }
}

String _$signOutCoordinatorHash() =>
    r'0980bf4f5dd746507e8340373c199473f62f2c6d';

/// Why the app signed the user out by itself, shown once on the sign-in screen (Requirement 1.11).

@ProviderFor(SignOutReason)
final signOutReasonProvider = SignOutReasonProvider._();

/// Why the app signed the user out by itself, shown once on the sign-in screen (Requirement 1.11).
final class SignOutReasonProvider
    extends $NotifierProvider<SignOutReason, AuthErrorCategory?> {
  /// Why the app signed the user out by itself, shown once on the sign-in screen (Requirement 1.11).
  SignOutReasonProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signOutReasonProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signOutReasonHash();

  @$internal
  @override
  SignOutReason create() => SignOutReason();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthErrorCategory? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthErrorCategory?>(value),
    );
  }
}

String _$signOutReasonHash() => r'bb7c86e8befd966b2ddab445ea707dcf403511e3';

/// Why the app signed the user out by itself, shown once on the sign-in screen (Requirement 1.11).

abstract class _$SignOutReason extends $Notifier<AuthErrorCategory?> {
  AuthErrorCategory? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AuthErrorCategory?, AuthErrorCategory?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AuthErrorCategory?, AuthErrorCategory?>,
              AuthErrorCategory?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Watches the auth session for the app lifetime:
/// - runs the sign-out clean-up on every transition from signed in to signed out (Requirement 1.10);
/// - at start and on each return to the foreground, reloads the user and signs out an account that was disabled,
///   deleted or revoked, recording the reason (Requirement 1.11).

@ProviderFor(AuthSessionWatcher)
final authSessionWatcherProvider = AuthSessionWatcherProvider._();

/// Watches the auth session for the app lifetime:
/// - runs the sign-out clean-up on every transition from signed in to signed out (Requirement 1.10);
/// - at start and on each return to the foreground, reloads the user and signs out an account that was disabled,
///   deleted or revoked, recording the reason (Requirement 1.11).
final class AuthSessionWatcherProvider
    extends $NotifierProvider<AuthSessionWatcher, void> {
  /// Watches the auth session for the app lifetime:
  /// - runs the sign-out clean-up on every transition from signed in to signed out (Requirement 1.10);
  /// - at start and on each return to the foreground, reloads the user and signs out an account that was disabled,
  ///   deleted or revoked, recording the reason (Requirement 1.11).
  AuthSessionWatcherProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authSessionWatcherProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authSessionWatcherHash();

  @$internal
  @override
  AuthSessionWatcher create() => AuthSessionWatcher();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$authSessionWatcherHash() =>
    r'ebef79c3fe31ea25afbb144056d31ee565a1643b';

/// Watches the auth session for the app lifetime:
/// - runs the sign-out clean-up on every transition from signed in to signed out (Requirement 1.10);
/// - at start and on each return to the foreground, reloads the user and signs out an account that was disabled,
///   deleted or revoked, recording the reason (Requirement 1.11).

abstract class _$AuthSessionWatcher extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
