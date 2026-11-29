
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart' hide Timeout;
import 'package:dwino_ai/core/utils/app_error.dart' as err show Timeout;
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/summary_prompt.dart';
import 'package:flutter_test/flutter_test.dart';

import 'processing_harness.dart';

void main() {
  late ProcessingHarness h;
  setUp(() => h = ProcessingHarness());

  group('a first run', () {
    test('summarizes, stores the summary with its sourceSeq, indexes both documents and ends processed', () async {
      h.addSession('a', observation: 'Likes pies');
      h.autoAnswer = kAnswer;
      expect(h.request('a'), isTrue);
      await h.settle();
      expect(h.now.jobs, isEmpty);
      expect(h.now.failure, isNull);
      final (summary, replace) = h.stored.single;
      expect(replace, isFalse);
      expect((summary.id, summary.ownerId, summary.workspaceId), ('a', 'u1', 'w1'));
      expect(summary.text, 'We practised fractions.');
      expect(summary.highlights, ['halves']);
      expect(summary.sourceSeq, 2);
      expect(h.indexed.map((d) => d.docId), ['sessions/a', 'sessionSummaries/a']);
      expect(h.indexed.map((d) => d.kind), [IndexKind.observation, IndexKind.summary]);
      expect(h.indexed.last.text, 'We practised fractions.\nhalves');
    });

    test('goes through the stages in order and sends the session as quoted data to the summary role', () async {
      h.addSession('a');
      final stages = <ProcessingStage>[];
      h.autoResult = (job) {
        expect(job.task, InferenceTask.summary);
        expect(job.systemInstruction, kProcessingSystemInstruction);
        expect(job.prompt, contains('Student: What is a fraction?'));
        expect(job.prompt, contains('Tutor: A part of a whole.'));
        return const InferenceDone(text: kAnswer, producedBy: ProducedBy.cloud, modelId: 'm');
      };
      request() => h.request('a');
      request();
      await h.settle();
      for (final s in h.snapshots) {
        final c = s.current;
        if (c != null && (stages.isEmpty || stages.last != c.stage)) stages.add(c.stage);
      }
      expect(stages, [ProcessingStage.preparing, ProcessingStage.summarizing, ProcessingStage.indexing]);
    });

    test('a session without an observation indexes only the summary', () async {
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.indexed.map((d) => d.docId), ['sessionSummaries/a']);
    });

    test('a failing index leaves the session processed and logs it', () async {
      h.addSession('a', observation: 'n');
      h.autoAnswer = kAnswer;
      h.indexError = StateError('disk');
      h.request('a');
      await h.settle();
      expect(h.stored, hasLength(1));
      expect(h.now.failure, isNull);
      expect(h.logs, contains('indexFailed'));
    });
  });

  group('processing a changed session again', () {
    SessionSummary previous({int? sourceSeq = 2}) => SessionSummary(
      id: 'a',
      ownerId: 'u1',
      workspaceId: 'w1',
      text: 'Old summary.',
      highlights: const ['old'],
      sourceSeq: sourceSeq,
      createdBy: 'u1',
      createdAt: DateTime.utc(2025, 1, 1),
    );

    test('sends the stored summary and only the events after sourceSeq, then replaces the summary', () async {
      h.addSession(
        'a',
        hasSummary: true,
        withEvents: [
          studentEvent(1, transcript: 'old question'),
          tutorEvent(2, 'old answer'),
          studentEvent(3, transcript: 'What about decimals?'),
          tutorEvent(4, 'Decimals are fractions of ten.'),
        ],
      );
      h.summaries['a'] = previous();
      late String prompt;
      h.autoResult = (job) {
        prompt = job.prompt;
        return const InferenceDone(text: '{"summary":"Updated."}', producedBy: ProducedBy.onDevice);
      };
      h.request('a');
      await h.settle();
      expect(prompt, contains('PREVIOUS SUMMARY'));
      expect(prompt, contains('Old summary.'));
      expect(prompt, contains('Student: What about decimals?'));
      expect(prompt, isNot(contains('old question')));
      final (summary, replace) = h.stored.single;
      expect(replace, isTrue);
      expect(summary.text, 'Updated.');
      expect(summary.sourceSeq, 4);
      expect(summary.createdAt, DateTime.utc(2025, 1, 1));
    });

    test('a stored summary without sourceSeq is processed as a whole session and replaced', () async {
      h.addSession('a', hasSummary: true);
      h.summaries['a'] = previous(sourceSeq: null);
      late String prompt;
      h.autoResult = (job) {
        prompt = job.prompt;
        return const InferenceDone(text: kAnswer, producedBy: ProducedBy.onDevice);
      };
      h.request('a');
      await h.settle();
      expect(prompt, isNot(contains('PREVIOUS SUMMARY')));
      expect(prompt, contains('Student: What is a fraction?'));
      expect(h.stored.single.$2, isTrue);
    });

    test('with no new events the model is not called and the summary stays', () async {
      h.addSession('a', hasSummary: true);
      h.summaries['a'] = previous(sourceSeq: 2);
      h.autoResult = (_) => fail('no call expected');
      h.request('a');
      await h.settle();
      expect(h.stored, isEmpty);
      expect(h.indexed.map((d) => d.docId), ['sessionSummaries/a']);
      expect(h.now.failure, isNull);
    });
  });

  group('preparing', () {
    test('transcribes the turns that have no transcript first, in the optimizing stage, and uses the result', () async {
      h.addSession(
        'a',
        withEvents: [
          studentEvent(1, status: TranscriptStatus.none),
          studentEvent(2, transcript: 'Already there'),
          tutorEvent(3, 'Hi'),
        ],
      );
      late String prompt;
      h.autoResult = (job) {
        prompt = job.prompt;
        return const InferenceDone(text: kAnswer, producedBy: ProducedBy.onDevice);
      };
      h.request('a');
      await h.settle();
      expect(h.transcribeRequests, [
        [1],
      ]);
      expect(h.snapshots.any((s) => s.current?.stage == ProcessingStage.optimizing), isTrue);
      expect(prompt, contains('Student: said 1'));
      expect(prompt, contains('Student: Already there'));
    });
    test('does not transcribe when every turn has a transcript', () async {
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.transcribeRequests, isEmpty);
      expect(h.snapshots.any((s) => s.current?.stage == ProcessingStage.optimizing), isFalse);
    });
    test('goes on with the transcripts that exist when the transcription fails', () async {
      h.addSession('a', withEvents: [studentEvent(1, status: TranscriptStatus.none), tutorEvent(2, 'Hi')]);
      h.transcribeError = StateError('offline');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.stored, hasLength(1));
      expect(h.logs, contains('transcribeFailed'));
    });
    test('a session without a Student_Turn or Tutor reply is nothing to process', () async {
      h.addSession('a', withEvents: []);
      h.autoResult = (_) => fail('no call expected');
      h.request('a', manual: true);
      await h.settle();
      expect(h.now.failure!.reason, ProcessingFailure.nothingToProcess);
    });

    test('an automatic job with nothing to process ends without a notice', () async {
      h.addSession('a', withEvents: []);
      h.request('a');
      await h.settle();
      expect(h.now.failure, isNull);
      expect(h.now.jobs, isEmpty);
    });

    test('a long session is reduced in two passes: part summaries first, then one summary', () async {
      final many = [for (var i = 1; i <= 60; i++) studentEvent(i, transcript: 'q$i ${'x' * 400}')];
      h.addSession('a', withEvents: many);
      final prompts = <String>[];
      h.autoResult = (job) {
        prompts.add(job.prompt);
        return const InferenceDone(text: kAnswer, producedBy: ProducedBy.onDevice);
      };
      h.request('a');
      await h.settle();
      expect(prompts.length, greaterThanOrEqualTo(3));
      expect(prompts.first, contains('Part 1 of'));
      expect(prompts.last, contains('Summary of an earlier part: We practised fractions.'));
      expect(h.stored.single.$1.sourceSeq, 60);
    });
  });

  group('failures', () {
    Future<ProcessingFailure?> run(InferenceResult result) async {
      final x = ProcessingHarness()..addSession('a');
      x.autoResult = (_) => result;
      x.request('a');
      await x.settle();
      expect(x.stored, isEmpty);
      return x.now.failure?.reason;
    }

    test('each model error maps to its reason and leaves the session unprocessed with no retry', () async {
      expect(await run(const InferenceFailed(NetworkUnavailable())), ProcessingFailure.offline);
      expect(
        await run(const InferenceFailed(InsufficientCredits(requiredMicro: 2, availableMicro: 1))),
        ProcessingFailure.insufficientCredits,
      );
      expect(
        await run(InferenceFailed(DailyCapReached(resetAt: DateTime.utc(2026)))),
        ProcessingFailure.insufficientCredits,
      );
      expect(await run(const InferenceFailed(err.Timeout())), ProcessingFailure.timeout);
      expect(await run(const InferenceFailed(ServerError())), ProcessingFailure.modelFailed);
      expect(
        await run(const InferenceDone(text: 'not json', producedBy: ProducedBy.cloud)),
        ProcessingFailure.modelFailed,
      );
      expect(await run(const InferenceDeclined()), ProcessingFailure.insufficientCredits);
    });

    test('a failure is not retried by itself, and Retry runs it again as a manual job', () async {
      h.addSession('a');
      var calls = 0;
      h.autoResult = (_) {
        calls++;
        return calls == 1
            ? const InferenceFailed(NetworkUnavailable())
            : const InferenceDone(text: kAnswer, producedBy: ProducedBy.onDevice);
      };
      h.request('a');
      await h.settle();
      expect(calls, 1);
      expect(h.now.failure!.reason, ProcessingFailure.offline);
      h.service.retry();
      await h.settle();
      expect(calls, 2);
      expect(h.now.failure, isNull);
      expect(h.stored, hasLength(1));
    });

    test('dismissing clears the notice', () async {
      h.addSession('a');
      h.autoResult = (_) => const InferenceFailed(err.Timeout());
      h.request('a');
      await h.settle();
      h.service.dismissFailure();
      expect(h.now.failure, isNull);
    });

    test('a missing session is a storage failure', () async {
      h.autoResult = (_) => fail('no call expected');
      h.request('ghost', manual: true);
      await h.settle();
      expect(h.now.failure!.reason, ProcessingFailure.storageFailed);
    });
  });

  group('cancel', () {
    test('cancelling while the model runs stores and indexes nothing and removes the job at once', () async {
      h.addSession('a');
      h.request('a');
      await h.settle();
      expect(h.now.current!.stage, ProcessingStage.summarizing);
      h.service.cancel('a');
      expect(h.now.jobs, isEmpty);
      expect(h.calls.single.token.isCancelled, isTrue);
      h.calls.single.answer();
      await h.settle();
      expect(h.stored, isEmpty);
      expect(h.indexed, isEmpty);
      expect(h.now.failure, isNull);
    });

    test('the next job starts after a cancelled one has ended, and never runs beside it', () async {
      h.addSession('a');
      h.addSession('b');
      h.request('a');
      h.request('b');
      await h.settle();
      expect(h.now.waitingCount, 1);
      h.service.cancel('a');
      h.calls[0].answer();
      await h.settle();
      expect(h.calls, hasLength(2));
      expect(h.calls[1].job.sessionId, 'b');
      h.calls[1].answer();
      await h.settle();
      expect(h.stored.map((s) => s.$1.id), ['b']);
      expect(h.maxInFlight, 1);
    });

    test('cancelling a waiting job removes it without touching the running one', () async {
      h.addSession('a');
      h.addSession('b');
      h.request('a');
      h.request('b');
      await h.settle();
      h.service.cancel('b');
      expect(h.now.jobs.map((j) => j.sessionId), ['a']);
      h.calls.single.answer();
      await h.settle();
      expect(h.stored.map((s) => s.$1.id), ['a']);
    });

    test('cancelAll (sign-out) stops the running job and drops the queue and the notice', () async {
      h.addSession('a');
      h.addSession('b');
      h.request('a');
      h.request('b');
      await h.settle();
      h.service.cancelAll();
      h.calls.single.answer();
      await h.settle();
      expect(h.stored, isEmpty);
      expect(h.now.isIdle, isTrue);
      expect(h.calls, hasLength(1));
    });

    test('cancel after the summary was stored leaves it stored (indexing is left to the sync)', () async {
      h.addSession('a', observation: 'n');
      h.request('a');
      await h.settle();
      h.calls.single.answer();
      // The call returned and the batch was issued; a cancel now changes nothing that is stored.
      await h.settle();
      expect(h.stored, hasLength(1));
      h.service.cancel('a');
      expect(h.stored, hasLength(1));
    });
  });

  group('the first-time dialog', () {
    test('holds the job until it is acknowledged, remembers it, and then runs', () async {
      h.introSeen = false;
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.now.awaitingIntro, isTrue);
      expect(h.stored, isEmpty);
      await h.service.acknowledgeIntro();
      await h.settle();
      expect(h.introMarked, isTrue);
      expect(h.now.awaitingIntro, isFalse);
      expect(h.stored, hasLength(1));
    });

    test('is not asked again once seen', () async {
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.snapshots.any((s) => s.awaitingIntro), isFalse);
    });
  });

  test('a request needs a signed-in user and one job per session', () async {
    h.addSession('a');
    h.uid = null;
    expect(h.request('a'), isFalse);
    h.uid = 'u1';
    expect(h.request('a'), isTrue);
    expect(h.request('a'), isFalse);
    h.service.cancelAll();
  });
}
