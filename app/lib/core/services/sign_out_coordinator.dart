import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A cleanup step that a feature registers to run when the user signs out (for example deleting the
/// Retrieval_Index and its checkpoints, or discarding unsent uploads).
typedef SignOutHook = Future<void> Function();

/// Registry of cleanup steps. Features add a hook when they create user data and never need to know who signs out.
class SignOutHooks {
  final List<SignOutHook> _hooks = [];

  /// Adds [hook]; the returned function removes it again.
  void Function() register(SignOutHook hook) {
    _hooks.add(hook);
    return () => _hooks.remove(hook);
  }

  List<SignOutHook> get all => List.unmodifiable(_hooks);
}

/// Everything that happens after Firebase Auth reports the sign-out (Requirement 1.10).
///
/// It runs when the auth state changes from signed in to signed out, whoever called `signOut` (the Firebase UI
/// widgets, the account screens or the revoked-account check). By then the providers that depend on the auth
/// snapshot have rebuilt and cancelled their Firestore listeners. This class runs the registered hooks, clears the
/// user-scoped preferences, then terminates Firestore and clears its persisted cache. The next Firestore call
/// starts a fresh instance with the same settings. Every step is isolated, so
/// one failure never skips the rest.
class SignOutCoordinator {
  final SignOutHooks hooks;
  final SharedPreferences prefs;
  final FirebaseFirestore? firestore;

  /// Extra steps that run last, for example clearing the stored Target_Path.
  final List<SignOutHook> finalizers;

  SignOutCoordinator({required this.hooks, required this.prefs, this.firestore, this.finalizers = const []});

  Future<void> cleanUp() async {
    for (final hook in hooks.all) {
      await _guard(hook);
    }
    await _guard(() => clearUserScopedPreferences(prefs));
    final db = firestore;
    if (db != null) {
      await _guard(db.terminate);
      await _guard(db.clearPersistence);
    }
    for (final step in finalizers) {
      await _guard(step);
    }
  }

  Future<void> _guard(Future<void> Function() step) async {
    try {
      await step();
    } catch (error, stack) {
      AppLog.error(LogCode.signOutStepFailed, error: error, stackTrace: stack);
    }
  }
}
