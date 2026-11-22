import 'package:dwino_ai/features/tutor/speech/speech_chunker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

String _noSpace(String s) => s.replaceAll(RegExp(r'\s'), '');

void main() {
  final text = list(
    constantFrom(['a', 'b', 'x1', ' ', ' ', '\n', '\t', '.', '!', '?', '..', '3.5', ' ']),
    maxLength: 40,
  ).map((p) => p.join());

  // Feature: dwino-ai-platform, Property 19: Speech chunking preserves text
  property(
    'Feature: dwino-ai-platform, Property 19: chunks are non-empty, trimmed and in order, and keep every character',
    () {
      forAll(text, (t) {
        final chunks = SpeechChunker.split(t);
        for (final c in chunks) {
          expect(c.isNotEmpty, isTrue);
          expect(c, c.trim());
        }
        expect(_noSpace(chunks.join()), _noSpace(t.trim()));
      });
    },
  );

  property(
    'Feature: dwino-ai-platform, Property 19: every chunk but the last ends at a terminator followed by whitespace',
    () {
      forAll(text, (t) {
        final chunks = SpeechChunker.split(t);
        for (var i = 0; i < chunks.length - 1; i++) {
          expect(RegExp(r'[.!?]$').hasMatch(chunks[i]), isTrue, reason: '"${chunks[i]}" in "$t"');
        }
      });
    },
  );

  property(
    'Feature: dwino-ai-platform, Property 19: text with no terminator followed by whitespace or the end is one chunk',
    () {
      // Terminators only inside a word ("3.5") or absent: nothing to split on.
      final plain = list(
        constantFrom(['alpha', 'beta', '3.5', 'x', ' ', '\n']),
        minLength: 1,
        maxLength: 20,
      ).map((p) => p.join(' '));
      forAll(plain, (t) {
        final chunks = SpeechChunker.split(t);
        if (t.trim().isEmpty) {
          expect(chunks, isEmpty);
        } else {
          expect(chunks, hasLength(1));
          expect(chunks.single, t.trim());
        }
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 19: splitting is idempotent on each chunk', () {
    forAll(text, (t) {
      for (final c in SpeechChunker.split(t)) {
        expect(SpeechChunker.split(c), [c]);
      }
    });
  });
}
