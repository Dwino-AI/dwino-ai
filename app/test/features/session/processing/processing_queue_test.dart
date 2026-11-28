// Feature: dwino-ai-platform, Property 69: Session processing job lifecycle
import 'package:dwino_ai/features/session/processing/processing_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

ProcessingJob _job(String id) => ProcessingJob(sessionId: id, workspaceId: 'w', title: id);

void main() {
  group('processingStateOf', () {
    test('a job makes it processing, otherwise the stored flag decides', () {
      expect(processingStateOf(hasSummary: false, hasJob: false), ProcessingState.unprocessed);
      expect(processingStateOf(hasSummary: true, hasJob: false), ProcessingState.processed);
      expect(processingStateOf(hasSummary: false, hasJob: true), ProcessingState.processing);
      expect(processingStateOf(hasSummary: true, hasJob: true), ProcessingState.processing);
    });
  });

  group('shouldProcessOnClose', () {
    test('needs the switch on and something to process, and skips a processed session nobody changed', () {
      bool run({bool auto = true, bool processable = true, bool has = false, bool written = false}) =>
          shouldProcessOnClose(autoProcess: auto, processable: processable, hasSummary: has, eventsWritten: written);
      expect(run(), isTrue);
      expect(run(auto: false), isFalse);
      expect(run(processable: false), isFalse);
      expect(run(has: true), isFalse);
      expect(run(has: true, written: true), isTrue);
      expect(run(auto: false, has: true, written: true), isFalse);
    });
  });

  group('ProcessingQueue', () {
    test('runs one job at a time in the order of the requests', () {
      final q = ProcessingQueue();
      expect([q.enqueue(_job('a')), q.enqueue(_job('b')), q.enqueue(_job('c'))], [true, true, true]);
      expect(q.startNext()!.sessionId, 'a');
      expect(q.startNext(), isNull);
      expect(q.waiting.map((j) => j.sessionId), ['b', 'c']);
      expect(q.finish('a', const ProcessingProcessed()), isTrue);
      expect(q.startNext()!.sessionId, 'b');
    });

    test('a session has at most one job and a finished job can be enqueued again', () {
      final q = ProcessingQueue()..enqueue(_job('a'));
      expect(q.enqueue(_job('a')), isFalse);
      q.startNext();
      expect(q.enqueue(_job('a')), isFalse);
      q.finish('a', const ProcessingCancelled());
      expect(q.enqueue(_job('a')), isTrue);
    });

    test('a failure keeps a notice until retry, dismissal or forget', () {
      final q = ProcessingQueue()..enqueue(_job('a'));
      q.startNext();
      q.finish('a', const ProcessingFailed(ProcessingFailure.offline));
      expect(q.failure!.reason, ProcessingFailure.offline);
      expect(q.running, isNull);
      q.enqueue(_job('a'));
      expect(q.failure, isNull);
      q.startNext();
      q.finish('a', const ProcessingFailed(ProcessingFailure.timeout));
      q.dismissFailure();
      expect(q.failure, isNull);
      q.enqueue(_job('b'));
      q.startNext();
      q.finish('b', const ProcessingFailed(ProcessingFailure.modelFailed));
      q.forget('b');
      expect(q.failure, isNull);
    });

    test('advance only moves the running job, finish ignores a job that does not run', () {
      final q = ProcessingQueue()
        ..enqueue(_job('a'))
        ..enqueue(_job('b'));
      q.startNext();
      q.advance('b', ProcessingStage.indexing);
      expect(q.running!.stage, ProcessingStage.preparing);
      q.advance('a', ProcessingStage.summarizing);
      expect(q.running!.stage, ProcessingStage.summarizing);
      expect(q.finish('b', const ProcessingProcessed()), isFalse);
      expect(q.running!.sessionId, 'a');
    });

    test('forget removes a waiting job and clear empties everything', () {
      final q = ProcessingQueue()
        ..enqueue(_job('a'))
        ..enqueue(_job('b'));
      q.startNext();
      q.forget('b');
      expect(q.hasJob('b'), isFalse);
      expect(q.hasJob('a'), isTrue);
      q.clear();
      expect(q.jobs, isEmpty);
    });

    // A model of the queue: random operations never break the lifecycle rules.
    property('at most one job runs, a session has one job, and order follows the requests', () {
      forAll(list(combine2(integer(min: 0, max: 5), integer(min: 0, max: 5)), maxLength: 60), (ops) {
        final q = ProcessingQueue();
        final order = <String>[];
        for (final (op, n) in ops) {
          final id = 's$n';
          switch (op) {
            case 0:
              if (q.enqueue(_job(id))) order.add(id);
            case 1:
              final before = q.running;
              final started = q.startNext();
              expect(started == null || before == null, isTrue);
            case 2:
              q.finish(id, const ProcessingProcessed());
            case 3:
              q.finish(id, const ProcessingCancelled());
            case 4:
              q.finish(id, const ProcessingFailed(ProcessingFailure.modelFailed));
            case 5:
              q.forget(id);
          }
          final ids = q.jobs.map((j) => j.sessionId).toList();
          expect(ids.toSet().length, ids.length, reason: 'one job per session');
          expect(q.running == null ? 0 : 1, lessThanOrEqualTo(1));
          // The waiting jobs keep the order in which they were requested.
          final waitingIds = q.waiting.map((j) => j.sessionId).toList();
          final positions = [for (final w in waitingIds) order.lastIndexOf(w)];
          expect(positions, [...positions]..sort());
          if (q.failure != null) expect(q.hasJob(q.failure!.job.sessionId), isFalse);
        }
      });
    });
  });
}
