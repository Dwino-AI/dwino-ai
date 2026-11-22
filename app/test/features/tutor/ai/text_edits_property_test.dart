import 'package:dwino_ai/core/ai/text_edit.dart';
import 'package:dwino_ai/features/tutor/ai/text_edits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  final word = constantFrom(['alpha', 'beta', 'gamma', 'delta', 'sine', 'cosine', 'slope', 'graph']);
  final words = list(word, minLength: 1, maxLength: 25).map((w) => w.join(' '));

  // Feature: dwino-ai-platform, Property 21: Observation and memory edits
  property('Feature: dwino-ai-platform, Property 21: an edit applies when old_text matches exactly once', () {
    forAll(combine3(words, words, words), (v) {
      final (left, right, replacement) = v;
      final text = '$left UNIQUE-TOKEN $right';
      final r = TutorTextEdits.memory(text, [Edit(oldText: 'UNIQUE-TOKEN', newText: replacement)]);
      if ('$left $replacement $right'.length > kMaxMemoryChars) return;
      expect(r.ok, isTrue, reason: r.error);
      expect(r.text, '$left $replacement $right');
    });
  });

  property('Feature: dwino-ai-platform, Property 21: a repeated or missing old_text changes nothing', () {
    forAll(combine2(words, words), (v) {
      final (a, b) = v;
      final twice = '$a MARK $b MARK';
      final repeated = TutorTextEdits.memory(twice, [Edit(oldText: 'MARK', newText: 'x')]);
      expect(repeated.ok, isFalse);
      expect(repeated.text, isNull);
      final missing = TutorTextEdits.memory('$a $b', [Edit(oldText: 'NOT-THERE', newText: 'x')]);
      expect(missing.ok, isFalse);
    });
  });

  property('Feature: dwino-ai-platform, Property 21: edits apply all or none', () {
    forAll(words, (a) {
      final text = '$a ONE TWO';
      final good = Edit(oldText: 'ONE', newText: 'uno');
      final bad = Edit(oldText: 'THREE', newText: 'tres');
      expect(TutorTextEdits.memory(text, [good, bad]).ok, isFalse);
      final both = TutorTextEdits.memory(text, [good, Edit(oldText: 'TWO', newText: 'dos')]);
      expect(both.text, '$a uno dos');
    });
  });

  property('Feature: dwino-ai-platform, Property 21: overlapping edits are rejected', () {
    forAll(words, (a) {
      final r = TutorTextEdits.memory('$a ABCDEF', [
        Edit(oldText: 'ABCD', newText: '1'),
        Edit(oldText: 'CDEF', newText: '2'),
      ]);
      expect(r.ok, isFalse);
    });
  });

  property(
    'Feature: dwino-ai-platform, Property 21: the clamped observation has at most two paragraphs and 1200 characters',
    () {
      final paragraph = list(word, minLength: 1, maxLength: 80).map((w) => w.join(' '));
      forAll(list(paragraph, minLength: 1, maxLength: 6), (paragraphs) {
        final clamped = TutorTextEdits.clampObservation(paragraphs.join('\n\n'));
        expect(clamped.length <= kMaxObservationChars, isTrue);
        final count = clamped.trim().isEmpty ? 0 : clamped.trim().split(RegExp(r'\n\s*\n')).length;
        expect(count <= 2, isTrue, reason: clamped);
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 21: a memory above its bound is rejected, one within it is kept', () {
    forAll(integer(min: 1500, max: 2600), (length) {
      final text = 'a' * length;
      final r = TutorTextEdits.memory('', [Edit(oldText: '', newText: text)]);
      if (length > kMaxMemoryChars) {
        expect(r.ok, isFalse);
        expect(r.error, contains('shorter'));
      } else {
        expect(r.ok, isTrue);
        expect(r.text!.length, length);
      }
    });
  });

  property('Feature: dwino-ai-platform, Property 21: a blank text accepts one edit with an empty old_text, a text with content does not', () {
    forAll(combine2(constantFrom(['', ' ', '\n', '  \n ']), words), (v) {
      final (blank, content) = v;
      expect(TutorTextEdits.memory(blank, [Edit(oldText: '', newText: content)]).ok, isTrue);
      expect(TutorTextEdits.memory('keep', [Edit(oldText: '', newText: content)]).ok, isFalse);
    });
  });
}
