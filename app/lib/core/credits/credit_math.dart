import 'package:dwino_ai/core/remote_config/config_types.dart';

// Credit arithmetic (Requirements 10, 52, Property 50). Pure Dart.
//
// Amounts are integer micro-credits. Dart integers are 64-bit on the VM and doubles on the web, so a product above
// 2^53 would round there. Products that could exceed 2^53 are computed with BigInt on every platform, which makes
// the result identical everywhere and identical to the TypeScript port that runs the same vectors
// (`shared/credit-math/vectors.json`). Results above [kMaxMicro] saturate at it.

/// Largest amount the web can hold exactly (2^53 - 1).
const int kMaxMicro = 9007199254740991;

/// How many units one `microCredits` rate covers.
/// - `per_million_tokens`: units are tokens, basis 1 000 000.
/// - `per_thousand_characters`: units are characters, basis 1 000.
/// - `per_second_audio`: units are **milliseconds** of audio, basis 1 000, so the rounding is per millisecond.
int basisOf(PriceUnit unit) => switch (unit) {
  PriceUnit.perMillionTokens => 1000000,
  PriceUnit.perThousandCharacters => 1000,
  PriceUnit.perSecondAudio => 1000,
};

/// `ceil(a * b / basis)` for non-negative integers, saturating at [kMaxMicro].
int ceilMulDiv(int a, int b, int basis) {
  if (a < 0 || b < 0 || basis <= 0) throw ArgumentError('ceilMulDiv needs a, b >= 0 and basis > 0');
  if (a == 0 || b == 0) return 0;
  // The double product is only a guard. Any product that might reach 2^53 takes the exact path.
  if (a.toDouble() * b.toDouble() < 4.0e15) return (a * b + basis - 1) ~/ basis;
  final big = (BigInt.from(a) * BigInt.from(b) + BigInt.from(basis - 1)) ~/ BigInt.from(basis);
  return big > BigInt.from(kMaxMicro) ? kMaxMicro : big.toInt();
}

int _add(int a, int b) => a > kMaxMicro - b ? kMaxMicro : a + b;

/// Usage counts by price component. Units follow [basisOf] for the rate of the component.
typedef Usage = Map<RateKind, int>;

abstract final class CreditMath {
  /// The cost of [units] at [rate], rounded up to the next micro-credit.
  static int componentCost(int units, Rate rate) => ceilMulDiv(units, rate.microCredits, basisOf(rate.unit));

  /// The sum of the per-component ceilings. A component without a rate costs nothing.
  static int cost(Usage usage, ModelPrice price) {
    var total = 0;
    usage.forEach((kind, units) {
      final rate = price.rates[kind];
      if (rate != null && units > 0) total = _add(total, componentCost(units, rate));
    });
    return total;
  }

  /// The highest cost a request can reach: the estimated input [usage] plus [maxOutputTokens] priced at the more
  /// expensive of the text and reasoning output rates, raised by [marginPct] and limited to [capMicro].
  static int maxCost({
    required Usage inputUsage,
    required int maxOutputTokens,
    required ModelPrice price,
    required int marginPct,
    required int capMicro,
  }) {
    final base = cost(inputUsage, price);
    var output = 0;
    for (final kind in const [RateKind.textOut, RateKind.reasoningOut]) {
      final rate = price.rates[kind];
      if (rate != null) {
        final c = componentCost(maxOutputTokens, rate);
        if (c > output) output = c;
      }
    }
    final withOutput = _add(base, output);
    final raised = ceilMulDiv(withOutput, 100 + marginPct, 100);
    return raised > capMicro ? capMicro : raised;
  }

  /// The most a settlement may debit for a request whose maximum cost was [maxCostMicro] (Requirement 52.4).
  static int overrunLimit(int maxCostMicro, int overrunCapPct) => ceilMulDiv(maxCostMicro, 100 + overrunCapPct, 100);

  /// The amount a settlement debits: the computed [costMicro] limited to the balance and the overrun limit, and
  /// the part that could not be charged.
  static ({int charged, int shortfall}) clampDebit({
    required int costMicro,
    required int balanceMicro,
    required int maxCostMicro,
    required int overrunCapPct,
  }) {
    final limit = overrunLimit(maxCostMicro, overrunCapPct);
    var charged = costMicro;
    if (charged > limit) charged = limit;
    if (charged > balanceMicro) charged = balanceMicro;
    if (charged < 0) charged = 0;
    return (charged: charged, shortfall: costMicro - charged);
  }
}

/// Usage as it is stored on a Ledger_Entry and in a marker: component name to count.
Map<String, int> usageToJson(Usage usage) => {
  for (final e in usage.entries)
    if (e.value > 0) e.key.name: e.value,
};

/// The inverse of [usageToJson]. Unknown components are ignored.
Usage usageFromJson(Map<String, int> json) => {
  for (final kind in RateKind.values)
    if ((json[kind.name] ?? 0) > 0) kind: json[kind.name]!,
};
