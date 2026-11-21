import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _units = PriceUnit.values;
final _bigUnits = integer(min: 0, max: kMaxMicro);
final _bigRates = integer(min: 0, max: 1 << 45);

/// The exact value with unbounded integers.
int _reference(int units, int rate, PriceUnit unit) {
  final basis = BigInt.from(basisOf(unit));
  final v = (BigInt.from(units) * BigInt.from(rate) + basis - BigInt.one) ~/ basis;
  return v > BigInt.from(kMaxMicro) ? kMaxMicro : v.toInt();
}

ModelPrice _price(Map<RateKind, Rate> rates) =>
    ModelPrice(priceVersion: 'p', effectiveFrom: DateTime.utc(2026), rates: rates);

final _usage =
    combine4(
      integer(min: 0, max: 1 << 30),
      integer(min: 0, max: 1 << 30),
      integer(min: 0, max: 1 << 30),
      integer(min: 0, max: 1 << 30),
    ).map(
      (v) => <RateKind, int>{
        RateKind.textIn: v.$1,
        RateKind.audioIn: v.$2,
        RateKind.textOut: v.$3,
        RateKind.reasoningOut: v.$4,
      },
    );

final _rates =
    combine4(
      integer(min: 1, max: 1 << 24),
      integer(min: 1, max: 1 << 24),
      integer(min: 1, max: 1 << 24),
      integer(min: 1, max: 1 << 24),
    ).map(
      (v) => <RateKind, Rate>{
        RateKind.textIn: Rate(unit: PriceUnit.perMillionTokens, microCredits: v.$1),
        RateKind.audioIn: Rate(unit: PriceUnit.perSecondAudio, microCredits: v.$2),
        RateKind.textOut: Rate(unit: PriceUnit.perThousandCharacters, microCredits: v.$3),
        RateKind.reasoningOut: Rate(unit: PriceUnit.perMillionTokens, microCredits: v.$4),
      },
    );

void main() {
  // Feature: dwino-ai-platform, Property 50: Credit cost computation
  group('Feature: dwino-ai-platform, Property 50: Credit cost computation', () {
    property('a component is the exact ceiling, also when the product exceeds 2^53', () {
      forAll(combine3(_bigUnits, _bigRates, constantFrom(_units)), (v) {
        final (units, rate, unit) = v;
        expect(CreditMath.componentCost(units, Rate(unit: unit, microCredits: rate)), _reference(units, rate, unit));
      });
    });

    property('the cost is the sum of the per-component ceilings and never negative', () {
      forAll(combine2(_usage, _rates), (v) {
        final (usage, rates) = v;
        final price = _price(rates);
        var sum = 0;
        usage.forEach((k, u) => sum += CreditMath.componentCost(u, rates[k]!));
        final cost = CreditMath.cost(usage, price);
        expect(cost, sum);
        expect(cost >= 0, isTrue);
      });
    });

    property('the cost is zero only for zero usage', () {
      forAll(combine2(_usage, _rates), (v) {
        final (usage, rates) = v;
        final cost = CreditMath.cost(usage, _price(rates));
        expect(cost == 0, usage.values.every((u) => u == 0));
      });
    });

    property('the cost never decreases when a usage count or a price grows', () {
      forAll(
        combine4(
          _usage,
          _rates,
          constantFrom(RateKind.values.where((k) => k.index < 8).toList()),
          integer(min: 0, max: 1 << 20),
        ),
        (v) {
          final (usage, rates, kind, extra) = v;
          final base = CreditMath.cost(usage, _price(rates));
          final more = {...usage, kind: (usage[kind] ?? 0) + extra};
          expect(CreditMath.cost(more, _price(rates)) >= base, isTrue);
          final key = rates.keys.elementAt(kind.index % rates.length);
          final dearer = {...rates, key: Rate(unit: rates[key]!.unit, microCredits: rates[key]!.microCredits + extra)};
          expect(CreditMath.cost(usage, _price(dearer)) >= base, isTrue);
        },
      );
    });

    property('the maximum cost covers the cost, grows with the margin and respects the cap', () {
      forAll(combine4(_usage, _rates, integer(min: 0, max: 100000), integer(min: 0, max: 200)), (v) {
        final (usage, rates, maxOut, margin) = v;
        final price = _price(rates);
        const cap = kMaxMicro;
        final input = {RateKind.textIn: usage[RateKind.textIn]!, RateKind.audioIn: usage[RateKind.audioIn]!};
        final plain = CreditMath.maxCost(
          inputUsage: input,
          maxOutputTokens: maxOut,
          price: price,
          marginPct: 0,
          capMicro: cap,
        );
        final raised = CreditMath.maxCost(
          inputUsage: input,
          maxOutputTokens: maxOut,
          price: price,
          marginPct: margin,
          capMicro: cap,
        );
        expect(plain >= CreditMath.cost(input, price), isTrue);
        expect(raised >= plain, isTrue);
        expect(
          CreditMath.maxCost(
                inputUsage: input,
                maxOutputTokens: maxOut,
                price: price,
                marginPct: margin,
                capMicro: 5,
              ) <=
              5,
          isTrue,
        );
      });
    });
  });
}
