import 'dart:async';

import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart' as ui;
import 'package:firebase_ui_oauth/firebase_ui_oauth.dart' show OAuthListener;
import 'package:firebase_ui_oauth_google/firebase_ui_oauth_google.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// The user cancelled a provider sign-in or the re-authentication prompt.
class AccountCancelledException implements Exception {
  const AccountCancelledException();
}

/// The unlink would remove the last sign-in method (Requirement 2.4).
class LastSignInMethodException implements Exception {
  const LastSignInMethodException();
}

/// The Firebase Auth operations of the account screens, behind an interface so the service logic runs in tests
/// without a device. Sign-in and sign-up themselves stay with the Firebase UI screens.
abstract interface class AccountAuth {
  String? get email;
  List<String> get providerIds;

  /// When the current session last proved the user's identity, from a refreshed ID token. Null when unknown.
  Future<DateTime?> lastSignInTime();
  Future<void> reauthenticateWithPassword(String password);

  /// Google or Apple. Throws [AccountCancelledException] when the user closes the provider prompt.
  Future<void> reauthenticateWithProvider(SignInMethod method);
  Future<void> linkPassword(String password);
  Future<void> linkProvider(SignInMethod method);
  Future<void> unlink(String providerId);

  /// Sends a verification link to [newEmail]; the old address stays active until the link is used.
  Future<void> verifyBeforeUpdateEmail(String newEmail);
  Future<void> deleteUser();

  /// Refreshes the user so the provider list and email shown are current.
  Future<void> reload();
}

class FirebaseAccountAuth implements AccountAuth {
  final FirebaseAuth _auth;
  FirebaseAccountAuth(this._auth);
  User get _user {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'no-current-user');
    return user;
  }

  @override
  String? get email => _auth.currentUser?.email;
  @override
  List<String> get providerIds => [for (final p in _auth.currentUser?.providerData ?? const <UserInfo>[]) p.providerId];
  @override
  Future<DateTime?> lastSignInTime() async => (await _user.getIdTokenResult(true)).authTime;
  @override
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _user;
    final address = user.email;
    if (address == null) throw FirebaseAuthException(code: 'invalid-email');
    await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: address, password: password));
  }

  @override
  Future<void> reauthenticateWithProvider(SignInMethod method) async {
    final user = _user;
    switch (method) {
      case SignInMethod.google when kIsWeb:
        await user.reauthenticateWithPopup(GoogleAuthProvider());
      case SignInMethod.google:
        await user.reauthenticateWithCredential(await _googleCredential());
      case SignInMethod.apple:
        await user.reauthenticateWithProvider(_apple());
      case SignInMethod.password:
        throw ArgumentError('Use reauthenticateWithPassword');
    }
  }

  @override
  Future<void> linkPassword(String password) async {
    final user = _user;
    final address = user.email;
    if (address == null) throw FirebaseAuthException(code: 'invalid-email');
    await user.linkWithCredential(EmailAuthProvider.credential(email: address, password: password));
  }

  @override
  Future<void> linkProvider(SignInMethod method) async {
    final user = _user;
    switch (method) {
      case SignInMethod.google when kIsWeb:
        await user.linkWithPopup(GoogleAuthProvider());
      case SignInMethod.google:
        await user.linkWithCredential(await _googleCredential());
      case SignInMethod.apple:
        await user.linkWithProvider(_apple());
      case SignInMethod.password:
        throw ArgumentError('Use linkPassword');
    }
  }

  @override
  Future<void> unlink(String providerId) async {
    await _user.unlink(providerId);
  }

  @override
  Future<void> verifyBeforeUpdateEmail(String newEmail) => _user.verifyBeforeUpdateEmail(newEmail);
  @override
  Future<void> deleteUser() => _user.delete();
  @override
  Future<void> reload() => _user.reload();
  AppleAuthProvider _apple() => AppleAuthProvider()..addScope('email');

  /// Gets a Google credential through the Google provider that bootstrap configured for the Firebase UI screens, so
  /// the Google Sign-In plugin is initialised once and with the same client ids. The provider reports a credential
  /// and nothing else because the action is `none`.
  Future<AuthCredential> _googleCredential() {
    final google = ui.FirebaseUIAuth.providersFor(_auth.app).whereType<GoogleProvider>().firstOrNull;
    if (google == null) throw FirebaseAuthException(code: 'operation-not-allowed');
    final completer = Completer<AuthCredential>();
    google
      ..auth = _auth
      ..authListener = _CredentialListener(google, _auth, completer);
    google.mobileSignIn(ui.AuthAction.none);
    return completer.future;
  }
}

class _CredentialListener extends OAuthListener {
  @override
  final ui.AuthProvider provider;
  @override
  final FirebaseAuth auth;
  final Completer<AuthCredential> _completer;
  _CredentialListener(this.provider, this.auth, this._completer);
  @override
  void onCredentialReceived(AuthCredential credential) {
    if (!_completer.isCompleted) _completer.complete(credential);
  }

  @override
  void onError(Object error) {
    if (_completer.isCompleted) return;
    _completer.completeError(error is ui.AuthCancelledException ? const AccountCancelledException() : error);
  }

  @override
  void onCanceled() => onError(const AccountCancelledException());
  @override
  void onBeforeSignIn() {}
  @override
  void onSignedIn(UserCredential credential) {}
  @override
  void onCredentialLinked(AuthCredential credential) {}
  @override
  void onMFARequired(MultiFactorResolver resolver) => onError(FirebaseAuthException(code: 'second-factor-required'));
}
