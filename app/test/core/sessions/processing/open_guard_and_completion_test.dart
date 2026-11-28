// Task 46.4: the open guard (Requirement 55.16) and the completion notice (Requirement 55.17). Pure logic and services.
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_service.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_open_guard.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'processing_harness.dart';

ProcessingJob _job(String id) =>
    ProcessingJob(sessionId: id, workspaceId: 'w', title: id);

/// The processing state of the guard test: a fixed snapshot, and a record of the `cancel` calls it receives.
class _RecordingProcessing extends SessionProcessing {
  final ProcessingSnapshot initial;
  final List<String> cancelled = [];
  _RecordingProcessing(this.initial);

  @override
  ProcessingSnapshot build() => initial;

  @override
  void cancel(String sessionId) => cancelled.add(sessionId);
}

InferenceResult _cloud([String? modelId = 'gemini-test']) => InferenceDone(
  text: kAnswer,
  producedBy: ProducedBy.cloud,
  modelId: modelId,
);

void main() {
  group('canOpenSession', () {
    test('is true without a job', () {
      expect(canOpenSession('a', const []), isTrue);
    });

    test('is false for a running job and for a waiting job of the session', () {
      final q = ProcessingQueue()
        ..enqueue(_job('a'))
        ..enqueue(_job('b'));
      q.startNext();
      expect(canOpenSession('a', q.jobs), isFalse, reason: 'running');
      expect(canOpenSession('b', q.jobs), isFalse, reason: 'waiting');
    });

    test('is true for a session whose job is another one', () {
      final q = ProcessingQueue()..enqueue(_job('a'));
      q.startNext();
      expect(canOpenSession('b', q.jobs), isTrue);
    });

    test('is true again once the job ended', () {
      final q = ProcessingQueue()..enqueue(_job('a'));
      q.startNext();
      q.finish('a', const ProcessingProcessed());
      expect(canOpenSession('a', q.jobs), isTrue);
    });
  });

  group('SessionOpenGuard.isBlocked', () {
    test('reads the jobs of the processing state, and does not build the service when it does not exist', () {
      final idle = ProviderContainer(
        overrides: [
          sessionProcessingProvider.overrideWith(
            () => _RecordingProcessing(ProcessingSnapshot.empty),
          ),
        ],
      );
      addTearDown(idle.dispose);
      // Not read yet: the provider does not exist, so nothing is blocked.
      expect(idle.read(sessionOpenGuardProvider).isBlocked('a'), isFalse);

      final busy = ProviderContainer(
        overrides: [
          sessionProcessingProvider.overrideWith(
            () => _RecordingProcessing(
              ProcessingSnapshot(jobs: [_job('a'), _job('b')]),
            ),
          ),
        ],
      );
      addTearDown(busy.dispose);
      busy.read(sessionProcessingProvider);
      final guard = busy.read(sessionOpenGuardProvider);
      expect(guard.isBlocked('a'), isTrue, reason: 'running');
      expect(guard.isBlocked('b'), isTrue, reason: 'waiting');
      expect(guard.isBlocked('c'), isFalse, reason: 'another session');
    });

    test('Cancel processing calls the notifier cancel with the session id (the call the guard makes)', () {
      // `prompt` needs a BuildContext for the dialog, so the dialog step is not run here. After the user picks
      // Cancel processing it only calls this notifier method, then `open`.
      final container = ProviderContainer(
        overrides: [
          sessionProcessingProvider.overrideWith(
            () => _RecordingProcessing(ProcessingSnapshot.empty),
          ),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(
        sessionProcessingProvider.notifier,
      ) as _RecordingProcessing;
      container.read(sessionProcessingProvider.notifier).cancel('a');
      expect(notifier.cancelled, ['a']);
    });
  });

  group('cancel as the guard makes it (SessionProcessingService.cancel)', () {
    late ProcessingHarness h;
    setUp(() => h = ProcessingHarness());

    test('a waiting job is removed, the session can be opened and the running job is untouched', () async {
      h.addSession('a');
      h.addSession('b');
      h.request('a');
      h.request('b');
      await h.settle();
      expect(canOpenSession('b', h.now.jobs), isFalse);
      h.service.cancel('b');
      expect(canOpenSession('b', h.now.jobs), isTrue);
      expect(h.now.current!.sessionId, 'a');
      h.calls.single.answer();
      await h.settle();
      expect(h.stored.map((s) => s.$1.id), ['a']);
      expect(h.now.completion!.job.sessionId, 'a');
    });

    test('a running job stops at once, the session can be opened, and nothing is stored or announced', () async {
      h.addSession('a');
      h.request('a');
      await h.settle();
      expect(canOpenSession('a', h.now.jobs), isFalse);
      h.service.cancel('a');
      expect(canOpenSession('a', h.now.jobs), isTrue);
      expect(h.calls.single.token.isCancelled, isTrue);
      h.calls.single.answer();
      await h.settle();
      expect(h.stored, isEmpty);
      expect(h.now.completion, isNull);
      expect(h.now.failure, isNull);
    });
  });

  group('completionModelLabel', () {
    test('names a known Cloud model', () {
      final label = completionModelLabel(
        ModelVariant.cloud,
        'gemini-2.5-flash',
      );
      expect(label, const CompletionModelLabel.named('gemini-2.5-flash'));
      expect(label.name, 'gemini-2.5-flash');
    });

    test(
      'an unknown or blank name on the cloud reads as the cloud variant',
      () {
        expect(
          completionModelLabel(ModelVariant.cloud, null),
          const CompletionModelLabel.variant(ModelVariant.cloud),
        );
        expect(
          completionModelLabel(ModelVariant.cloud, '  '),
          const CompletionModelLabel.variant(ModelVariant.cloud),
        );
      },
    );

    test(
      'an on-device result is the on-device variant, whatever name is passed',
      () {
        expect(
          completionModelLabel(ModelVariant.onDevice, null),
          const CompletionModelLabel.variant(ModelVariant.onDevice),
        );
        expect(
          completionModelLabel(ModelVariant.onDevice, 'gemini-2.5-flash'),
          const CompletionModelLabel.variant(ModelVariant.onDevice),
        );
      },
    );

    test('an unknown variant reads as the cloud', () {
      expect(
        completionModelLabel(null, null),
        const CompletionModelLabel.variant(ModelVariant.cloud),
      );
    });
  });

  group('the completion notice', () {
    late ProcessingHarness h;
    setUp(() => h = ProcessingHarness());

    test(
      'a successful job sets it with the session and the Cloud model name',
      () async {
        h.addSession('a');
        h.autoResult = (_) => _cloud('gemini-test');
        h.request('a');
        await h.settle();
        final c = h.now.completion!;
        expect(c.job.sessionId, 'a');
        expect(c.job.title, 'Title a');
        expect(c.produced, ModelVariant.cloud);
        expect(c.model, const CompletionModelLabel.named('gemini-test'));
        expect(h.now.jobs, isEmpty);
      },
    );

    test('an on-device result names the on-device model, and an unknown cloud name the cloud', () async {
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(
        h.now.completion!.model,
        const CompletionModelLabel.variant(ModelVariant.onDevice),
      );

      h.addSession('b');
      h.autoResult = (_) => _cloud(null);
      h.request('b');
      await h.settle();
      expect(h.now.completion!.job.sessionId, 'b');
      expect(
        h.now.completion!.model,
        const CompletionModelLabel.variant(ModelVariant.cloud),
      );
    });

    test('a cancelled job sets none', () async {
      h.addSession('a');
      h.request('a');
      await h.settle();
      h.service.cancel('a');
      h.calls.single.answer();
      await h.settle();
      expect(h.now.completion, isNull);
    });

    test('a failed job sets none, only a failure notice', () async {
      h.addSession('a');
      h.autoResult = (_) => const InferenceFailed(NetworkUnavailable());
      h.request('a');
      await h.settle();
      expect(h.now.completion, isNull);
      expect(h.now.failure!.reason, ProcessingFailure.offline);
    });

    test('a newer notice replaces the older one', () async {
      h.addSession('a');
      h.addSession('b');
      h.autoResult = (_) => _cloud();
      h.request('a');
      await h.settle();
      expect(h.now.completion!.job.sessionId, 'a');
      h.request('b');
      await h.settle();
      expect(h.now.completion!.job.sessionId, 'b');
    });

    test('dismissCompletion removes it', () async {
      h.addSession('a');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.now.completion, isNotNull);
      h.service.dismissCompletion();
      expect(h.now.completion, isNull);
      expect(h.now.isIdle, isTrue);
      expect(h.snapshots.last.completion, isNull);
    });

    test('stays while a later job runs', () async {
      h.addSession('a');
      h.addSession('b');
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      h.autoAnswer = null;
      h.request('b');
      await h.settle();
      expect(h.now.current!.sessionId, 'b');
      expect(h.now.completion!.job.sessionId, 'a');
      expect(h.now.isIdle, isFalse);
    });

    test('coexists with a failure notice of another session', () async {
      h.addSession('a');
      h.addSession('b');
      h.autoResult = (_) => const InferenceFailed(NetworkUnavailable());
      h.request('a');
      await h.settle();
      h.autoResult = null;
      h.autoAnswer = kAnswer;
      h.request('b');
      await h.settle();
      expect(h.now.failure!.job.sessionId, 'a');
      expect(h.now.completion!.job.sessionId, 'b');
      h.service.dismissFailure();
      expect(h.now.completion!.job.sessionId, 'b');
    });

    test('is dropped on sign-out (cancelAll)', () async {
      h.addSession('a');
      h.addSession('b');
      h.autoResult = (_) => const InferenceFailed(NetworkUnavailable());
      h.request('b');
      await h.settle();
      h.autoResult = null;
      h.autoAnswer = kAnswer;
      h.request('a');
      await h.settle();
      expect(h.now.completion, isNotNull);
      expect(h.now.failure, isNotNull);
      h.service.cancelAll();
      expect(h.now.completion, isNull);
      expect(h.now.failure, isNull);
      expect(h.now.isIdle, isTrue);
    });

    test(
      'is dropped with its session when the session is cancelled or deleted',
      () async {
        h.addSession('a');
        h.autoAnswer = kAnswer;
        h.request('a');
        await h.settle();
        h.service.cancel('a');
        expect(h.now.completion, isNull);
      },
    );
  });

  group('the failure notice (46.1)', () {
    late ProcessingHarness h;
    setUp(() {
      h = ProcessingHarness()
        ..addSession('a')
        ..addSession('b');
    });

    Future<void> failA() async {
      h.autoResult = (_) => const InferenceFailed(NetworkUnavailable());
      h.request('a');
      await h.settle();
      expect(h.now.failure!.job.sessionId, 'a');
    }

    test('stays when a later job of another session succeeds', () async {
      await failA();
      h.autoResult = null;
      h.autoAnswer = kAnswer;
      h.request('b');
      await h.settle();
      expect(h.now.failure!.job.sessionId, 'a');
      expect(h.now.completion!.job.sessionId, 'b');
    });

    test('stays when a later job of another session is cancelled', () async {
      await failA();
      h.autoResult = null;
      h.request('b');
      await h.settle();
      h.service.cancel('b');
      h.calls.single.answer();
      await h.settle();
      expect(h.now.failure!.job.sessionId, 'a');
      expect(h.now.completion, isNull);
    });

    test(
      'a retry of the same session clears it, and a new failure replaces it',
      () async {
        await failA();
        h.autoResult = null;
        h.request('a', manual: true);
        expect(h.now.failure, isNull);
        await h.settle();
        expect(h.calls, hasLength(1));
        h.calls.single.fail(const InferenceFailed(NetworkUnavailable()));
        await h.settle();
        expect(h.now.failure!.reason, ProcessingFailure.offline);
      },
    );
  });
}
