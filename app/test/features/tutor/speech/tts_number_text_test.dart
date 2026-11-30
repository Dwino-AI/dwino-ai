import 'package:dwino_ai/features/tutor/speech/tts_number_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('spellEndingNumber', () {
    test('writes out a number that ends the sentence', () {
      expect(spellEndingNumber('This is 1.'), 'This is one.');
      expect(spellEndingNumber('The answer is 42!'), 'The answer is forty-two!');
      expect(spellEndingNumber('Is it 1,250?'), contains('one thousand two hundred'));
      expect(spellEndingNumber('Pick (7).'), 'Pick (seven).');
    });

    test('leaves other text alone', () {
      expect(spellEndingNumber('There are 3 apples.'), 'There are 3 apples.');
      expect(spellEndingNumber('Pi is 3.14.'), 'Pi is 3.14.');
      expect(spellEndingNumber('Call 12'), 'Call 12');
      expect(spellEndingNumber('Version 1.2.3.'), 'Version 1.2.3.');
    });
  });
}
