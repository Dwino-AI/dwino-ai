import 'package:dwino_ai/core/ai/text_edit.dart';
import 'package:dwino_ai/features/tutor/ai/text_edits.dart';
import 'package:flutter_test/flutter_test.dart';

Edit e(String o, String n) => Edit(oldText: o, newText: n);

void main() {
  test('a blank observation is set by one edit with an empty old_text', () {
    final r = TutorTextEdits.observation('', [e('', ' Struggles with fractions. ')]);
    expect(r.text, 'Struggles with fractions.');
  });

  test('edits apply only when each old_text matches once; a failure applies nothing', () {
    const text = 'Likes graphs. Likes graphs.\n\nNeeds practice.';
    expect(TutorTextEdits.observation(text, [e('Likes graphs.', 'x')]).ok, isFalse); // twice
    expect(TutorTextEdits.observation(text, [e('missing', 'x')]).ok, isFalse);
    final r = TutorTextEdits.observation(text, [e('Needs practice.', 'Practises daily.')]);
    expect(r.text, 'Likes graphs. Likes graphs.\n\nPractises daily.');
    final partial = TutorTextEdits.observation(text, [e('Needs practice.', 'y'), e('missing', 'z')]);
    expect(partial.ok, isFalse);
    expect(partial.error, isNotEmpty);
  });

  test('smart quotes and dashes in old_text still match (fuzzy fallback)', () {
    final r = TutorTextEdits.observation("It's 3 - 4 now.", [e('It\u2019s 3 \u2013 4', 'It is 7')]);
    expect(r.text, 'It is 7 now.');
  });

  test('the observation keeps two paragraphs and 1200 characters', () {
    final r = TutorTextEdits.observation('', [e('', 'One.\n\nTwo.\n\nThree.')]);
    expect(r.text, 'One.\n\nTwo.');
    final long = TutorTextEdits.clampObservation(List.filled(400, 'word').join(' '));
    expect(long.length, lessThanOrEqualTo(kMaxObservationChars));
    expect(long.endsWith('word'), isTrue);
  });

  test('a memory above 2000 characters is rejected with a request to shorten', () {
    final r = TutorTextEdits.memory('Level: A.', [e('Level: A.', 'x' * 2001)]);
    expect(r.ok, isFalse);
    expect(r.error, contains('shorter'));
    expect(TutorTextEdits.memory('Level: A.', [e('A', 'B')]).text, 'Level: B.');
    expect(TutorTextEdits.memory('x', const []).ok, isFalse);
  });
}
