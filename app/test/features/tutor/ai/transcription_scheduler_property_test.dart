import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  List<TurnTranscriptState> turns(int count, {Set<int> done = const {}, Set<int> failed = const {}}) => [
    for (var s = 1; s <= count; s++)
      TurnTranscriptState(
        s,
        done.contains(s)
            ? TranscriptStatus.done
            : failed.contains(s)
            ? TranscriptStatus.failed
            : TranscriptStatus.none,
        done.contains(s) ? 't$s' : null,
      ),
  ];

  // Feature: dwino-ai-platform, Property 14: Turns are transcribed in batches
  property('Feature: dwino-ai-platform, Property 14: a batch is due once as many turns as the window have no transcript', () {
    forAll(combine2(integer(min: 1, max: 10), integer(min: 0, max: 30)), (v) {
      final (window, count) = v;
      expect(TranscriptionBatcher.due(turns(count), window), count >= window);
    });
  });

  test('a turn that failed or is done does not count towards a batch, a failed one is still asked for', () {
    final states = turns(8, done: {1, 2}, failed: {3});
    expect(TranscriptionBatcher.due(states, 5), isTrue); // 4, 5, 6, 7, 8 are untried
    expect(TranscriptionBatcher.due(states, 6), isFalse);
    expect(TranscriptionBatcher.missing(states), [3, 4, 5, 6, 7, 8]);
  });

  property('Feature: dwino-ai-platform, Property 14: every missing turn is requested once, ten to a request, in order', () {
    forAll(combine2(integer(min: 1, max: 35), list(integer(min: 1, max: 35), maxLength: 10)), (v) async {
      final (count, failList) = v;
      final fails = failList.toSet();
      final requests = <List<int>>[];
      final status = <int, TranscriptStatus>{};
      final batcher = TranscriptionBatcher(
        transcribe: (seqs) async {
          requests.add(seqs);
          await Future<void>.delayed(Duration.zero);
          return {
            for (final s in seqs)
              if (!fails.contains(s)) s: 'text-$s',
          };
        },
        persist: (seq, s, {transcript}) async => status[seq] = s,
      );
      final all = [for (var s = 1; s <= count; s++) s];
      await batcher.run(all);
      expect([for (final r in requests) ...r], all);
      expect(requests.every((r) => r.length <= kMaxTranscriptionBatch), isTrue);
      for (final s in all) {
        expect(status[s], fails.contains(s) ? TranscriptStatus.failed : TranscriptStatus.done);
      }
      batcher.dispose();
    });
  });

  test('a run while another is going does not start a second request', () async {
    var requests = 0;
    final batcher = TranscriptionBatcher(
      transcribe: (seqs) async {
        requests++;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return {for (final s in seqs) s: 't'};
      },
      persist: (seq, s, {transcript}) async {},
    );
    await Future.wait([batcher.run([1, 2, 3]), batcher.run([1, 2, 3])]);
    expect(requests, 1);
  });

  test('a request that throws marks the turns failed', () async {
    final status = <int, TranscriptStatus>{};
    final batcher = TranscriptionBatcher(
      transcribe: (_) async => throw StateError('offline'),
      persist: (seq, s, {transcript}) async => status[seq] = s,
    );
    await batcher.run([1, 2]);
    expect(status, {1: TranscriptStatus.failed, 2: TranscriptStatus.failed});
  });
}
