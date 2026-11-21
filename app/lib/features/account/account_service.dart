import 'package:dwino_ai/features/account/account_auth.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;

/// Account operations with the recent sign-in rule of Requirement 2. The screens keep the data the user entered
/// while the re-authentication prompt is open, because the prompt is only a callback that returns true or false.
class AccountService {
  final AccountAuth _auth;
  final DateTime Function() _now;
  AccountService(this._auth, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  List<String> get providerIds => _auth.providerIds;

  /// Whether the session is older than 5 minutes.
  Future<bool> needsReauthentication() async => !isRecentSignIn(await _auth.lastSignInTime(), _now());

  /// Runs [operation] with a recent sign-in. When the session is too old, or the server says so, [prompt] asks the
  /// user to sign in again and the operation then runs once more with the same arguments. A refused prompt throws
  /// [AccountCancelledException].
  Future<T> withRecentSignIn<T>({
    required Future<bool> Function() prompt,
    required Future<T> Function() operation,
  }) async {
    if (await needsReauthentication()) {
      if (!await prompt()) throw const AccountCancelledException();
    }
    try {
      return await operation();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      if (!await prompt()) throw const AccountCancelledException();
      return operation();
    }
  }

  Future<void> reauthenticateWithPassword(String password) => _auth.reauthenticateWithPassword(password);
  Future<void> reauthenticateWithProvider(SignInMethod method) => _auth.reauthenticateWithProvider(method);
  Future<void> linkPassword(String password, {required Future<bool> Function() prompt}) => withRecentSignIn(
    prompt: prompt,
    operation: () async {
      await _auth.linkPassword(password);
      await _auth.reload();
    },
  );
  Future<void> linkProvider(SignInMethod method, {required Future<bool> Function() prompt}) => withRecentSignIn(
    prompt: prompt,
    operation: () async {
      await _auth.linkProvider(method);
      await _auth.reload();
    },
  );

  /// Refuses to remove the last sign-in method (Requirement 2.4).
  Future<void> unlink(SignInMethod method, {required Future<bool> Function() prompt}) async {
    if (!canUnlink(_auth.providerIds, method.providerId)) throw const LastSignInMethodException();
    await withRecentSignIn(
      prompt: prompt,
      operation: () async {
        // Checked again inside the operation: the list may have changed while the prompt was open.
        if (!canUnlink(_auth.providerIds, method.providerId)) throw const LastSignInMethodException();
        await _auth.unlink(method.providerId);
        await _auth.reload();
      },
    );
  }

  /// Sends the verification link to [newEmail]. The old address stays active until the link is used.
  Future<void> changeEmail(String newEmail, {required Future<bool> Function() prompt}) =>
      withRecentSignIn(prompt: prompt, operation: () => _auth.verifyBeforeUpdateEmail(newEmail.trim()));
  Future<void> deleteAuthUser() => _auth.deleteUser();
}
