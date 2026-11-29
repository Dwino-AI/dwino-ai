// The on-device voice (Local_TTS): its download card and the check of the stored voice. Used by Settings and by the
// recommendation shown in a session.
import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_state.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/core/capability/model_feature_status.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The one status of Local_TTS: support, then install, then the Self_Test of the stored voice.
ModelFeatureStatus _localTtsStatus(CapabilityState capability, bool installed) {
  final outcome = capability.outcomes[Feature.localTts];
  final resolution = capability.resolution(Feature.localTts).state;
  final probed = capability.probed.contains(Feature.localTts);
  final SupportVerdict support = probed && resolution == FeatureState.unavailable && outcome == null
      ? const SupportVerdict.unsupported(ModelFeatureReason.noEngine)
      : SupportVerdict.supported;
  final CheckVerdict check;
  if (!installed) {
    check = CheckVerdict.none;
  } else if (outcome != null && outcome.result != SelfTestResult.skipped) {
    check = switch (outcome.result) {
      SelfTestResult.passed => CheckVerdict.passed,
      SelfTestResult.failed => CheckVerdict.failed(outcome.code),
      SelfTestResult.error => CheckVerdict.error(outcome.code),
      SelfTestResult.timedOut => CheckVerdict.timedOut,
      SelfTestResult.skipped => CheckVerdict.none,
    };
  } else if (capability.checking.contains(Feature.localTts)) {
    check = CheckVerdict.running;
  } else if (resolution == FeatureState.inconclusive) {
    check = CheckVerdict.error(ModelFeatureReason.error);
  } else if (resolution == FeatureState.available) {
    check = CheckVerdict.passed;
  } else {
    check = CheckVerdict.none;
  }
  return decideModelFeatureStatus(support, installed ? InstallVerdict.installed : InstallVerdict.missing, check);
}

/// Downloads the Local_TTS voice pack. The Self_Test runs once the file is stored (see [LocalVoiceCard]). Only an
/// explicit user action calls this.
Future<Preflight> startLocalVoiceDownload(WidgetRef ref) {
  ref.read(capabilityControllerProvider.notifier).watchModelDownloads();
  return ref.read(modelPackStateProvider.notifier).start(confirmedMetered: true, where: (s) => s.id == kPhononFileId);
}

/// The Local_TTS voice pack: a download card, then a Self_Test once it is stored.
class LocalVoiceCard extends ConsumerStatefulWidget {
  /// Whether the card has its own Download button. A screen with its own primary action hides it.
  final bool showDownloadButton;
  const LocalVoiceCard({super.key, this.showDownloadButton = true});

  @override
  ConsumerState<LocalVoiceCard> createState() => _LocalVoiceCardState();
}

class _LocalVoiceCardState extends ConsumerState<LocalVoiceCard> {
  @override
  void initState() {
    super.initState();
    // The check also runs when the voice was stored in an earlier run.
    if (ref.read(modelPackStateProvider)[kPhononFileId]?.status == FileStatus.ready) _check();
  }

  void _check() {
    final capability = ref.read(capabilityControllerProvider.notifier);
    unawaited(
      Future<void>.microtask(() => capability.ensure(Feature.localTts).then((_) => capability.retestUnverified())),
    );
  }

  Future<void> _download() => startLocalVoiceDownload(ref);

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final spec = ref.watch(modelPackSpecsProvider).where((s) => s.id == kPhononFileId).firstOrNull;
    if (spec == null) return const SizedBox.shrink();
    final state = ref.watch(modelPackStateProvider)[spec.id];
    // Local_TTS stays unverified until its Self_Test runs on the stored voice (Requirement 32.8).
    ref.listen(modelPackStateProvider.select((m) => m[kPhononFileId]?.status), (before, now) {
      if (now == FileStatus.ready && before != FileStatus.ready) _check();
    });
    final capability = ref.watch(capabilityControllerProvider);
    final installed = state?.status == FileStatus.ready;
    final featureStatus = _localTtsStatus(capability, installed);
    final status = switch (state?.status) {
      FileStatus.downloading => DownloadStatus.downloading,
      FileStatus.verifying => DownloadStatus.verifying,
      FileStatus.ready => DownloadStatus.ready,
      FileStatus.failed || FileStatus.corrupt => DownloadStatus.failed,
      _ => DownloadStatus.idle,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DownloadCard(
          name: t.settings.localVoiceTitle,
          status: status,
          progress: state?.fraction,
          sizeLabel: formatBytes(spec.sizeBytes),
          onCancel: () => unawaited(ref.read(modelPackStateProvider.notifier).cancel()),
          onRetry: () => unawaited(_download()),
        ),
        if (status == DownloadStatus.idle && widget.showDownloadButton) ...[
          const SizedBox(height: DwinoSpacing.sm),
          SecondaryButton(label: t.settings.localVoiceDownload, onPressed: () => unawaited(_download())),
        ],
        if (installed && featureStatus.stage == ModelFeatureStage.verifyingModel) ...[
          const SizedBox(height: DwinoSpacing.sm),
          Text(t.capability.localTtsChecking, style: Theme.of(context).textTheme.bodySmall),
        ],
        if (installed && featureStatus.stage == ModelFeatureStage.failed ||
            installed && featureStatus.stage == ModelFeatureStage.notSupported) ...[
          const SizedBox(height: DwinoSpacing.sm),
          const FeatureUnavailableNotice(feature: Feature.localTts, reason: FeatureState.unavailable),
        ],
        if (installed && featureStatus.stage == ModelFeatureStage.couldNotVerify) ...[
          const SizedBox(height: DwinoSpacing.sm),
          const FeatureUnavailableNotice(feature: Feature.localTts, reason: FeatureState.inconclusive),
        ],
      ],
    );
  }
}
