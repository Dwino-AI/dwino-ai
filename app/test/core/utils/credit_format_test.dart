import 'package:dwino_ai/core/utils/credit_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  property('balances round down and costs round up to hundredths of a credit', () {
    forAll(integer(min: 0, max: 1 << 40), (micro) {
      final down = creditHundredths(micro, roundUp: false);
      final up = creditHundredths(micro, roundUp: true);
      expect(down * 10000 <= micro, isTrue);
      expect(up * 10000 >= micro, isTrue);
      expect(up - down <= 1, isTrue);
    });
  });

  test('formats with up to two decimals', () {
    expect(formatCredits(1999999, locale: 'en'), '1.99');
    expect(formatCredits(1990001, roundUp: true, locale: 'en'), '2');
    expect(formatCredits(1500000, locale: 'en'), '1.5');
    expect(formatCredits(0, locale: 'en'), '0');
  });
}
