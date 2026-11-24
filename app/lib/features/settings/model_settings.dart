// Voice and downloads: the required voice files, the optional on-device voice (Local_TTS) and the optional semantic
// search model, each downloaded only by an explicit action (Requirements 30, 29.3, 33.10, design A9).
import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/features/models/embedding_model_card.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:dwino_ai/features/models/native_app_hint.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ModelSettings extends ConsumerWidget {
  const ModelSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.settings;
    final theme = Theme.of(context);
    final prefs = ref.watch(devicePreferencesControllerProvider);
    final controller = ref.read(devicePreferencesControllerProvider.notifier);
    final status = ref.watch(semanticSearchStatusProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.voiceFilesTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.md),
        const ModelSetupContent(),
        const SizedBox(height: DwinoSpacing.xxl),
        Text(t.localVoiceTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.sm),
        Text(t.localVoiceDescription, style: theme.textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.md),
        SectionCard(
          child: SwitchListTile(
            title: Text(t.localVoiceToggle),
            value: prefs.localVoice,
            onChanged: (v) => unawaited(controller.setLocalVoice(v)),
          ),
        ),
        const SizedBox(height: DwinoSpacing.md),
        const _LocalVoiceFile(),
        const SizedBox(height: DwinoSpacing.xxl),
        Text(t.searchTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.sm),
        Text(t.searchDescription(size: formatBytes(kSemanticSearchModelBytes)), style: theme.textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.md),
        const NativeAppHint(),
        if (status != SemanticStatus.nativeAppRecommended && status != SemanticStatus.unavailable) ...[
          SectionCard(
            child: SwitchListTile(
              title: Text(t.searchToggle),
              value: prefs.semanticSearch,
              onChanged: (v) {
                if (v && status == SemanticStatus.modelMissing) {
                  unawaited(startEmbeddingDownload(context, ref));
                } else {
                  unawaited(controller.setSemanticSearch(v));
                }
              },
            ),
          ),
          const SizedBox(height: DwinoSpacing.md),
          const EmbeddingModelCard(),
          if (status == SemanticStatus.verifying) ...[
            const SizedBox(height: DwinoSpacing.sm),
            Text(t.searchVerifying, style: theme.textTheme.bodySmall),
          ],
        ],
        if (status == SemanticStatus.unavailable) Text(t.searchUnavailable, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// The Local_TTS voice pack: a download card, then a Self_Test once it is stored.
class _LocalVoiceFile extends ConsumerWidget {
  const _LocalVoiceFile();

  Future<void> _download(WidgetRef ref) =>
      ref.read(modelPackStateProvider.notifier).start(confirmedMetered: true, where: (s) => s.id == kPhononFileId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr;
    final spec = ref.watch(modelPackSpecsProvider).where((s) => s.id == kPhononFileId).firstOrNull;
    if (spec == null) return const SizedBox.shrink();
    final state = ref.watch(modelPackStateProvider)[spec.id];
    // Local_TTS stays unverified until its Self_Test runs on the stored voice (Requirement 32.8).
    ref.listen(modelPackStateProvider.select((m) => m[kPhononFileId]?.status), (before, now) {
      if (now == FileStatus.ready && before != FileStatus.ready) {
        final capability = ref.read(capabilityControllerProvider.notifier);
        unawaited(capability.ensure(Feature.localTts).then((_) => capability.retestUnverified()));
      }
    });
    final usable = ref.watch(featureUsableProvider(Feature.localTts));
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
          onRetry: () => unawaited(_download(ref)),
        ),
        if (status == DownloadStatus.idle) ...[
          const SizedBox(height: DwinoSpacing.sm),
          SecondaryButton(label: t.settings.localVoiceDownload, onPressed: () => unawaited(_download(ref))),
        ],
        if (status == DownloadStatus.ready && !usable) ...[
          const SizedBox(height: DwinoSpacing.sm),
          const FeatureUnavailableNotice(feature: Feature.localTts, reason: FeatureState.unavailable),
        ],
      ],
    );
  }
}
