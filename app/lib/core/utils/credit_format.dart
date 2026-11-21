import 'package:dwino_ai/core/constants.dart';
import 'package:intl/intl.dart';

/// Hundredths of a credit for display: balances round down, costs round up (Requirement 10.12).
int creditHundredths(int micro, {required bool roundUp}) {
  const unit = kMicroCreditsPerCredit ~/ 100;
  if (roundUp) return micro <= 0 ? -((-micro) ~/ unit) : (micro + unit - 1) ~/ unit;
  return micro >= 0 ? micro ~/ unit : -(((-micro) + unit - 1) ~/ unit);
}

/// Formats micro-credits as credits with up to 2 decimals in [locale].
String formatCredits(int micro, {bool roundUp = false, String? locale}) {
  final hundredths = creditHundredths(micro, roundUp: roundUp);
  final format = NumberFormat.decimalPattern(locale)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = 2;
  return format.format(hundredths / 100);
}
