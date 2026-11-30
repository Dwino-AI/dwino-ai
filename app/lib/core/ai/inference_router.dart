// ignore_for_file: prefer_initializing_formals
// Runs the model calls that are not part of a Tutor turn (design "Inference routing and the hybrid bridge", A5,
// Requirements 31, 42, Property 35). Every such call goes through the SDK hybrid mode where the platform has it: Dart
// picks the mode, the SDK picks device or cloud, and the AI gateway bills from the inference source (an on-device
// answer is free, a cloud answer is settled from its usage). The calls of a Tutor turn never come here.
import 'dart:async';
import 'dart:convert';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_prompt.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';

/// What is being asked. Every task has one Model_Role, one ledger reason and one kill switch.
enum InferenceTask {
  tutorTurn(ModelRole.tutorLlm, LedgerReason.tutorTurn, Flag.tutor),
  transcription(ModelRole.transcriptionLlm, LedgerReason.transcription, Flag.tutor),
  cloudSpeech(ModelRole.tutorTts, LedgerReason.tts, Flag.cloudTts),
  summary(ModelRole.summaryLlm, LedgerReason.summary, null),
  companionSummarize(ModelRole.companionLlm, LedgerReason.companionSummarize, Flag.summarize),
  companionTranslate(ModelRole.companionLlm, LedgerReason.companionTranslate, Flag.translate),
  companionQuiz(ModelRole.companionLlm, LedgerReason.companionQuiz, Flag.quiz),
  companionGame(ModelRole.companionLlm, LedgerReason.companionGame, Flag.game);

  final ModelRole role;
  final LedgerReason reason;
  final Flag? flag;
  const InferenceTask(this.role, this.reason, this.flag);

  /// The calls of a Tutor turn: the Tutor call, the transcription and the speech. They never use the bridge.
  bool get partOfTutorTurn => this == tutorTurn || this == transcription || this == cloudSpeech;
}

/// How one call runs.
sealed class InferencePlan {
  const InferencePlan();
}

/// Through the AI gateway and the cloud client (calls of a Tutor turn, or no hybrid SDK on this platform).
final class CloudClientPlan extends InferencePlan {
  const CloudClientPlan();
  @override
  bool operator ==(Object other) => other is CloudClientPlan;
  @override
  int get hashCode => 0;
}

/// Through the hybrid SDK in [mode].
final class BridgePlan extends InferencePlan {
  final HybridMode mode;
  const BridgePlan(this.mode);
  @override
  bool operator ==(Object other) => other is BridgePlan && other.mode == mode;
  @override
  int get hashCode => mode.hashCode;
}

/// The call cannot run: the credit check failed and the on-device model is not ready.
final class RefusePlan extends InferencePlan {
  const RefusePlan();
  @override
  bool operator ==(Object other) => other is RefusePlan;
  @override
  int get hashCode => 2;
}

/// Property 35, as a pure function.
///
/// [checkPassed] is the outcome of the credit check at the cloud price. A check that failed because of credits, a
/// daily cap or the connection lets a ready on-device model answer for free; other failures (a kill switch, a model
/// unavailable) stop the call before this is asked.
InferencePlan selectInferencePlan({
  required InferenceTask task,
  required bool bridgeAvailable,
  required InferencePreference preference,
  required bool hybridFlag,
  required bool selfTestFailed,
  required bool checkPassed,
  required HybridStatus status,
}) {
  if (task.partOfTutorTurn || !bridgeAvailable) return const CloudClientPlan();
  final wantsDevice = preference == InferencePreference.onDeviceWithCloudFallback && hybridFlag && !selfTestFailed;
  if (!wantsDevice) return checkPassed ? const BridgePlan(HybridMode.onlyInCloud) : const RefusePlan();
  if (checkPassed) return const BridgePlan(HybridMode.preferOnDevice);
  return status is HybridReady ? const BridgePlan(HybridMode.onlyOnDevice) : const RefusePlan();
}

/// One request: a self-contained prompt, an optional image and an optional response schema.
class InferenceJob {
  final InferenceTask task;
  final String prompt;
  final String? systemInstruction;
  final ImagePart? image;
  final Map<String, Object?>? responseSchema;
  final String workspaceId;
  final String actorId;
  final String? sessionId;

  /// Judges an on-device answer. A rejected answer is asked again in the cloud.
  final bool Function(String text)? accept;
  const InferenceJob({
    required this.task,
    required this.prompt,
    required this.workspaceId,
    required this.actorId,
    this.systemInstruction,
    this.image,
    this.responseSchema,
    this.sessionId,
    this.accept,
  });
}

sealed class InferenceResult {
  const InferenceResult();
}

final class InferenceDone extends InferenceResult {
  final String text;

  /// The class of model that produced [text] (Requirement 31.10).
  final ProducedBy producedBy;

  /// The cloud model that answered, or null for the device.
  final String? modelId;

  /// Completes when the call settled. Null when nothing was charged.
  final Future<Object?>? settlement;
  const InferenceDone({required this.text, required this.producedBy, this.modelId, this.settlement});
}

final class InferenceFailed extends InferenceResult {
  final AppError error;
  final int? requiredMicro;
  final int? availableMicro;
  const InferenceFailed(this.error, {this.requiredMicro, this.availableMicro});
}

/// The Student declined the estimated cost.
final class InferenceDeclined extends InferenceResult {
  const InferenceDeclined();
}

/// What a hybrid call needs from the AI gateway (the gateway's `generateHybrid` and `generate`).
typedef HybridGenerate = Future<AiOutcome> Function(AiRequest request, HybridCall call, {CostConfirmation? confirm});
typedef CloudGenerate = Future<AiOutcome> Function(AiRequest request, {CostConfirmation? confirm});

class InferenceRouter {
  final HybridBridge _bridge;
  final HybridGenerate _generateHybrid;
  final CloudGenerate _generateCloud;
  final InferencePreference Function() _preference;
  final bool Function() _hybridFlag;

  /// True when the hybrid Self_Test failed or the feature was demoted at runtime (Requirement 32.10, 32.11).
  final bool Function() _selfTestFailed;

  /// Told when an on-device answer was unusable or the device failed, and when it worked (runtime demotion).
  final void Function()? onDeviceFailure;
  final void Function()? onDeviceSuccess;

  /// Runs the hybrid probe and Self_Test the first time a call may use the bridge (Requirement 2.11).
  final Future<void> Function()? _ensureHybrid;

  InferenceRouter({
    required HybridBridge bridge,
    required HybridGenerate generateHybrid,
    required CloudGenerate generateCloud,
    required InferencePreference Function() preference,
    required bool Function() hybridFlag,
    bool Function()? selfTestFailed,
    this.onDeviceFailure,
    this.onDeviceSuccess,
    Future<void> Function()? ensureHybrid,
  }) : _bridge = bridge,
       _ensureHybrid = ensureHybrid,
       _generateHybrid = generateHybrid,
       _generateCloud = generateCloud,
       _preference = preference,
       _hybridFlag = hybridFlag,
       _selfTestFailed = selfTestFailed ?? (() => false);

  InferencePlan _plan(InferenceTask task, {required bool checkPassed}) => selectInferencePlan(
    task: task,
    bridgeAvailable: _bridge.available,
    preference: _preference(),
    hybridFlag: _hybridFlag(),
    selfTestFailed: _selfTestFailed(),
    checkPassed: checkPassed,
    status: _bridge.status,
  );

  /// Credit-check failures that a free on-device answer can stand in for.
  static bool _deviceCanStandIn(AppError e) =>
      e is InsufficientCredits || e is DailyCapReached || e is NetworkUnavailable;

  AiRequest _request(InferenceJob job, [HybridCancelToken? cancel]) => AiRequest(
    role: job.task.role,
    turns: [
      PromptTurn.user([TextPart(job.prompt), ?job.image]),
    ],
    systemInstruction: job.systemInstruction,
    workspaceId: job.workspaceId,
    actorId: job.actorId,
    sessionId: job.sessionId,
    reason: job.task.reason,
    flag: job.task.flag,
    responseSchema: job.responseSchema,
    cancel: cancel,
  );

  HybridRequest _hybrid(InferenceJob job, HybridMode mode, ModelEntry? cloud) => HybridRequest(
    prompt: hybridPrompt(job.prompt, systemInstruction: job.systemInstruction, responseSchema: job.responseSchema),
    image: job.image == null ? null : HybridImage(job.image!.bytes, job.image!.mimeType),
    mode: mode,
    cloudModel: cloud?.modelId,
    maxOutputTokens: cloud?.maxOutputTokens,
    // timeout: Duration(milliseconds: cloud == null || cloud.timeoutMs <= 0 ? 30000 : cloud.timeoutMs),
  );

  Future<InferenceResult> run(InferenceJob job, {CostConfirmation? confirm, HybridCancelToken? cancel}) async {
    if (job.task == InferenceTask.cloudSpeech) {
      throw ArgumentError('Cloud speech runs through CloudSpeech, not the router.');
    }
    if (_bridge.available && !job.task.partOfTutorTurn) await _ensureHybrid?.call();
    // An image the on-device model cannot read (Apple devices, or no ready model) goes to the cloud (design A7).
    final plan = job.image != null && !_bridge.capabilities.supportsImage
        ? const CloudClientPlan()
        : _plan(job.task, checkPassed: true);
    if (plan is CloudClientPlan) return _result(await _generateCloud(_request(job, cancel), confirm: confirm));
    final mode = (plan as BridgePlan).mode;
    final outcome = await _generateHybrid(
      _request(job),
      (cloud) => _bridge.generate(_hybrid(job, mode, cloud), cancel: cancel),
      confirm: confirm,
    );
    if (outcome is AiFailure && _deviceCanStandIn(outcome.error)) {
      // No credits, a daily cap or offline: a ready on-device model answers for free.
      if (_plan(job.task, checkPassed: false) case BridgePlan(mode: HybridMode.onlyOnDevice)) {
        return _onDeviceOnly(job, cancel, fallback: outcome);
      }
    }
    if (outcome is AiSuccess && outcome.response.onDevice) {
      if (_usable(job, outcome.response.text)) {
        onDeviceSuccess?.call();
        return _result(outcome);
      }
      // An unusable on-device answer is asked again in the cloud, billed.
      onDeviceFailure?.call();
      return _result(
        await _generateHybrid(
          _request(job),
          (cloud) => _bridge.generate(_hybrid(job, HybridMode.onlyInCloud, cloud), cancel: cancel),
          confirm: confirm,
        ),
      );
    }
    return _result(outcome);
  }

  Future<InferenceResult> _onDeviceOnly(
    InferenceJob job,
    HybridCancelToken? cancel, {
    required AiFailure fallback,
  }) async {
    try {
      final answer = await _bridge.generate(_hybrid(job, HybridMode.onlyOnDevice, null), cancel: cancel);
      if (answer.source == InferenceSource.onDevice && _usable(job, answer.text)) {
        onDeviceSuccess?.call();
        return InferenceDone(text: answer.text, producedBy: ProducedBy.onDevice);
      }
    } on HybridException catch (e) {
      if (e.code == kHybridCancelled) rethrow;
    }
    onDeviceFailure?.call();
    return _result(fallback);
  }

  bool _usable(InferenceJob job, String text) {
    if (text.trim().isEmpty) return false;
    if (job.responseSchema != null) {
      try {
        if (jsonDecode(HybridCodec.jsonObjectText(text)) is! Map) return false;
      } on FormatException {
        return false;
      }
    }
    return job.accept?.call(text) ?? true;
  }

  static InferenceResult _result(AiOutcome outcome) => switch (outcome) {
    AiSuccess(:final response, :final settlement) =>
      response.onDevice
          ? InferenceDone(text: response.text, producedBy: ProducedBy.onDevice)
          : InferenceDone(
              text: response.text,
              producedBy: ProducedBy.cloud,
              modelId: response.modelId,
              settlement: settlement,
            ),
    AiFailure(:final error, :final requiredMicro, :final availableMicro) => InferenceFailed(
      error,
      requiredMicro: requiredMicro,
      availableMicro: availableMicro,
    ),
    AiDeclined() => const InferenceDeclined(),
  };
}
