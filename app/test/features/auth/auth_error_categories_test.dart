import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/auth/auth_error_categories.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _known = <String, AuthErrorCategory>{
  'invalid-credential': AuthErrorCategory.invalidCredentials,
  'wrong-password': AuthErrorCategory.invalidCredentials,
  'user-not-found': AuthErrorCategory.invalidCredentials,
  'invalid-email': AuthErrorCategory.invalidCredentials,
  'network-request-failed': AuthErrorCategory.networkUnavailable,
  'account-exists-with-different-credential': AuthErrorCategory.accountExistsWithOtherProvider,
  'email-already-in-use': AuthErrorCategory.accountExistsWithOtherProvider,
  'credential-already-in-use': AuthErrorCategory.accountExistsWithOtherProvider,
  'popup-closed-by-user': AuthErrorCategory.cancelled,
  'web-context-cancelled': AuthErrorCategory.cancelled,
  'too-many-requests': AuthErrorCategory.tooManyAttempts,
  'user-disabled': AuthErrorCategory.accountDisabled,
};

void main() {
  final t = AppLocale.en.buildSync();

  // Feature: dwino-ai-platform, Property 46: Auth error categories
  property('Feature: dwino-ai-platform, Property 46: Auth error categories (every code maps to one category)', () {
    final codes = oneOf([
      constantFrom(_known.keys.toList()),
      string(minLength: 0, maxLength: 40),
    ]);
    final prefixes = constantFrom(['', 'auth/', 'firebase_auth/']);
    forAll(combine3(codes, prefixes, boolean()), (v) {
      final (code, prefix, upper) = v;
      final raw = '$prefix${upper ? code.toUpperCase() : code}';
      final category = categorizeAuthCode(raw);
      // Total and deterministic, with a known category for listed codes regardless of prefix or case.
      expect(AuthErrorCategory.values, contains(category));
      expect(categorizeAuthCode(raw), category);
      final expected = _known[code];
      if (expected != null) expect(category, expected);
      // The message is localized and never repeats the raw code.
      final message = AuthError(category).message(t);
      expect(message, isNotEmpty);
      if (expected != null) expect(message.contains(code), isFalse);
    });
  });

  test('every category has a distinct analytics code', () {
    final codes = {for (final c in AuthErrorCategory.values) AuthError(c).code};
    expect(codes.length, AuthErrorCategory.values.length);
  });

  test('unknown codes fall into other', () {
    expect(categorizeAuthCode('something-new'), AuthErrorCategory.other);
    expect(categorizeAuthCode(''), AuthErrorCategory.other);
  });

  test('revoked accounts are recognised, transient errors are not', () {
    expect(isAccountRevoked('user-disabled'), isTrue);
    expect(isAccountRevoked('auth/user-token-expired'), isTrue);
    expect(isAccountRevoked('network-request-failed'), isFalse);
    expect(isAccountRevoked('too-many-requests'), isFalse);
  });
}
