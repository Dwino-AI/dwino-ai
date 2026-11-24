import 'package:dwino_ai/features/tutor/speech/local_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clear runs once, and again only after a throw', () async {
    var cleared = false;
    var calls = 0;
    var fail = true;
    Future<void> run() => clearLegacyPackageCache(
      alreadyCleared: cleared,
      markCleared: () async => cleared = true,
      clear: () async {
        calls++;
        if (fail) throw StateError('x');
      },
    );
    await run();
    expect(cleared, isFalse);
    fail = false;
    await run();
    expect(cleared, isTrue);
    await run();
    expect(calls, 2);
  });
}
