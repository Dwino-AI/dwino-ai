import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // An operation: 0 a turn is sent, 1 the session is resumed (backfill).
  final ops = list(integer(min: 0, max: 1), minLength: 1, maxLength: 25);
  final failing = list(integer(min: 1, max: 30), maxLength: 8);

  // Feature: dwino-ai-platform, Property 14: Each turn is transcribed at most once
  property('Feature: dwino-ai-platform, Property 14: a turn is requested once while pending or done, and again only after a failure and a later send', () {
    forAll(combine2(ops, failing), (v) async {
      final (sequence, failSeqs) = v;
      final fails = failSeqs.toSet();
      final status = <int, TranscriptStatus>{};
      final text = <int, String>{};
      final requests = <(int seq, int sends)>[];
      var sends = 0;
      var turns = 0;

      final scheduler = TranscriptionScheduler(
        transcribe: (seq) async {
          requests.add((seq, sends));
          await Future<void>.delayed(Duration.zero);
          return fails.contains(seq) ? null : 'text-$seq';
        },
        persist: (seq, s, {transcript}) async {
          status[seq] = s;
          if (transcript != null) text[seq] = transcript;
        },
      );

      List<TurnTranscriptState> states() => [
        for (var s = 1; s <= turns; s++) TurnTranscriptState(s, status[s] ?? TranscriptStatus.none, text[s]),
      ];

      for (final op in sequence) {
        if (op == 0) {
          turns++;
          sends++;
          scheduler.onSend(states());
        } else {
          scheduler.backfill(states());
        }
        for (var i = 0; i < 6; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      // Let the queue run out: requests go one at a time.
      for (var i = 0; i < 4 * (turns + 2); i++) {
        await Future<void>.delayed(Duration.zero);
      }
      // Every sent turn is asked for, the newest included.
      expect({for (final (seq, _) in requests) seq}, {for (var s = 1; s <= turns; s++) s});
      final bySeq = <int, List<int>>{};
      for (final (seq, at) in requests) {
        (bySeq[seq] ??= []).add(at);
      }
      for (final MapEntry(key: seq, value: at) in bySeq.entries) {
        expect(seq <= turns, isTrue);
        if (!fails.contains(seq)) {
          expect(at, hasLength(1), reason: 'turn $seq succeeded, so it is asked for once');
        } else {
          // A failed turn is retried only at a later send.
          for (var i = 1; i < at.length; i++) {
            expect(at[i] > at[i - 1], isTrue, reason: 'turn $seq retried without a new send');
          }
        }
      }
      scheduler.dispose();
    });
  });

  property(
    'Feature: dwino-ai-platform, Property 14: a transcript that is done is never requested again, even after a resume',
    () {
      forAll(integer(min: 3, max: 12), (count) async {
        final done = <int>{};
        final requested = <int>[];
        TranscriptionScheduler make() => TranscriptionScheduler(
          transcribe: (seq) async {
            requested.add(seq);
            return 't$seq';
          },
          persist: (seq, s, {transcript}) async {
            if (s == TranscriptStatus.done) done.add(seq);
          },
        );
        List<TurnTranscriptState> states() => [
          for (var s = 1; s <= count; s++)
            TurnTranscriptState(
              s,
              done.contains(s) ? TranscriptStatus.done : TranscriptStatus.none,
              done.contains(s) ? 't$s' : null,
            ),
        ];
        final first = make()..onSend(states());
        for (var i = 0; i < count + 4; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        requested.clear();
        // A restart: a new scheduler learns from the stored metadata and asks for nothing again.
        final second = make()..backfill(states());
        for (var i = 0; i < count + 4; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        expect(requested, isEmpty);
        first.dispose();
        second.dispose();
      });
    },
  );
}
