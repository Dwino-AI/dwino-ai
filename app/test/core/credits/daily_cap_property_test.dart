import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/credits/settlement_plan.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  const ws = 'p-u1';

  // Feature: dwino-ai-platform, Property 44: Daily cap enforcement
  property('Feature: dwino-ai-platform, Property 44: Daily cap enforcement', () {
    // A start time in server time, a request cap, a spend cap, and a sequence of request costs over up to two days.
    final costs = list(integer(min: 1, max: 900000), minLength: 1, maxLength: 14);
    forAll(
      combine4(integer(min: 0, max: 86399999), integer(min: 1, max: 6), integer(min: 1000000, max: 6000000), costs),
      (v) async {
        final (offsetMs, capRequests, capSpend, list) = v;
        final day0 = DateTime.utc(2026, 3, 10).add(Duration(milliseconds: offsetMs));
        var serverNow = day0;
        final db = FakeFirebaseFirestore();
        await db.doc('workspaces/$ws/balance/current').set({
          'availableMicro': 1000000000,
          'lastEntryId': '',
          'schemaVersion': 1,
        });
        await db.doc('config/credits').set({
          'maxEntryMicro': 2500000,
          'dailyRequests': capRequests,
          'dailySpendMicro': capSpend,
        });
        final service = ClientCreditService(
          refs: FirestoreRefs(db),
          clock: ServerClock(deviceNow: () => serverNow),
          pending: MemoryPendingCallStore(),
          confirmThresholdMicro: () => 1 << 40,
          deviceNow: () => serverNow,
          sleep: (_) async {},
        );
        final acceptedPerDay = <int, int>{};
        final spentPerDay = <int, int>{};
        for (var i = 0; i < list.length; i++) {
          // Half way through the sequence the server clock crosses into the next UTC day.
          if (i == list.length ~/ 2 && i > 0) serverNow = DateTime.utc(day0.year, day0.month, day0.day + 1, 0, 0, 1);
          final day = utcDay(serverNow);
          final check = await service.preflight(workspaceId: ws, actorId: 'u1', maxCostMicro: list[i]);
          if (check is PreflightDailyCap) {
            // The reset time is the next UTC midnight after the server time.
            expect(check.resetAt, nextUtcMidnight(serverNow));
            expect(check.resetAt.isAfter(serverNow), isTrue);
            expect(check.resetAt.difference(serverNow) <= const Duration(days: 1), isTrue);
            continue;
          }
          expect(check, isA<PreflightOk>());
          await service.settle(
            SettlementRequest.single(
              requestId: 'r$i',
              workspaceId: ws,
              actorId: 'u1',
              reason: LedgerReason.tutorTurn,
              modelId: 'm',
              priceVersion: 'p',
              usage: const {},
              costMicro: list[i],
              maxCostMicro: list[i],
            ),
          );
          acceptedPerDay[day] = (acceptedPerDay[day] ?? 0) + 1;
          final usage = (await db.doc('workspaces/$ws/usage/$day~u1').get()).data()!;
          spentPerDay[day] = usage['spentMicro'] as int;
        }
        acceptedPerDay.forEach(
          (day, n) => expect(n <= capRequests, isTrue, reason: 'day $day accepted $n of $capRequests'),
        );
        spentPerDay.forEach(
          (day, spent) => expect(spent <= capSpend + 0, isTrue, reason: 'day $day spent $spent of $capSpend'),
        );
      },
    );
  });
}
