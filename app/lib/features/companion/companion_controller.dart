// ignore_for_file: prefer_initializing_formals
// Runs a Companion_Tool, stores its result and lists stored results (Requirements 31, 42).
//
// A call goes through the InferenceRouter, so the route (on-device first or cloud), the credit check, the cost
// confirmation above the threshold and the billing of a cloud answer are decided there. This class adds the kill
// switch, the parsing of the answer, the size limit with one retry for a shorter result, and the storage.
import 'dart:async';
import 'dart:convert';

import 'package:dwino_ai/core/ai/ai_gateway.dart' show CostConfirmation;
import 'package:dwino_ai/core/ai/ai_types.dart' show ImagePart;
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart';
import 'package:dwino_ai/features/companion/study_context.dart';
import 'package:dwino_ai/features/companion/game/game_round.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/companion/companion_controller.g.dart';

/// What one run asks for: the prompt (normal and shorter), the answer schema and the parser of the tool.
class CompanionSpec {
  final CompanionTool tool;
  final InferenceTask task;

  /// A short description of the input for the stored result. Never the full text.
  final String inputSummary;
  final String Function({required bool shorter}) _prompt;
  final Map<String, Object?> schema;
  final CompanionOutput? Function(String text) parse;

  /// Judges an on-device answer; a rejected answer is asked again in the cloud. Defaults to "it parses".
  final bool Function(CompanionOutput output)? acceptOnDevice;

  /// An image the prompt refers to (image translation). Null for text input.
  final ImagePart? image;

  const CompanionSpec({
    required this.tool,
    required this.task,
    required this.inputSummary,
    required String Function({required bool shorter}) prompt,
    required this.schema,
    required this.parse,
    this.acceptOnDevice,
    this.image,
  }) : _prompt = prompt;

  String prompt({bool shorter = false}) => _prompt(shorter: shorter);

  factory CompanionSpec.summarize(String text) => CompanionSpec(
    tool: CompanionTool.summarize,
    task: InferenceTask.companionSummarize,
    inputSummary: describeInput(text),
    prompt: ({required shorter}) => buildSummarizePrompt(text, shorter: shorter),
    schema: kSummarySchema,
    parse: parseSummary,
  );

  factory CompanionSpec.translate(String text, {required String targetLanguage}) => CompanionSpec(
    tool: CompanionTool.translate,
    task: InferenceTask.companionTranslate,
    inputSummary: '${describeInput(text, maxChars: 100)} → $targetLanguage',
    prompt: ({required shorter}) => buildTranslatePrompt(text, targetLanguage: targetLanguage, shorter: shorter),
    schema: kTranslationSchema,
    parse: parseTranslation,
  );

  /// Translates the text in [image]. [imageName] only describes the input in the stored result. Where the device
  /// cannot read images the router sends the call to the cloud (Requirement 42, design A7).
  factory CompanionSpec.translateImage(ImagePart image, {required String imageName, required String targetLanguage}) =>
      CompanionSpec(
        tool: CompanionTool.translate,
        task: InferenceTask.companionTranslate,
        inputSummary: '${describeInput(imageName, maxChars: 100)} → $targetLanguage',
        prompt: ({required shorter}) => buildTranslateImagePrompt(targetLanguage: targetLanguage, shorter: shorter),
        schema: kTranslationSchema,
        parse: parseTranslation,
        image: image,
      );

  /// [count] is clamped to 3..15 (Requirement 42.7). [studyContext] is the recent study context of the topic source:
  /// background for a typed topic, or the subject material when [material] is empty (Requirement 42.14).
  factory CompanionSpec.quiz(String material, {required int count, StudyContext? studyContext}) {
    final n = count.clamp(kQuizMinQuestions, kQuizMaxQuestions);
    final context = (studyContext == null || studyContext.isEmpty) ? null : studyContext;
    return CompanionSpec(
      tool: CompanionTool.quiz,
      task: InferenceTask.companionQuiz,
      inputSummary: describeInput(material.trim().isEmpty && context != null ? context.titles.join(', ') : material),
      prompt: ({required shorter}) =>
          buildQuizPrompt(material, count: n, shorter: shorter, studyContext: context?.block),
      schema: quizSchema(n),
      parse: (t) => parseQuiz(t, maxQuestions: n),
      // A device that wrote fewer valid questions than asked is not good enough; the cloud is asked again.
      acceptOnDevice: (o) => o is QuizOutput && o.questions.length >= n,
    );
  }
}

sealed class CompanionRunResult {
  const CompanionRunResult();
}

final class CompanionCompleted extends CompanionRunResult {
  /// The stored result. `id` is empty when the write could not be confirmed yet (offline); the write stays queued.
  final CompanionResult result;
  final CompanionOutput output;

  /// Completes when a cloud answer is settled. Null for an on-device answer.
  final Future<Object?>? settlement;
  const CompanionCompleted({required this.result, required this.output, this.settlement});

  bool get savedConfirmed => result.id.isNotEmpty;
}

final class CompanionFailed extends CompanionRunResult {
  final AppError error;
  final int? requiredMicro;
  final int? availableMicro;
  const CompanionFailed(this.error, {this.requiredMicro, this.availableMicro});
}

/// The Student declined the estimated cost.
final class CompanionDeclined extends CompanionRunResult {
  const CompanionDeclined();
}

/// The answer of one model call of the True_False_Game (a claim, an answer or a check of a reason).
sealed class GameCall<T> {
  const GameCall();
}

final class GameCallDone<T> extends GameCall<T> {
  final T value;
  final ProducedBy producedBy;
  final String? modelId;
  const GameCallDone(this.value, {required this.producedBy, this.modelId});
}

final class GameCallFailed<T> extends GameCall<T> {
  final AppError error;
  final int? requiredMicro;
  final int? availableMicro;
  const GameCallFailed(this.error, {this.requiredMicro, this.availableMicro});
}

/// The Student declined the estimated cost.
final class GameCallDeclined<T> extends GameCall<T> {
  const GameCallDeclined();
}

class CompanionController {
  final Future<InferenceResult> Function(InferenceJob job, {CostConfirmation? confirm}) _run;
  final CompanionRepository _repository;
  final bool Function(Flag flag) _flag;
  final int Function() _maxResultBytes;
  final String? Function() _uid;
  final void Function(AnalyticsEvent event) _log;
  final DateTime Function() _now;

  /// How long a save waits for the server before the result is shown with its write still queued.
  final Duration saveWait;

  CompanionController({
    required Future<InferenceResult> Function(InferenceJob job, {CostConfirmation? confirm}) run,
    required CompanionRepository repository,
    required bool Function(Flag flag) flag,
    required int Function() maxResultBytes,
    required String? Function() uid,
    required void Function(AnalyticsEvent event) log,
    DateTime Function()? now,
    this.saveWait = const Duration(seconds: 4),
  }) : _run = run,
       _repository = repository,
       _flag = flag,
       _maxResultBytes = maxResultBytes,
       _uid = uid,
       _log = log,
       _now = now ?? DateTime.now;

  /// Whether the kill switch of [tool] is on.
  bool enabled(CompanionTool tool) => switch (tool) {
    CompanionTool.summarize => _flag(Flag.summarize),
    CompanionTool.translate => _flag(Flag.translate),
    CompanionTool.quiz => _flag(Flag.quiz),
    CompanionTool.game => _flag(Flag.game),
    CompanionTool.unknown => false,
  };

  /// The bytes a result takes in its document: the fields the Student's result carries, as JSON.
  static int storedBytes({required String input, required String output, String? modelId}) =>
      utf8.encode(jsonEncode({'input': input, 'output': output, 'modelId': ?modelId})).length;

  /// Runs [spec] in [workspaceId] and stores the result. [confirm] asks the Student to accept a cloud cost above the
  /// threshold. A result above the size limit is asked again once, shorter; a second one that is too large is not
  /// stored (Requirement 42.10).
  Future<CompanionRunResult> run(
    CompanionSpec spec, {
    required String workspaceId,
    CostConfirmation? confirm,
    String? sessionId,
  }) async {
    CompanionRunResult done(CompanionRunResult r, String outcome, {ProducedBy? by}) {
      _log(CompanionRun(tool: spec.tool.name, producedBy: by?.name ?? 'none', outcome: outcome));
      return r;
    }

    final uid = _uid();
    if (uid == null) return done(const CompanionFailed(Unknown(detail: 'no signed-in user')), 'failed');
    if (!enabled(spec.tool)) {
      return done(CompanionFailed(FlagDisabled(spec.tool.name, detail: 'kill switch off')), 'disabled');
    }
    final limit = _maxResultBytes();
    for (final shorter in const [false, true]) {
      final outcome = await _run(
        InferenceJob(
          task: spec.task,
          prompt: spec.prompt(shorter: shorter),
          systemInstruction: kCompanionSystemInstruction,
          responseSchema: spec.schema,
          image: spec.image,
          workspaceId: workspaceId,
          actorId: uid,
          sessionId: sessionId,
          accept: (text) {
            final o = spec.parse(text);
            return o != null && (spec.acceptOnDevice?.call(o) ?? true);
          },
        ),
        confirm: confirm,
      );
      switch (outcome) {
        case InferenceDeclined():
          return done(const CompanionDeclined(), 'declined');
        case InferenceFailed(:final error, :final requiredMicro, :final availableMicro):
          return done(
            CompanionFailed(error, requiredMicro: requiredMicro, availableMicro: availableMicro),
            'failed',
          );
        case InferenceDone(:final text, :final producedBy, :final modelId, :final settlement):
          final parsed = spec.parse(text);
          if (parsed == null) {
            return done(
              CompanionFailed(ValidationError(detail: 'the ${spec.tool.name} answer could not be read')),
              'invalid',
              by: producedBy,
            );
          }
          final encoded = parsed.encode();
          if (storedBytes(input: spec.inputSummary, output: encoded, modelId: modelId) > limit) {
            if (!shorter) continue;
            return done(
              const CompanionFailed(PayloadTooLarge(detail: 'the result is over the limit twice')),
              'too_large',
              by: producedBy,
            );
          }
          final draft = CompanionResult(
            id: '',
            workspaceId: workspaceId,
            tool: spec.tool,
            input: spec.inputSummary,
            output: encoded,
            producedBy: producedBy,
            modelId: producedBy == ProducedBy.cloud ? modelId : null,
            createdAt: _now(),
            updatedAt: _now(),
          );
          final CompanionResult saved;
          try {
            saved = await _save(uid, draft);
          } on Object catch (e, s) {
            // A rejected write (rules, quota) is shown as a failure; nothing was stored.
            return done(
              CompanionFailed(Unknown(detail: 'saving the result failed', cause: e, causeStack: s)),
              'failed',
              by: producedBy,
            );
          }
          return done(
            CompanionCompleted(result: saved, output: parsed, settlement: settlement),
            'completed',
            by: producedBy,
          );
      }
    }
    // Unreachable: the second pass always returns.
    return done(const CompanionFailed(Unknown(detail: 'no pass returned')), 'failed');
  }

  /// One model call of the True_False_Game. The game keeps its own state and stores a whole round at the end, so a call
  /// is not stored here. It goes through the InferenceRouter like every Companion_Tool call (kill switch, credit check,
  /// cost confirmation, billing of a cloud answer).
  Future<GameCall<T>> askGame<T>({
    required String prompt,
    required Map<String, Object?> schema,
    required T? Function(String text) parse,
    required String workspaceId,
    CostConfirmation? confirm,
  }) async {
    void log(String outcome, [ProducedBy? by]) =>
        _log(CompanionRun(tool: CompanionTool.game.name, producedBy: by?.name ?? 'none', outcome: outcome));
    final uid = _uid();
    if (uid == null) {
      log('failed');
      return const GameCallFailed(Unknown(detail: 'no signed-in user'));
    }
    if (!enabled(CompanionTool.game)) {
      log('disabled');
      return GameCallFailed(FlagDisabled(CompanionTool.game.name, detail: 'kill switch off'));
    }
    final outcome = await _run(
      InferenceJob(
        task: InferenceTask.companionGame,
        prompt: prompt,
        systemInstruction: kCompanionSystemInstruction,
        responseSchema: schema,
        workspaceId: workspaceId,
        actorId: uid,
        accept: (text) => parse(text) != null,
      ),
      confirm: confirm,
    );
    switch (outcome) {
      case InferenceDeclined():
        log('declined');
        return const GameCallDeclined();
      case InferenceFailed(:final error, :final requiredMicro, :final availableMicro):
        log('failed');
        return GameCallFailed(error, requiredMicro: requiredMicro, availableMicro: availableMicro);
      case InferenceDone(:final text, :final producedBy, :final modelId):
        final value = parse(text);
        if (value == null) {
          log('invalid', producedBy);
          return GameCallFailed(ValidationError(detail: 'the game answer could not be read'));
        }
        log('completed', producedBy);
        return GameCallDone(value, producedBy: producedBy, modelId: producedBy == ProducedBy.cloud ? modelId : null);
    }
  }

  /// Stores a finished round as one result. [producedBy] is the class of the models that wrote it: the cloud when any
  /// call of the round ran there, [modelId] being the last cloud model. A round over the size limit loses its free
  /// text first (see [GameRound.shrunk]); when it is still too large nothing is stored (Requirement 42.10).
  Future<CompanionRunResult> saveGameRound(
    GameRound round, {
    required String workspaceId,
    required ProducedBy producedBy,
    String? modelId,
    String? subject,
  }) async {
    CompanionRunResult done(CompanionRunResult r, String outcome) {
      _log(CompanionRun(tool: CompanionTool.game.name, producedBy: producedBy.name, outcome: outcome));
      return r;
    }

    final uid = _uid();
    if (uid == null) return done(const CompanionFailed(Unknown(detail: 'no signed-in user')), 'failed');
    final limit = _maxResultBytes();
    final summary = describeInput(
      (subject?.trim().isNotEmpty ?? false) ? subject! : round.claims.first.text,
      maxChars: 100,
    );
    GameRound? fitted;
    for (final level in const [0, 1, 2]) {
      final candidate = level == 0 ? round : round.shrunk(level);
      if (storedBytes(input: summary, output: candidate.encode(), modelId: modelId) <= limit) {
        fitted = candidate;
        break;
      }
    }
    if (fitted == null) {
      return done(const CompanionFailed(PayloadTooLarge(detail: 'the round is over the limit')), 'too_large');
    }
    final draft = CompanionResult(
      id: '',
      workspaceId: workspaceId,
      tool: CompanionTool.game,
      input: summary,
      output: fitted.encode(),
      producedBy: producedBy,
      modelId: producedBy == ProducedBy.cloud ? modelId : null,
      createdAt: _now(),
      updatedAt: _now(),
    );
    try {
      final saved = await _save(uid, draft);
      return done(CompanionCompleted(result: saved, output: GameRoundOutput(fitted)), 'completed');
    } on Object catch (e, s) {
      return done(CompanionFailed(Unknown(detail: 'saving the result failed', cause: e, causeStack: s)), 'failed');
    }
  }

  /// Saves the result. Offline, the write waits in the local queue and never completes, so the result is shown
  /// after [saveWait] with an empty id and the queued write goes on in the background.
  Future<CompanionResult> _save(String uid, CompanionResult draft) async {
    final write = _repository.save(uid, draft);
    try {
      final id = await write.timeout(saveWait);
      return CompanionResult(
        id: id,
        workspaceId: draft.workspaceId,
        tool: draft.tool,
        input: draft.input,
        output: draft.output,
        producedBy: draft.producedBy,
        modelId: draft.modelId,
        createdAt: draft.createdAt,
        updatedAt: draft.updatedAt,
      );
    } on TimeoutException {
      unawaited(write.then<void>((_) {}, onError: (Object _) {}));
      return draft;
    }
  }

  /// Stored results of [workspaceId], newest first. Works offline: Firestore answers from its local cache.
  Future<Page<CompanionResult>> results(String workspaceId, {PageCursor? after, int? limit}) async {
    final uid = _uid();
    if (uid == null) return const Page(items: []);
    return _repository.list(uid, workspaceId, after: after, limit: limit);
  }

  /// Decodes a stored result for display. Null when it cannot be read (for example a newer schema).
  CompanionOutput? decode(CompanionResult result) => CompanionOutput.decode(result.tool, result.output);

  Future<void> delete(String resultId) async {
    final uid = _uid();
    if (uid != null) await _repository.delete(uid, resultId);
  }
}

@Riverpod(keepAlive: true)
CompanionController companionController(Ref ref) {
  final router = ref.watch(inferenceRouterProvider);
  return CompanionController(
    run: (job, {confirm}) => router.run(job, confirm: confirm),
    repository: ref.watch(companionRepositoryProvider),
    flag: (f) => ref.read(flagEnabledProvider(f)),
    maxResultBytes: () => ref.read(limitsConfigProvider).companionResultMaxBytes,
    uid: () => ref.read(currentUidProvider),
    log: ref.watch(analyticsServiceProvider).log,
  );
}
