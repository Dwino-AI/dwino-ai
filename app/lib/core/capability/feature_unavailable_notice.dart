import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether [state] is one a [FeatureUnavailableNotice] explains: a failed probe or Self_Test, a runtime demotion, or a
/// probe that could not finish.
bool needsFeatureNotice(FeatureState state) =>
    state == FeatureState.unavailable || state == FeatureState.demoted || state == FeatureState.inconclusive;

/// The message of a feature that is not usable, with a Retry that runs its probes and Self_Test again (Requirements
/// 2.12, 2.16). Only for the video encoder, hybrid inference and Local_TTS. The microphone, the WebGPU keyword
/// fallback and baseline APIs have their own handling, and none of them shows the unsupported-browser screen.
class FeatureUnavailableNotice extends ConsumerWidget {
  final Feature feature;

  /// Why the feature is not usable. `inconclusive` says the check could not finish, not that the feature failed.
  final FeatureState reason;

  const FeatureUnavailableNotice({super.key, required this.feature, required this.reason})
    : assert(
        feature == Feature.videoEncoder || feature == Feature.hybrid || feature == Feature.localTts,
        'FeatureUnavailableNotice is only for the video encoder, hybrid inference and Local_TTS',
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.capability;
    final inconclusive = reason == FeatureState.inconclusive;
    final message = switch (feature) {
      Feature.videoEncoder => inconclusive ? t.videoEncoderInconclusive : t.fallbackVideoEncoder,
      Feature.hybrid => inconclusive ? t.hybridInconclusive : t.fallbackHybrid,
      _ => t.fallbackLocalTts,
    };
    return StatusBanner(
      kind: inconclusive ? StatusKind.info : StatusKind.warning,
      message: message,
      actionLabel: t.retry,
      onAction: () => unawaited(ref.read(capabilityControllerProvider.notifier).retry(feature)),
    );
  }
}
