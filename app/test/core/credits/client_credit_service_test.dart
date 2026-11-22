import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/credits/settlement_plan.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import '../../helpers/pending_fixtures.dart';

import 'package:flutter_test/flutter_test.dart';

/// Fails the first [failures] settlements with a network error, to test the ordered replay.
class FlakyCreditService extends ClientCreditService {
  int failures;
  final order = <String>[];
  FlakyCreditService({
    required super.refs,
    required super.clock,
    required super.pending,
    required super.confirmThresholdMicro,
    required this.failures,
    super.sleep,
  }) : super(
         backoff: const Backoff(base: Duration(milliseconds: 1), cap: Duration(milliseconds: 4), maxAttempts: 1 << 30),
       );
  @override
  Future<SettlementResult> settle(SettlementRequest request) {
    if (failures > 0) {
      failures--;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    order.add(request.requestId);
    return super.settle(request);
  }
}

void main() {
  allocationTests();
  const ws = 'p-u1';
  final now = DateTime.utc(2026, 3, 10, 12);
  late FakeFirebaseFirestore db;
  late FirestoreRefs refs;
  late MemoryPendingCallStore pending;

  Future<void> seed({int balance = 10000000, int maxEntry = 2500000, int daily = 5, int spend = 8000000}) async {
    await db.doc('workspaces/$ws/balance/current').set({
      'availableMicro': balance,
      'lastEntryId': '',
      'schemaVersion': 1,
    });
    await db.doc('config/credits').set({'maxEntryMicro': maxEntry, 'dailyRequests': daily, 'dailySpendMicro': spend});
  }

  ClientCreditService service({int threshold = 1000000}) => ClientCreditService(
    refs: refs,
    clock: ServerClock(deviceNow: () => now),
    pending: pending,
    confirmThresholdMicro: () => threshold,
    deviceNow: () => now,
    sleep: (_) async {},
  );

  SettlementRequest request(String id, {int cost = 1000000, int max = 2000000, String actor = 'u1'}) =>
      SettlementRequest.single(
        requestId: id,
        workspaceId: ws,
        actorId: actor,
        reason: LedgerReason.tutorTurn,
        modelId: 'm',
        priceVersion: 'p1',
        usage: const {'textIn': 10},
        costMicro: cost,
        maxCostMicro: max,
      );

  PendingCall call(String id, {bool reported = true, DateTime? at}) {
    final c = singlePending(id: id, workspaceId: ws, startedAt: at ?? now);
    return reported ? c.withUsage(const {'textIn': 10}, 1000000) : c;
  }

  Future<int> balance() async =>
      (await db.doc('workspaces/$ws/balance/current').get()).data()!['availableMicro'] as int;

  setUp(() async {
    db = FakeFirebaseFirestore();
    refs = FirestoreRefs(db);
    pending = MemoryPendingCallStore();
    await seed();
  });

  group('settle', () {
    test('writes the ledger entry, the balance and the usage counters together', () async {
      final result = await service().settle(request('r1'));
      expect(result.chargedMicro, 1000000);
      expect(await balance(), 9000000);
      final entry = (await db.doc('workspaces/$ws/ledger/r1:settle').get()).data()!;
      expect(entry['amountMicro'], -1000000);
      expect(entry['balanceAfterMicro'], 9000000);
      expect(entry['actorId'], 'u1');
      expect((await db.doc('workspaces/$ws/balance/current').get()).data()!['lastEntryId'], 'r1:settle');
      final usage = (await db.doc('workspaces/$ws/usage/${now.millisecondsSinceEpoch ~/ 86400000}~u1').get()).data()!;
      expect((usage['requests'], usage['spentMicro']), (1, 1000000));
    });
    test('a repeated request id changes nothing and returns the first result', () async {
      final s = service();
      final first = await s.settle(request('r1'));
      final again = await s.settle(request('r1', cost: 2000000));
      expect(again.alreadySettled, isTrue);
      expect((again.chargedMicro, again.balanceAfterMicro), (first.chargedMicro, first.balanceAfterMicro));
      expect(await balance(), 9000000);
    });
    test('the debit never exceeds the balance, the overrun cap or the maximum entry', () async {
      await seed(balance: 600000);
      final s = service();
      final poor = await s.settle(request('a', cost: 1000000, max: 1000000));
      expect((poor.chargedMicro, poor.shortfallMicro, await balance()), (600000, 400000, 0));
      await seed(balance: 10000000);
      final over = await s.settle(request('b', cost: 5000000, max: 1000000)); // limit 1.25 x 1 000 000
      expect((over.chargedMicro, over.shortfallMicro), (1250000, 3750000));
      await seed(balance: 10000000, maxEntry: 900000);
      final entry = await s.settle(request('c', cost: 1000000, max: 1000000));
      expect(entry.chargedMicro, 900000);
    });
    test('a bundle writes one entry whose parts add up to the debit, and counts one request', () async {
      final s = service();
      final result = await s.settle(
        SettlementRequest(
          requestId: 'turn',
          workspaceId: ws,
          actorId: 'u1',
          parts: const [
            SettlementPart(
              reason: LedgerReason.tutorTurn,
              modelId: 'm',
              priceVersion: 'p',
              usage: {'textIn': 5},
              costMicro: 600000,
              maxCostMicro: 800000,
            ),
            SettlementPart(
              reason: LedgerReason.tts,
              modelId: 't',
              priceVersion: 'p',
              usage: {'audioOut': 2},
              costMicro: 200000,
              maxCostMicro: 300000,
            ),
          ],
        ),
      );
      expect(result.chargedMicro, 800000);
      final entry = (await db.doc('workspaces/$ws/ledger/turn:settle').get()).data()!;
      expect(entry['amountMicro'], -800000);
      expect((entry['parts'] as List).map((p) => ((p as Map)['reason'], p['amountMicro'])), [
        ('tutor_turn', 600000),
        ('tts', 200000),
      ]);
      expect((entry['usage'] as Map), {'textIn': 5, 'audioOut': 2});
      expect((await db.collection('workspaces/$ws/usage').get()).docs.single.data()['requests'], 1);
    });
    test('a request of zero cost writes nothing', () async {
      final result = await service().settle(request('free', cost: 0));
      expect(result.chargedMicro, 0);
      expect((await db.collection('workspaces/$ws/ledger').get()).docs, isEmpty);
    });
  });

  group('preflight', () {
    Future<PreflightResult> run(ClientCreditService s, int max) =>
        s.preflight(workspaceId: ws, actorId: 'u1', maxCostMicro: max);
    test('accepts, and asks for confirmation above the threshold', () async {
      final s = service();
      expect(await run(s, 500000), isA<PreflightOk>().having((r) => r.needsConfirmation, 'confirm', false));
      expect(await run(s, 2000000), isA<PreflightOk>().having((r) => r.needsConfirmation, 'confirm', true));
    });
    test('the cost of calls not settled yet is held back from the balance', () async {
      final s = service();
      // 10 credits in the balance; a bundle holds 9 credits for a call that may still cost that much.
      await pending.put(singlePending(id: 'open', workspaceId: ws, maxCostMicro: 9000000, startedAt: now));
      expect(await run(s, 1000000), isA<PreflightOk>());
      final refused = await run(s, 2000000);
      expect(refused, isA<PreflightInsufficientCredits>().having((r) => r.availableMicro, 'available', 1000000));
      // Once the call finished, only its cost is held.
      await pending.put(
        singlePending(id: 'open', workspaceId: ws, maxCostMicro: 9000000, startedAt: now).withUsage(const {}, 500000),
      );
      expect(await run(s, 2000000), isA<PreflightOk>());
    });
    test('reports insufficient credits with the required and available amounts', () async {
      await seed(balance: 100);
      expect(
        await run(service(), 500000),
        isA<PreflightInsufficientCredits>().having((r) => (r.requiredMicro, r.availableMicro), 'amounts', (
          500000,
          100,
        )),
      );
    });
    test('reports the daily cap with the next UTC midnight', () async {
      final s = service();
      for (var i = 0; i < 5; i++) {
        await s.settle(request('r$i', cost: 1000));
      }
      expect(
        await run(s, 1000),
        isA<PreflightDailyCap>().having((r) => r.resetAt, 'resetAt', DateTime.utc(2026, 3, 11)),
      );
    });
    test('reports a missing Limits_Document', () async {
      await db.doc('config/credits').delete();
      expect(await run(service(), 1000), isA<PreflightNotConfigured>());
    });
    test('blocks while a report older than 5 minutes is unsettled', () async {
      final s = service();
      await pending.put(call('old', at: now.subtract(const Duration(minutes: 6))));
      expect(await run(s, 1000), isA<PreflightUnsettled>());
      await pending.remove('old');
      await pending.put(call('recent', at: now.subtract(const Duration(minutes: 4))));
      expect(await run(s, 1000), isA<PreflightOk>());
    });
  });

  group('markers and replay', () {
    test('recovery discards a marker without usage and settles one with usage exactly once', () async {
      await pending.put(call('nousage', reported: false));
      await pending.put(call('usage'));
      final s = service();
      await s.recover();
      await s.recover(); // a repeated start never settles twice
      expect(await pending.all(), isEmpty);
      expect(await balance(), 9000000);
      expect((await db.collection('workspaces/$ws/ledger').get()).docs.map((d) => d.id), ['usage:settle']);
    });
    test('unsent settlements are replayed in order after network failures', () async {
      final s = FlakyCreditService(
        refs: refs,
        clock: ServerClock(deviceNow: () => now),
        pending: pending,
        confirmThresholdMicro: () => 1000000,
        failures: 3,
        sleep: (_) async {},
      );
      for (final id in ['a', 'b', 'c']) {
        await pending.put(call(id));
      }
      await s.drain(random: Random(1));
      expect(s.order, ['a', 'b', 'c']);
      expect(await pending.all(), isEmpty);
      expect(await balance(), 7000000);
    });
    test('settlePending keeps the report queued when offline', () async {
      final s = FlakyCreditService(
        refs: refs,
        clock: ServerClock(deviceNow: () => now),
        pending: pending,
        confirmThresholdMicro: () => 1000000,
        failures: 1,
        sleep: (_) async {},
      );
      await s.begin(call('x', reported: false));
      await s.reportUsage('x', '0', usage: const {'textIn': 3}, costMicro: 500000);
      expect(await s.settlePending('x'), isNull);
      await s.drain();
      expect(await balance(), 9500000);
    });
    test('a request that failed before any response charges nothing', () async {
      final s = service();
      await s.begin(call('f', reported: false));
      await s.discard('f');
      expect(await pending.all(), isEmpty);
      expect(await balance(), 10000000);
    });
  });

  test('at most 2 cloud requests are in flight', () {
    final limiter = InFlightLimiter();
    expect([limiter.tryAcquire(), limiter.tryAcquire(), limiter.tryAcquire()], [true, true, false]);
    limiter.release();
    expect(limiter.tryAcquire(), isTrue);
  });
}

void allocationTests() {
  test('allocateCharge splits a partial debit in proportion and keeps the sum', () {
    expect(allocateCharge(800, [600, 200]), [600, 200]);
    expect(allocateCharge(1000, [600, 200]), [600, 200]);
    final split = allocateCharge(400, [600, 200]);
    expect(split.fold<int>(0, (a, b) => a + b), 400);
    expect(split, [300, 100]);
    expect(allocateCharge(2, [1, 1, 1]).fold<int>(0, (a, b) => a + b), 2);
    expect(allocateCharge(0, [5, 5]), [0, 0]);
  });
}
