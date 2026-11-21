import 'dart:async';

import 'package:dwino_ai/core/services/firestore_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/sign_out_coordinator.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/auth/auth_error_categories.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/auth/auth_session.g.dart';

/// Cleanup steps that features register for sign-out (for example the Retrieval_Index in task 33).
@Riverpod(keepAlive: true)
SignOutHooks signOutHooks(Ref ref) => SignOutHooks();

@Riverpod(keepAlive: true)
SignOutCoordinator signOutCoordinator(Ref ref) => SignOutCoordinator(
  hooks: ref.watch(signOutHooksProvider),
  prefs: ref.watch(sharedPreferencesProvider),
  firestore: ref.watch(firestoreProvider),
);

/// Why the app signed the user out by itself, shown once on the sign-in screen (Requirement 1.11).
@Riverpod(keepAlive: true)
class SignOutReason extends _$SignOutReason {
  @override
  AuthErrorCategory? build() => null;

  void set(AuthErrorCategory? category) => state = category;
}

/// Watches the auth session for the app lifetime:
/// - runs the sign-out clean-up on every transition from signed in to signed out (Requirement 1.10);
/// - at start and on each return to the foreground, reloads the user and signs out an account that was disabled,
///   deleted or revoked, recording the reason (Requirement 1.11).
@Riverpod(keepAlive: true)
class AuthSessionWatcher extends _$AuthSessionWatcher {
  bool _wasSignedIn = false;

  @override
  void build() {
    ref.listen(authSnapshotProvider, (_, next) {
      final snapshot = next.value;
      if (snapshot == null) return;
      if (_wasSignedIn && snapshot.state == AuthState.signedOut) {
        unawaited(ref.read(signOutCoordinatorProvider).cleanUp());
      }
      _wasSignedIn = snapshot.isSignedIn;
    }, fireImmediately: true);
    final listener = AppLifecycleListener(onResume: () => unawaited(checkAccount()));
    ref.onDispose(listener.dispose);
    unawaited(checkAccount());
  }

  Future<void> checkAccount() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) return;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      if (!isAccountRevoked(e.code)) return; // Network and other transient errors keep the session.
      ref.read(signOutReasonProvider.notifier).set(AuthErrorCategory.accountDisabled);
      await auth.signOut();
    }
  }
}
