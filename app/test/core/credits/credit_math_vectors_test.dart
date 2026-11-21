import 'dart:convert';
import 'dart:io';

import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';

Map<RateKind, Rate> _rates(Map<String, Object?> json) => {
  for (final e in json.entries)
    RateKind.values.byName(e.key): Rate(
      unit: PriceUnit.fromWire((e.value as Map)['unit'] as String)!,
      microCredits: (e.value as Map)['microCredits'] as int,
    ),
};

ModelPrice _price(Map<String, Object?> rates) =>
    ModelPrice(priceVersion: 'v', effectiveFrom: DateTime.utc(2026), rates: _rates(rates));

Usage _usage(Map<String, Object?> json) => {
  for (final e in json.entries) RateKind.values.byName(e.key): e.value as int,
};

void main() {
  final vectors = jsonDecode(File('../shared/credit-math/vectors.json').readAsStringSync()) as Map<String, Object?>;
  List<Map<String, Object?>> list(String key) => (vectors[key] as List).cast<Map<String, Object?>>();

  test('component cost vectors', () {
    for (final v in list('componentCost')) {
      final rate = Rate(unit: PriceUnit.fromWire(v['unit'] as String)!, microCredits: v['microCredits'] as int);
      expect(CreditMath.componentCost(v['units'] as int, rate), v['expected'], reason: '$v');
    }
  });
  test('cost vectors', () {
    for (final v in list('cost')) {
      expect(
        CreditMath.cost(_usage(v['usage'] as Map<String, Object?>), _price(v['rates'] as Map<String, Object?>)),
        v['expected'],
        reason: '$v',
      );
    }
  });
  test('maximum cost vectors', () {
    for (final v in list('maxCost')) {
      expect(
        CreditMath.maxCost(
          inputUsage: _usage(v['inputUsage'] as Map<String, Object?>),
          maxOutputTokens: v['maxOutputTokens'] as int,
          price: _price(v['rates'] as Map<String, Object?>),
          marginPct: v['marginPct'] as int,
          capMicro: v['capMicro'] as int,
        ),
        v['expected'],
        reason: '$v',
      );
    }
  });
  test('debit clamp vectors', () {
    for (final v in list('clampDebit')) {
      final r = CreditMath.clampDebit(
        costMicro: v['costMicro'] as int,
        balanceMicro: v['balanceMicro'] as int,
        maxCostMicro: v['maxCostMicro'] as int,
        overrunCapPct: v['overrunCapPct'] as int,
      );
      expect((r.charged, r.shortfall), (v['expectedCharged'], v['expectedShortfall']), reason: '$v');
    }
  });
  test('usage maps round trip through their stored form', () {
    final usage = {RateKind.textIn: 5, RateKind.audioOut: 7};
    expect(usageFromJson(usageToJson(usage)), usage);
    expect(usageFromJson({'textIn': 0, 'bogus': 3}), isEmpty);
  });
}
