import 'package:dwino_ai/core/widgets/spider_host.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the spider shows on a workspace home page only', () {
    expect(spiderAllowedOn('/w/abc/home'), isTrue);
    for (final path in [
      '/',
      '/sign-in',
      '/settings',
      '/w/abc/search',
      '/w/abc/credits',
      '/w/abc/tools/quiz',
      '/w/abc/sessions/s1',
      '/w/abc/home/extra',
    ]) {
      expect(spiderAllowedOn(path), isFalse, reason: path);
    }
  });
}
