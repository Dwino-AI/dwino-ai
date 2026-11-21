import 'package:dwino_ai/core/routing/target_path_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a stored target expires after 24 hours and must stay valid', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var now = DateTime(2026, 3, 1, 12);
    final store = TargetPathStore(prefs, now: () => now);
    await store.write('/w/p-u1/sessions/s1');
    now = now.add(const Duration(hours: 23));
    expect(store.read(), '/w/p-u1/sessions/s1');
    now = now.add(const Duration(hours: 2));
    expect(store.read(), isNull);
    await store.write('https://evil.example');
    expect(store.read(), isNull);
  });
}
