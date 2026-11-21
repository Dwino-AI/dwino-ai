import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  const ws = 'p-u1';
  final now = DateTime.utc(2026, 3, 10, 12);

  // Feature: dwino-ai-platform, Property 52: Marker recovery
  property('Feature: dwino-ai-platform, Property 52: Marker recovery', () {
    // Each marker is without usage (0) or with usage (cost in 1..400000); a start can repeat 1 to 3 times, and a
    // crash before the marker is removed (a leftover with usage) can repeat the same marker once more.
    final markers = list(integer(min: 0, max: 400000), minLength: 0, maxLength: 6);
    forAll(combine3(markers, integer(min: 1, max: 3), boolean()), (v) async {
      final (costs, starts, leftover) = v;
      final db = FakeFirebaseFirestore();
      await db.doc('workspaces/$ws/balance/current').set({
        'availableMicro': 10000000,
        'lastEntryId': '',
        'schemaVersion': 1,
      });
      await db.doc('config/credits').set({
        'maxEntryMicro': 2500000,
        'dailyRequests': 100,
        'dailySpendMicro': 100000000,
      });
      final store = MemoryPendingCallStore();
      PendingCall call(int i, int cost) {
        final c = PendingCall(
          requestId: 'r$i',
          workspaceId: ws,
          actorId: 'u1',
          reason: LedgerReason.tutorTurn,
          modelId: 'm',
          priceVersion: 'p',
          maxCostMicro: 500000,
          startedAt: now,
        );
        return cost == 0 ? c : c.withUsage(const {'textIn': 1}, cost);
      }

      for (var i = 0; i < costs.length; i++) {
        await store.put(call(i, costs[i]));
      }
      final service = ClientCreditService(
        refs: FirestoreRefs(db),
        clock: ServerClock(deviceNow: () => now),
        pending: store,
        confirmThresholdMicro: () => 1,
        deviceNow: () => now,
        sleep: (_) async {},
      );
      for (var s = 0; s < starts; s++) {
        await service.recover();
        // A crash right after a settlement, before the marker was removed, leaves the same marker behind.
        if (leftover && s == 0) {
          for (var i = 0; i < costs.length; i++) {
            if (costs[i] > 0) await store.put(call(i, costs[i]));
          }
        }
      }
      await service.recover();
      final expectedEntries = {
        for (var i = 0; i < costs.length; i++)
          if (costs[i] > 0) 'r$i:settle',
      };
      final entries = (await db.collection('workspaces/$ws/ledger').get()).docs.map((d) => d.id).toSet();
      expect(entries, expectedEntries, reason: 'one entry per marker with usage, none for the others');
      final charged = [
        for (final c in costs)
          if (c > 0) c,
      ].fold<int>(0, (a, b) => a + b);
      final balance = (await db.doc('workspaces/$ws/balance/current').get()).data()!['availableMicro'] as int;
      // Every cost is below the overrun limit (500 000 x 1.25 = 625 000), so the debit equals the cost.
      expect(balance, 10000000 - charged);
      expect(await store.all(), isEmpty);
    });
  });
}
