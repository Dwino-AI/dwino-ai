import 'dart:async';

import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/credits/credit_view_logic.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/core/widgets/confirm_cost.dart';
import 'package:dwino_ai/features/home/home_page.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';
import '../../helpers/fake_session_repository.dart';
import '../../helpers/pump_app.dart';

LedgerEntry _e(int amount, DateTime at, {LedgerReason reason = LedgerReason.tutorTurn, String? session}) => LedgerEntry(
  id: 'x',
  type: amount < 0 ? LedgerEntryType.settle : LedgerEntryType.grant,
  amountMicro: amount,
  balanceAfterMicro: 0,
  reason: reason,
  requestId: 'r',
  actorId: 'u1',
  sessionId: session,
  createdAt: at,
);

class _FakeRequests implements CreditRequestRepository {
  final submitted = <String>[];
  CreditRequest? current;
  final _controller = StreamController<CreditRequest?>.broadcast();
  @override
  Stream<CreditRequest?> watch(String workspaceId) async* {
    yield current;
    yield* _controller.stream;
  }

  @override
  Future<CreditRequest?> get(String workspaceId, {bool fromServer = false}) async => current;
  @override
  Future<CreditRequest> submit({
    required String workspaceId,
    required String requesterId,
    required String purpose,
    String? organization,
  }) async {
    submitted.add(purpose);
    current = CreditRequest(id: workspaceId, workspaceId: workspaceId, requesterId: requesterId, purpose: purpose);
    _controller.add(current);
    return current!;
  }
}

void main() {
  group('view logic', () {
    test('balance states', () {
      expect(balanceState(0, 500), BalanceState.exhausted);
      expect(balanceState(500, 500), BalanceState.low);
      expect(balanceState(501, 500), BalanceState.ok);
    });
    test('a kept turn can be sent once the balance covers it', () {
      expect(canSendPending(availableMicro: 99, requiredMicro: 100), isFalse);
      expect(canSendPending(availableMicro: 100, requiredMicro: 100), isTrue);
    });
    test('spending by day, week and month counts debits only, by reason and session', () {
      final now = DateTime(2026, 3, 11, 15); // a Wednesday
      final entries = [
        _e(-100, DateTime(2026, 3, 11, 9), session: 's1'),
        _e(-50, DateTime(2026, 3, 11, 10), reason: LedgerReason.companionQuiz),
        _e(5000, DateTime(2026, 3, 11, 11), reason: LedgerReason.grantRequest),
        _e(-30, DateTime(2026, 3, 9, 8), session: 's1'), // Monday, same week
        _e(-7, DateTime(2026, 3, 2), session: 's2'), // earlier week, same month
        _e(-1000, DateTime(2026, 2, 28)), // last month
      ];
      final s = spendingSummary(entries, now);
      expect((s.today.totalMicro, s.week.totalMicro, s.month.totalMicro), (150, 180, 187));
      expect(s.today.byReason, {LedgerReason.tutorTurn: 100, LedgerReason.companionQuiz: 50});
      expect(s.month.bySession, {'s1': 130, '': 50, 's2': 7});
    });
    test('the ledger groups by local day in order', () {
      final now = DateTime(2026, 3, 11);
      final days = groupByDay([
        _e(-1, DateTime(2026, 3, 11, 9)),
        _e(-2, DateTime(2026, 3, 11, 8)),
        _e(10, DateTime(2026, 3, 10, 8)),
      ], now);
      expect(days.map((d) => (d.day.day, d.entries.length, d.netMicro)), [(11, 2, -3), (10, 1, 10)]);
    });
    test('daily cap reset time is shown in local time', () async {
      await initializeDateFormatting('en');
      final reset = DateTime.utc(2030, 1, 2);
      expect(DailyCapMessage.resetTime(reset, 'en'), isNotEmpty);
    });
  });

  group('home and the credit request', () {
    late _FakeRequests requests;
    Future<void> pump(WidgetTester tester, {int balance = 0, bool shown = false}) async {
      setWindow(tester, const Size(800, 1200));
      SharedPreferences.setMockInitialValues({if (shown) CreditRequestDialogShown.key: true});
      final prefs = await SharedPreferences.getInstance();
      requests = _FakeRequests();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            remoteSettingsServiceProvider.overrideWithValue(
              RemoteSettingsService(
                repository: FakeConfigRepository(),
                store: MemoryLastValidStore(),
                defaults: defaultSettings,
                minFetchInterval: Duration.zero,
              ),
            ),
            currentUidProvider.overrideWithValue('u1'),
            currentProfileProvider.overrideWith((ref) => Stream.value(null)),
            currentConsentsProvider.overrideWith((ref) async => const []),
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            creditBalanceProvider(
              'p-u1',
            ).overrideWith((ref) => Stream.value(CreditBalanceView(availableMicro: balance, low: balance <= 500000))),
            creditRequestRepositoryProvider.overrideWithValue(requests),
            sessionRepositoryProvider.overrideWithValue(FakeSessionRepository()),
          ],
          child: testApp(const HomePage(workspaceId: 'p-u1')),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('after onboarding with no credits the form opens once and can be dismissed', (tester) async {
      await pump(tester);
      expect(find.text('Ask for credits'), findsWidgets);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(CreditRequestDialogShown.key), isTrue);
      // The empty state still offers the form.
      expect(find.text('You have no credits yet. Ask for credits to start learning with the tutor.'), findsOneWidget);
    });

    testWidgets('the form sends a request and the status replaces the offer', (tester) async {
      await pump(tester, shown: true);
      await tester.tap(find.widgetWithText(FilledButton, 'Ask for credits'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Homework help');
      await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
      await tester.pumpAndSettle();
      expect(requests.submitted, ['Homework help']);
      expect(find.text('Your credit request is being reviewed.'), findsOneWidget);
    });

    testWidgets('an empty purpose is refused before sending', (tester) async {
      await pump(tester, shown: true);
      await tester.tap(find.widgetWithText(FilledButton, 'Ask for credits'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
      await tester.pumpAndSettle();
      expect(find.text('Write 1 to 500 characters.'), findsOneWidget);
      expect(requests.submitted, isEmpty);
    });

    testWidgets('a low balance shows a non-blocking banner and no offer', (tester) async {
      await pump(tester, balance: 200000, shown: true);
      expect(find.textContaining('Your balance is low'), findsOneWidget);
      expect(find.text('Ask for credits'), findsNothing);
    });
  });

  testWidgets('cost confirmation shows the cost rounded up and returns the choice', (tester) async {
    setWindow(tester, const Size(800, 1200));
    bool? result;
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) =>
              TextButton(onPressed: () async => result = await confirmCost(context, 1234567), child: const Text('go')),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1.24'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
  test('fixtures load', () => expect(defaultSettings.credits.lowBalanceMicro, 500000));
}
