import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/credits/settlement_plan.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // Feature: dwino-ai-platform, Property 53: Debits respect the bounds (the rules half is in tests/firestore-rules)
  property('Feature: dwino-ai-platform, Property 53: Debits respect the bounds', () {
    final usage = combine3(integer(min: 0, max: 1 << 34), integer(min: 0, max: 1 << 34), integer(min: 0, max: 1 << 30));
    final rates = combine2(integer(min: 0, max: 1 << 26), integer(min: 0, max: 1 << 26));
    final limits = combine3(integer(min: 1, max: 3000000), integer(min: 1, max: 300), integer(min: 1, max: 20000000));
    forAll(
      combine4(
        combine2(usage, rates),
        combine3(integer(min: 0, max: 20000000), integer(min: 0, max: 5000000), integer(min: 0, max: 200)),
        limits,
        combine2(integer(min: 0, max: 400), integer(min: 0, max: 20000000)),
      ),
      (v) {
        final (
          (u, r),
          (balance, maxCost, overrunPct),
          (maxEntry, dailyRequests, dailySpend),
          (requestsToday, spentToday),
        ) = v;
        final price = ModelPrice(
          priceVersion: 'p',
          effectiveFrom: DateTime.utc(2026),
          rates: {
            RateKind.textIn: Rate(unit: PriceUnit.perMillionTokens, microCredits: r.$1),
            RateKind.textOut: Rate(unit: PriceUnit.perMillionTokens, microCredits: r.$2),
            RateKind.audioOut: Rate(unit: PriceUnit.perSecondAudio, microCredits: r.$1),
          },
        );
        final cost = CreditMath.cost({RateKind.textIn: u.$1, RateKind.textOut: u.$2, RateKind.audioOut: u.$3}, price);
        final plan = planSettlement(
          costMicro: cost,
          maxCostMicro: maxCost,
          overrunCapPct: overrunPct,
          balanceMicro: balance,
          limits: SettlementLimits(maxEntryMicro: maxEntry, dailyRequests: dailyRequests, dailySpendMicro: dailySpend),
          requestsToday: requestsToday,
          spentToday: spentToday,
        );
        // The debit never exceeds the balance, so the balance never goes below zero.
        expect(plan.charged <= balance, isTrue);
        expect(plan.balanceAfter, balance - plan.charged);
        expect(plan.balanceAfter >= 0, isTrue);
        // It never exceeds the maximum cost raised by the overrun cap, nor the maximum entry of the rules.
        expect(plan.charged <= CreditMath.overrunLimit(maxCost, overrunPct), isTrue);
        expect(plan.charged <= maxEntry, isTrue);
        // The part that was not charged is recorded: nothing is lost or invented.
        expect(plan.charged >= 0 && plan.shortfall >= 0, isTrue);
        expect(plan.charged + plan.shortfall, cost);
        // It stays inside the daily spend; the counters written match the rules' bounds.
        expect(spentToday + plan.charged <= dailySpend || plan.charged == 0, isTrue);
        if (plan.usageRequests != null) {
          expect(plan.usageRequests, requestsToday + 1);
          expect(plan.usageRequests! <= dailyRequests, isTrue);
          expect(plan.usageSpent, spentToday + plan.charged);
        }
        // A free or unaffordable request writes nothing.
        expect(plan.writes, plan.charged > 0);
      },
    );
  });
}
