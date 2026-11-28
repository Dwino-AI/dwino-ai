// The optional semantic search model (design A9, Requirements 30.12, 33.13): a download card and the action that
// starts it, shared by the search screen and the settings. Nothing downloads without the Student's tap.
import 'dart:async';

import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Starts the download of the embedding model and turns semantic search on (the download is the opt-in). Asks
/// before a download on mobile data and says when the storage is too small.
Future<void> startEmbeddingDownload(BuildContext context, WidgetRef ref) async {
  final t = context.tr;
  final notifier = ref.read(modelPackStateProvider.notifier);
  ref.read(capabilityControllerProvider.notifier).watchModelDownloads();
  bool only(ModelSpec s) => s.id == kEmbeddingModelFileId;
  Preflight result = await notifier.start(where: only);
  if (!context.mounted) return;
  final first = result;
  if (first is PreflightConfirmMetered) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: BoxConstraints(maxWidth: 560),
        title: DialogTitle(t.models.meteredTitle),
        content: Text(
          t.models.meteredMessage(size: formatBytes(first.downloadBytes)),
        ),
        actions: [
          TextAction(
            label: t.common.cancel,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          TextAction(
            label: t.models.meteredConfirm,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    result = await notifier.start(confirmedMetered: true, where: only);
    if (!context.mounted) return;
  }
  switch (result) {
    case PreflightInsufficientSpace(:final requiredBytes):
      Toast.show(
        context,
        t.models.insufficientSpace(size: formatBytes(requiredBytes)),
        kind: StatusKind.danger,
      );
    case PreflightOk() || PreflightNothingToDo():
      await ref
          .read(devicePreferencesControllerProvider.notifier)
          .setSemanticSearch(true);
    default:
  }
}

/// Download card of the embedding model with its size, a download action while it is missing, cancel and retry.
class EmbeddingModelCard extends ConsumerWidget {
  const EmbeddingModelCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr;
    final spec = ref
        .watch(modelPackSpecsProvider)
        .where((s) => s.id == kEmbeddingModelFileId)
        .firstOrNull;
    if (spec == null) return const SizedBox.shrink();
    final state = ref.watch(modelPackStateProvider)[spec.id];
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
          name: t.models.embeddingName,
          status: status,
          progress: state?.fraction,
          sizeLabel: status == DownloadStatus.downloading
              ? t.models.sizeOfTotal(
                  received: formatBytes(state!.received),
                  total: formatBytes(spec.sizeBytes),
                )
              : formatBytes(spec.sizeBytes),
          onCancel: () =>
              unawaited(ref.read(modelPackStateProvider.notifier).cancel()),
          onRetry: () => unawaited(startEmbeddingDownload(context, ref)),
        ),
        if (status == DownloadStatus.idle) ...[
          const SizedBox(height: DwinoSpacing.sm),
          SecondaryButton(
            label: '${t.models.download} · ${formatBytes(spec.sizeBytes)}',
            onPressed: () => unawaited(startEmbeddingDownload(context, ref)),
          ),
        ],
      ],
    );
  }
}
