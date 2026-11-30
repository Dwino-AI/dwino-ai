// ignore_for_file: prefer_initializing_formals
// Sends Tutor and transcription requests through the AI gateway (Requirements 11, 24, 25, 31, 34; design "Tutor
// request assembly"). Every call is one metered request: pre-flight, call, settlement. Nothing is charged for a
// failed call. This file holds no content logging.
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart' show HybridCancelToken;
import 'package:dwino_ai/core/data/repositories/credit_service.dart' show SettlementResult;
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_prompt.dart';

sealed class TutorResult {
  const TutorResult();
}

/// The model answered. [reply] is the parsed answer; [response] keeps the raw parts for storage.
final class TutorReplied extends TutorResult {
  final ParsedReply reply;
  final ModelResponse response;
  final String requestId;
  final int latencyMs;

  /// Completes when the settlement ran (null result when it is queued for later).
  final Future<SettlementResult?> settlement;
  const TutorReplied({
    required this.reply,
    required this.response,
    required this.requestId,
    required this.latencyMs,
    required this.settlement,
  });
}

/// The request did not produce a reply and nothing was charged.
final class TutorFailed extends TutorResult {
  final AppError error;
  final int? requiredMicro;
  final int? availableMicro;
  const TutorFailed(this.error, {this.requiredMicro, this.availableMicro});
}

/// The user declined the estimated cost.
final class TutorDeclined extends TutorResult {
  const TutorDeclined();
}

/// [turns] without the model turns at its end. The model API rejects a request that ends with a model turn; one only
/// gets here through a bug in how the history is put together, so it is logged with the order of the turns.
List<PromptTurn> withoutTrailingModelTurns(List<PromptTurn> turns) {
  var end = turns.length;
  while (end > 0 && turns[end - 1].fromModel) {
    end--;
  }
  if (end == turns.length) return turns;
  AppLog.error(
    LogCode.tutorTurnFailed,
    detail:
        'Tutor history ended with ${turns.length - end} model turn(s); they were dropped before the call. '
        'roles=${[for (final t in turns) t.fromModel ? 'model' : 'user'].join(',')}',
  );
  return turns.sublist(0, end);
}

class TutorClient {
  final String workspaceId;
  final String actorId;
  final String sessionId;
  final Backoff _backoff;
  final Random _random;
  final Future<void> Function(Duration) _sleep;
  final Stopwatch Function() _stopwatch;

  TutorClient({
    required this.workspaceId,
    required this.actorId,
    required this.sessionId,
    Backoff backoff = Backoff.userDriven,
    Random? random,
    Future<void> Function(Duration)? sleep,
    Stopwatch Function()? stopwatch,
  }) : _backoff = backoff,
       _random = random ?? Random(),
       _sleep = sleep ?? Future<void>.delayed,
       _stopwatch = stopwatch ?? Stopwatch.new;

  /// Errors that a second try can fix. Rate limits are already retried by the cloud client (Requirement 34.6).
  static bool _transient(AppError e) => e is Timeout || e is ServerError;

  /// Sends one Tutor turn on the `tutor_llm` role. Retries a timeout or server error up to 3 attempts with jittered
  /// backoff. A retry of the same logical turn by the user must pass a new call (new Request_Id).
  ///
  /// The call is one part of [bundle], the Turn_Bundle of the user action, which settles once when it closes.
  Future<TutorResult> send(
    TutorPrompt prompt, {
    required AiBundle bundle,
    List<PromptTurn> followUp = const [],
    CostConfirmation? confirm,
    HybridCancelToken? cancel,
    void Function(String heading)? onThought,
  }) async {
    final turns = withoutTrailingModelTurns([...prompt.turns, ...followUp]);
    final request = AiRequest(
      role: ModelRole.tutorLlm,
      turns: turns,
      systemInstruction: prompt.systemInstruction,
      workspaceId: workspaceId,
      actorId: actorId,
      sessionId: sessionId,
      reason: LedgerReason.tutorTurn,
      flag: Flag.tutor,
      tools: prompt.tools,
      cancel: cancel,
      onThought: onThought,
    );
    final watch = _stopwatch()..start();
    for (var attempt = 0; ; attempt++) {
      final outcome = await bundle.generate(request, confirm: confirm);
      switch (outcome) {
        case AiSuccess(:final response, :final requestId, :final settlement):
          return TutorReplied(
            reply: ReplyParser.parse(response.parts.isEmpty ? [TextPart(response.text)] : response.parts),
            response: response,
            requestId: requestId,
            latencyMs: watch.elapsedMilliseconds,
            settlement: settlement,
          );
        case AiDeclined():
          return const TutorDeclined();
        case AiFailure(:final error, :final requiredMicro, :final availableMicro):
          if (error is Cancelled) return TutorFailed(error);
          if (_transient(error) && _backoff.allows(attempt + 1)) {
            await _sleep(_backoff.delay(attempt, _random));
            continue;
          }
          return TutorFailed(error, requiredMicro: requiredMicro, availableMicro: availableMicro);
      }
    }
  }

  /// Transcribes several Student_Turn videos in one request on the `transcription_llm` role, charged as its own
  /// request. Returns the transcripts that were made, by sequence number; empty on any failure (the Tutor turn never
  /// depends on it).
  Future<Map<int, String>> transcribeBatch(List<TurnToTranscribe> turns, {required AiBundle bundle}) async {
    if (turns.isEmpty) return const {};
    final outcome = await bundle.generate(
      batchTranscriptionRequest(turns, workspaceId: workspaceId, actorId: actorId, sessionId: sessionId),
    );
    return switch (outcome) {
      AiSuccess(:final response) => parseBatchTranscripts(response.text),
      _ => const {},
    };
  }
}
