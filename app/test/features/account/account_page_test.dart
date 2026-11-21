import 'dart:async';

import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/features/account/account_page.dart';
import 'package:dwino_ai/features/account/account_providers.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:dwino_ai/features/account/account_service.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';
import 'fake_account_auth.dart';

class _FakeDeletion implements AccountDeletionService {
  final started = <String>[];
  @override
  Stream<DeletionProgress> run({required String uid}) {
    started.add(uid);
    return Stream.fromIterable(const [
      DeletionProgress(DeletionPhase.sessions, 3),
      DeletionProgress(DeletionPhase.done, 9),
    ]);
  }

  @override
  Future<bool> isPending(String uid) async => false;
}

void main() {
  final now = DateTime.now();
  Future<(FakeAccountAuth, _FakeDeletion)> pump(WidgetTester tester, List<String> providers) async {
    setWindow(tester, const Size(800, 1600));
    final auth = FakeAccountAuth(providerIds: providers, signedInAt: now, clock: () => now);
    final deletion = _FakeDeletion();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSnapshotProvider.overrideWith(
            (ref) => Stream.value(
              AuthSnapshot(state: AuthState.signedIn, uid: 'u1', email: 'a@b.co', providerIds: providers),
            ),
          ),
          currentProfileProvider.overrideWith((ref) => Stream.value(null)),
          availableSignInMethodsProvider.overrideWithValue({SignInMethod.password, SignInMethod.google}),
          accountServiceProvider.overrideWithValue(AccountService(auth, now: () => now)),
          accountDeletionServiceProvider.overrideWithValue(deletion),
        ],
        child: testApp(const AccountPage()),
      ),
    );
    await tester.pumpAndSettle();
    return (auth, deletion);
  }

  testWidgets('unlinking the only method explains why and changes nothing', (tester) async {
    final (auth, _) = await pump(tester, ['google.com']);
    await tester.tap(find.text('Unlink'));
    await tester.pumpAndSettle();
    expect(find.textContaining('only sign-in method'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('unlinks one of two methods after confirmation', (tester) async {
    final (auth, _) = await pump(tester, ['password', 'google.com']);
    await tester.tap(find.text('Unlink').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unlink'));
    await tester.pumpAndSettle();
    expect(auth.providerIds, ['password']);
  });

  testWidgets('deleting the account confirms, then drives the deletion service', (tester) async {
    final (_, deletion) = await pump(tester, ['password']);
    await tester.ensureVisible(find.text('Delete my account'));
    await tester.tap(find.text('Delete my account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete everything'));
    await tester.pumpAndSettle();
    expect(deletion.started, ['u1']);
  });
}
