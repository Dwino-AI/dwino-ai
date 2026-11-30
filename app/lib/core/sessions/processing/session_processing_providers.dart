// Wires the session processing service to the app (Requirement 55): repositories, the InferenceRouter, the
// Retrieval_Index, the signed-in user and the two per-user preferences.
import 'dart:async';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_providers.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/processing_preferences.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_prompt.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_scheduler.dart';
import 'package:dwino_ai/core/services/sign_out_hooks_provider.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/sessions/processing/session_processing_providers.g.dart';

/// The processing jobs of this device. The state is what the status bar and the session list read.
@Riverpod(keepAlive: true)
class SessionProcessing extends _$SessionProcessing {
  late SessionProcessingService _service;

  @override
  ProcessingSnapshot build() {
    final uid = ref.watch(currentUidProvider);
    final prefs = ref.watch(sharedPreferencesProvider);
    final sessions = ref.watch(sessionRepositoryProvider);
    final events = ref.watch(eventRepositoryProvider);
    final summaries = ref.watch(summaryRepositoryProvider);
    final router = ref.watch(inferenceRouterProvider);
    final service = SessionProcessingService(
      ProcessingEnv(
        uid: () => uid,
        introSeen: () => uid == null || (prefs.getBool(processingIntroKey(uid)) ?? false),
        markIntroSeen: () async {
          if (uid != null) await prefs.setBool(processingIntroKey(uid), true);
        },
        loadSession: (id) async => switch (await sessions.get(id)) {
          Current<TutorSession>(:final value) => value,
          _ => null,
        },
        loadSummary: summaries.get,
        conversationEvents: (id, afterSeq) => events.conversationEvents(id, afterSeq: afterSeq),
        transcribeTurns: (id, workspaceId, turns, cancel) async {
          final actor = uid;
          if (actor == null) return;
          final batcher = TranscriptionBatcher(
            transcribe: (seqs) async {
              final items = <TurnToTranscribe>[];
              for (final seq in seqs) {
                // The session was just open, so its videos are in the device's own copy.
                final bytes = await events.loadHeavy(id, seq, cacheFirst: true);
                if (bytes == null) continue;
                final ms = turns.firstWhere((t) => t.seq == seq).durationMs;
                items.add(
                  TurnToTranscribe(
                    seq,
                    VideoPart(
                      bytes,
                      mimeType: 'video/mp4',
                      duration: Duration(milliseconds: ms),
                    ),
                  ),
                );
              }
              if (items.isEmpty || cancel.isCancelled) return const {};
              final outcome = await ref
                  .read(aiGatewayProvider)
                  .generate(
                    batchTranscriptionRequest(items, workspaceId: workspaceId, actorId: actor, sessionId: id, cancel: cancel),
                    confirm: (_) async => true,
                  );
              return outcome is AiSuccess ? parseBatchTranscripts(outcome.response.text) : const <int, String>{};
            },
            // Written as soon as a batch returns, whatever the summary does later. A rejected write is logged here
            // (the batcher itself ignores it), so a rules denial does not pass unseen.
            persist: (seq, status, {transcript}) => events
                .updateTranscript(id, seq, transcript: transcript, status: status)
                .catchError((Object error, StackTrace stack) {
                  AppLog.error(
                    LogCode.sessionProcessingIssue,
                    error: error,
                    stackTrace: stack,
                    detail: 'transcriptPersistFailed $id/$seq',
                  );
                }),
          );
          await batcher.run([for (final t in turns) t.seq]);
        },
        infer: (job, cancel) => router.run(job, confirm: (_) async => true, cancel: cancel),
        storeSummary: (summary, {required replace}) => summaries.store(summary, replace: replace),
        indexDocument: (doc) async {
          final index = await ref.read(retrievalServiceProvider.future);
          await index?.upsert(doc);
        },
        now: DateTime.now,
        delay: (d) => Future<void>.delayed(d),
        log: (code, {error, stack, detail}) => AppLog.error(
          LogCode.sessionProcessingIssue,
          error: error,
          stackTrace: stack,
          detail: '$code ${detail ?? ''}',
        ),
      ),
      onChanged: (s) => state = s,
    );
    _service = service;
    final unregister = ref.read(signOutHooksProvider).register(() async => service.cancelAll());
    ref.onDispose(() {
      unregister();
      service.dispose();
    });
    return ProcessingSnapshot.empty;
  }

  /// A Process action or a Retry: starts at once whatever the automatic switch says.
  bool process({required String workspaceId, required String sessionId, required String title}) =>
      _service.request(sessionId: sessionId, workspaceId: workspaceId, title: title, manual: true);

  /// The Student left a session screen. Starts a job when Requirement 55.1 says so. [openedLastSeq] is the session's
  /// `lastSeq` when the screen opened, to know whether events were written while it was open.
  Future<void> sessionClosed({
    required String workspaceId,
    required String sessionId,
    required int openedLastSeq,
  }) async {
    if (!ref.read(autoProcessSessionsProvider)) return;
    try {
      final loaded = await ref.read(sessionRepositoryProvider).get(sessionId);
      if (loaded is! Current<TutorSession>) return;
      final session = loaded.value;
      if (shouldProcessOnClose(
        autoProcess: true,
        processable: session.lastSeq > 0,
        hasSummary: session.hasSummary,
        eventsWritten: session.lastSeq > openedLastSeq,
      )) {
        _service.request(sessionId: sessionId, workspaceId: workspaceId, title: session.title);
      }
    } on Object catch (error, stack) {
      AppLog.error(LogCode.sessionProcessingIssue, error: error, stackTrace: stack, detail: 'close $sessionId');
    }
  }

  /// A session was deleted: its job stops and its failure notice goes (Requirement 55.10).
  void cancel(String sessionId) => _service.cancel(sessionId);

  void retry() => _service.retry();
  void dismissFailure() => _service.dismissFailure();
  void dismissCompletion() => _service.dismissCompletion();
  Future<void> acknowledgeIntro() => _service.acknowledgeIntro();
}
