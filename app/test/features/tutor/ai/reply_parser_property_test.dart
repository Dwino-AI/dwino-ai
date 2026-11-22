import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

// Part kinds: 0 text, 1 blank text, 2 decodable call, 3 undecodable call.
PromptPart _part(int kind, int i) => switch (kind) {
  0 => TextPart('Say $i.'),
  1 => TextPart('  \n '),
  2 => FunctionCallPart('resume_explanation', const {}, id: 'ok$i'),
  _ => FunctionCallPart('write_text', {'broken': i}, id: 'bad$i'),
};

void main() {
  final kinds = list(integer(min: 0, max: 3), maxLength: 12);
  final padding = constantFrom(['', ' ', '\n', ' \t ']);

  // Feature: dwino-ai-platform, Property 16: Reply parsing and sentinel handling
  property('Feature: dwino-ai-platform, Property 16: without the sentinel the items keep their order and bad calls are dropped', () {
    forAll(kinds, (ks) {
      final parts = [for (var i = 0; i < ks.length; i++) _part(ks[i], i)];
      final parsed = ReplyParser.parse(parts);
      expect(parsed, isA<ItemsReply>());
      final reply = parsed as ItemsReply;
      final expected = [
        for (var i = 0; i < ks.length; i++)
          if (ks[i] == 0) 'text:Say $i.' else if (ks[i] == 2) 'call:ok$i',
      ];
      final actual = [
        for (final item in reply.items)
          switch (item) {
            ReplySpeech(:final text) => 'text:$text',
            ReplyAction(:final call) => 'call:${call.id}',
          },
      ];
      expect(actual, expected);
      expect(
        [for (final r in reply.rejected) r.call.id],
        [
          for (var i = 0; i < ks.length; i++)
            if (ks[i] == 3) 'bad$i',
        ],
      );
    });
  });

  property('Feature: dwino-ai-platform, Property 16: the sentinel alone, with any padding, is Ignore', () {
    forAll(combine3(padding, padding, integer(min: 0, max: 3)), (v) {
      final (before, after, blanks) = v;
      final parts = <PromptPart>[
        TextPart('$before$kIgnoreTurnSentinel$after'),
        for (var i = 0; i < blanks; i++) _part(1, i),
      ];
      expect(ReplyParser.parse(parts), isA<IgnoreReply>());
    });
  });

  property('Feature: dwino-ai-platform, Property 16: the sentinel with any other content is Invalid', () {
    forAll(combine2(kinds.filter((ks) => ks.any((k) => k == 0 || k == 2 || k == 3)), integer(min: 0, max: 3)), (v) {
      final (ks, mode) = v;
      final others = [for (var i = 0; i < ks.length; i++) _part(ks[i], i)];
      // The sentinel as its own part, as a prefix, or inside a longer text, next to real content.
      final sentinel = switch (mode) {
        0 => const TextPart(kIgnoreTurnSentinel),
        1 => const TextPart('$kIgnoreTurnSentinel and more'),
        2 => const TextPart('before $kIgnoreTurnSentinel'),
        _ => const TextPart('a $kIgnoreTurnSentinel b'),
      };
      final parts = [sentinel, ...others];
      // A reply whose only other content is blank text is still just the sentinel.
      final hasContent = ks.any((k) => k != 1);
      final parsed = ReplyParser.parse(parts);
      if (mode == 0 && !hasContent) {
        expect(parsed, isA<IgnoreReply>());
      } else {
        expect(parsed, isA<InvalidReply>());
      }
    });
  });
}
