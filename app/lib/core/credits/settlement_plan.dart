import 'package:dwino_ai/core/credits/credit_math.dart';

/// The Limits_Document values a settlement must stay within.
class SettlementLimits {
  final int maxEntryMicro;
  final int dailyRequests;
  final int dailySpendMicro;
  const SettlementLimits({required this.maxEntryMicro, required this.dailyRequests, required this.dailySpendMicro});
}

/// What one Client_Settlement writes. Pure, so the bounds (Properties 44, 53) are tested without Firestore.
class SettlementPlan {
  /// The amount debited. Zero means nothing is written: a ledger entry must have a negative amount.
  final int charged;

  /// The part of the cost that could not be charged (balance, overrun cap, entry maximum or daily spend).
  final int shortfall;
  final int balanceAfter;

  /// New values of today's usage counters, or null when they are not written (nothing charged, or the daily request
  /// cap is already used up, which only two requests in flight can cause).
  final int? usageRequests;
  final int? usageSpent;
  const SettlementPlan({
    required this.charged,
    required this.shortfall,
    required this.balanceAfter,
    this.usageRequests,
    this.usageSpent,
  });
  bool get writes => charged > 0;
}

/// Computes the debit of a settlement: the cost limited to the balance, the overrun cap, the maximum entry of the
/// Limits_Document and what remains of the daily spend (Requirements 52.4, 52.9, 52.10).
SettlementPlan planSettlement({
  required int costMicro,
  required int maxCostMicro,
  required int overrunCapPct,
  required int balanceMicro,
  required SettlementLimits limits,
  required int requestsToday,
  required int spentToday,
}) {
  final clamped = CreditMath.clampDebit(
    costMicro: costMicro,
    balanceMicro: balanceMicro,
    maxCostMicro: maxCostMicro,
    overrunCapPct: overrunCapPct,
  );
  var charged = clamped.charged;
  if (charged > limits.maxEntryMicro) charged = limits.maxEntryMicro;
  final dailyRoom = limits.dailySpendMicro - spentToday;
  if (charged > dailyRoom) charged = dailyRoom < 0 ? 0 : dailyRoom;
  final shortfall = costMicro - charged;
  final countUsage = charged > 0 && requestsToday + 1 <= limits.dailyRequests;
  return SettlementPlan(
    charged: charged,
    shortfall: shortfall < 0 ? 0 : shortfall,
    balanceAfter: balanceMicro - charged,
    usageRequests: countUsage ? requestsToday + 1 : null,
    usageSpent: countUsage ? spentToday + charged : null,
  );
}

/// Days since the Unix epoch (UTC) of [serverNow], the key of the usage document.
int utcDay(DateTime serverNow) => serverNow.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

/// The next UTC midnight after [serverNow], when the daily caps reset.
DateTime nextUtcMidnight(DateTime serverNow) =>
    DateTime.fromMillisecondsSinceEpoch((utcDay(serverNow) + 1) * Duration.millisecondsPerDay, isUtc: true);

/// Splits the debit [charged] of a bundle among its parts in proportion to their costs, so the parts add up to
/// exactly [charged]. When the whole cost was charged, each part gets its own cost. Rounding left over goes to the
/// most expensive part.
List<int> allocateCharge(int charged, List<int> costs) {
  final total = costs.fold<int>(0, (a, b) => a + b);
  if (total <= 0 || charged <= 0) return List.filled(costs.length, 0);
  if (charged >= total) return List.of(costs);
  final shares = [for (final c in costs) c * charged ~/ total];
  var left = charged - shares.fold<int>(0, (a, b) => a + b);
  if (left > 0) {
    var top = 0;
    for (var i = 1; i < costs.length; i++) {
      if (costs[i] > costs[top]) top = i;
    }
    shares[top] += left;
    left = 0;
  }
  return shares;
}
