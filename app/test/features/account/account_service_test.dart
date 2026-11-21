import 'package:dwino_ai/features/account/account_auth.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:dwino_ai/features/account/account_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_account_auth.dart';

void main() {
  final now = DateTime.utc(2025, 1, 1, 12);
  group('rules', () {
    test('a sign-in is recent for 5 minutes', () {
      expect(isRecentSignIn(now.subtract(const Duration(minutes: 5)), now), isTrue);
      expect(isRecentSignIn(now.subtract(const Duration(minutes: 5, seconds: 1)), now), isFalse);
      expect(isRecentSignIn(null, now), isFalse);
      expect(isRecentSignIn(now.add(const Duration(seconds: 30)), now), isTrue);
    });
    test('the last sign-in method cannot be removed', () {
      expect(canUnlink(['password'], 'password'), isFalse);
      expect(canUnlink(['password', 'google.com'], 'google.com'), isTrue);
      expect(canUnlink(['password', 'password'], 'password'), isFalse);
      expect(canUnlink(['google.com'], 'apple.com'), isFalse);
    });
    test('linked methods keep display order', () {
      expect(linkedMethods(['apple.com', 'unknown', 'password']), [SignInMethod.password, SignInMethod.apple]);
    });
  });
  group('AccountService', () {
    FakeAccountAuth auth({Duration age = Duration.zero, List<String> ids = const ['password', 'google.com']}) =>
        FakeAccountAuth(providerIds: ids, signedInAt: now.subtract(age), clock: () => now);
    test('runs a sensitive operation without a prompt after a recent sign-in', () async {
      final a = auth(age: const Duration(minutes: 1));
      var prompts = 0;
      await AccountService(a, now: () => now).changeEmail(' n@b.co ', prompt: () async => ++prompts > 0);
      expect(prompts, 0);
      expect(a.calls, ['change-email:n@b.co']);
    });
    test('prompts for an old session, then runs the operation once with the same data', () async {
      final a = auth(age: const Duration(minutes: 9));
      var prompts = 0;
      await AccountService(a, now: () => now).changeEmail(
        'n@b.co',
        prompt: () async {
          prompts++;
          await a.reauthenticateWithPassword('x'); // what the prompt sheet does
          return true;
        },
      );
      expect(prompts, 1);
      expect(a.calls, ['reauth-password', 'change-email:n@b.co']);
    });
    test('a refused prompt cancels the operation', () async {
      final a = auth(age: const Duration(hours: 1));
      await expectLater(
        AccountService(a, now: () => now).changeEmail('n@b.co', prompt: () async => false),
        throwsA(isA<AccountCancelledException>()),
      );
      expect(a.calls, isEmpty);
    });
    test('a server demand for a recent login prompts once and retries', () async {
      final a = auth(age: const Duration(minutes: 1))..demandRecentLoginOnce = true;
      var prompts = 0;
      await AccountService(a, now: () => now).linkProvider(SignInMethod.apple, prompt: () async => ++prompts > 0);
      expect(prompts, 1);
      expect(a.calls, ['link-apple', 'link-apple', 'reload']);
    });
    test('unlink refuses the last method without prompting or calling Firebase', () async {
      final a = auth(ids: ['google.com'], age: const Duration(hours: 1));
      var prompts = 0;
      await expectLater(
        AccountService(a, now: () => now).unlink(SignInMethod.google, prompt: () async => ++prompts > 0),
        throwsA(isA<LastSignInMethodException>()),
      );
      expect(prompts, 0);
      expect(a.calls, isEmpty);
    });
    test('unlink removes a method when another remains', () async {
      final a = auth();
      await AccountService(a, now: () => now).unlink(SignInMethod.google, prompt: () async => true);
      expect(a.providerIds, ['password']);
    });
  });
}
