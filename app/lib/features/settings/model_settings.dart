// Voice and downloads: the required voice files, the optional on-device voice (Local_TTS) and the optional semantic
// search model, each downloaded only by an explicit action (Requirements 30, 29.3, 33.10, design A9).
import 'dart:async';

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/features/models/embedding_model_card.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:dwino_ai/features/models/on_device_model_card.dart';
import 'package:dwino_ai/features/models/local_voice_card.dart';
import 'package:dwino_ai/features/models/native_app_hint.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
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
        const ModelSetupContent(showOnDeviceModel: false),
        const SizedBox(height: DwinoSpacing.xxl),
        Text(t.onDeviceModelTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.md),
        const OnDeviceModelCard(),
        const SizedBox(height: DwinoSpacing.xxl),
        Text(t.localVoiceTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.sm),
        Text(t.localVoiceDescription, style: theme.textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.md),
        SectionCard(
          spookyIndex: 0,
          child: SwitchListTile(
            title: Text(t.localVoiceToggle),
            value: prefs.localVoice,
            onChanged: (v) => unawaited(controller.setLocalVoice(v)),
          ),
        ),
        const SizedBox(height: DwinoSpacing.md),
        const LocalVoiceCard(),
        const SizedBox(height: DwinoSpacing.xxl),
        Text(t.searchTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: DwinoSpacing.sm),
        Text(t.searchDescription(size: formatBytes(kSemanticSearchModelBytes)), style: theme.textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.md),
        const NativeAppHint(),
        if (status != SemanticStatus.nativeAppRecommended && status != SemanticStatus.unavailable) ...[
          SectionCard(
            spookyIndex: 1,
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
        if (status == SemanticStatus.checking)
          Text(context.tr.search.checking, style: theme.textTheme.bodySmall)
        else if (status == SemanticStatus.couldNotVerify)
          Text(context.tr.search.couldNotVerify, style: theme.textTheme.bodySmall)
        else if (status == SemanticStatus.unavailable)
          Text(t.searchUnavailable, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
