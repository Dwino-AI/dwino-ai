import 'package:dwino_ai/core/utils/app_error.dart';

// Pure Dart: no Firebase import, so Property 46 runs without a device.

/// Maps a Firebase Auth error code to exactly one category. The function is total: a code that is not listed
/// falls into [AuthErrorCategory.other]. The sign-in forms stay usable after any error, so a retry is always possible.
AuthErrorCategory categorizeAuthCode(String code) {
  // Platform SDKs add prefixes such as `auth/` (web) or `firebase_auth/`; the bare code decides.
  final bare = code.toLowerCase().replaceFirst(RegExp(r'^(firebase_auth|auth)/'), '').replaceAll('_', '-');
  switch (bare) {
    case 'invalid-credential':
    case 'invalid-login-credentials':
    case 'wrong-password':
    case 'user-not-found':
    case 'invalid-email':
    case 'invalid-verification-code':
    case 'invalid-verification-id':
    case 'missing-password':
    case 'weak-password':
      return AuthErrorCategory.invalidCredentials;
    case 'network-request-failed':
    case 'network-error':
    case 'unavailable':
      return AuthErrorCategory.networkUnavailable;
    case 'account-exists-with-different-credential':
    case 'email-already-in-use':
    case 'credential-already-in-use':
    case 'provider-already-linked':
      return AuthErrorCategory.accountExistsWithOtherProvider;
    case 'popup-closed-by-user':
    case 'cancelled-popup-request':
    case 'web-context-canceled':
    case 'web-context-cancelled':
    case 'user-cancelled':
    case 'canceled':
    case 'cancelled':
    case 'sign-in-canceled':
    case 'sign-in-cancelled':
      return AuthErrorCategory.cancelled;
    case 'too-many-requests':
    case 'quota-exceeded':
      return AuthErrorCategory.tooManyAttempts;
    case 'user-disabled':
    case 'user-token-expired':
    case 'user-mismatch':
    case 'requires-recent-login-disabled':
      return AuthErrorCategory.accountDisabled;
    default:
      return AuthErrorCategory.other;
  }
}

/// Whether Firebase reports that the account can no longer sign in (disabled, deleted or credentials revoked).
/// Such an error during a session signs the user out (Requirement 1.11).
bool isAccountRevoked(String code) {
  final bare = code.toLowerCase().replaceFirst(RegExp(r'^(firebase_auth|auth)/'), '').replaceAll('_', '-');
  return const {'user-disabled', 'user-not-found', 'user-token-expired', 'invalid-user-token'}.contains(bare);
}
