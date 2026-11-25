import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether [state] is one a [FeatureUnavailableNotice] explains: a failed probe or Self_Test, a runtime demotion, or a
/// probe that could not finish.
bool needsFeatureNotice(FeatureState state) =>
    state == FeatureState.unavailable || state == FeatureState.demoted || state == FeatureState.inconclusive;

/// The message of a feature that is not usable, with a Retry that runs its probes and Self_Test again (Requirements
/// 2.12, 2.16). Only for the video encoder, hybrid inference, Local_TTS and the VAD. The microphone, the WebGPU keyword
/// fallback and baseline APIs have their own handling, and none of them shows the unsupported-browser screen.
/// The text follows the real state: `checking` while a check runs, `inconclusive` when it could not finish.
class FeatureUnavailableNotice extends ConsumerWidget {
  final Feature feature;

  /// Why the feature is not usable, from the resolution of the feature. `inconclusive` says the check could not
  /// finish, not that the feature failed.
  final FeatureState reason;

  const FeatureUnavailableNotice({super.key, required this.feature, required this.reason})
    : assert(
        feature == Feature.videoEncoder ||
            feature == Feature.hybrid ||
            feature == Feature.localTts ||
            feature == Feature.vad,
        'FeatureUnavailableNotice is only for the video encoder, hybrid inference, Local_TTS and the VAD',
      );

  Future<void> _retry(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(capabilityControllerProvider.notifier);
    await controller.retry(feature);
    if (!context.mounted) return;
    final t = context.tr.capability;
    final state = ref.read(capabilityControllerProvider);
    final code = state.reports[feature]?.reasonCode ?? '';
    final usable = !needsFeatureNotice(state.resolution(feature).state);
    if (usable && code.isEmpty) {
      Toast.show(context, t.retryNowReady, kind: StatusKind.success);
    } else {
      Toast.show(context, t.retryResult(reason: _reasonText(context, code)), kind: StatusKind.warning);
    }
  }

  static String _reasonText(BuildContext context, String code) {
    final t = context.tr.capability.reason;
    return switch (code) {
      'failed' => t.failed,
      'error' => t.error,
      'timedOut' => t.timedOut,
      'skipped' => t.skipped,
      _ => t.unavailable,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.capability;
    final busy = ref.watch(capabilityControllerProvider.select((s) => s.checking.contains(feature)));
    final inconclusive = reason == FeatureState.inconclusive;
    final message = switch (feature) {
      Feature.videoEncoder => inconclusive ? t.videoEncoderInconclusive : t.fallbackVideoEncoder,
      Feature.hybrid => inconclusive ? t.hybridInconclusive : t.fallbackHybrid,
      Feature.vad =>
        busy
            ? t.vadChecking
            : inconclusive
            ? t.vadInconclusive
            : t.fallbackVad,
      _ =>
        busy
            ? t.localTtsChecking
            : inconclusive
            ? t.localTtsCouldNotVerify
            : t.fallbackLocalTts,
    };
    return StatusBanner(
      kind: inconclusive || busy ? StatusKind.info : StatusKind.warning,
      message: message,
      actionLabel: t.retry,
      actionBusy: busy,
      onAction: () => unawaited(_retry(context, ref)),
    );
  }
}
