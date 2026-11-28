import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_manifest.dart' show kPhononModelId;
import 'package:dwino_ai/core/search/text_embedder.dart'
    show kEmbeddingModelFileId;
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The plain-language name of an optional file; an unknown id shows as it is.
String optionalFileName(Translations$models$en t, String id) => switch (id) {
  kPhononModelId => t.localVoiceName,
  kEmbeddingModelFileId => t.embeddingName,
  _ => id,
};

String optionalFileDescription(
  Translations$models$en t,
  String id,
  String size,
) => switch (id) {
  kPhononModelId => t.localVoiceOption(size: size),
  kEmbeddingModelFileId => t.embeddingOption(size: size),
  _ => size,
};

/// Opens the setup sheet with one [DownloadCard] per file (Requirement 30.3).
Future<void> showModelSetup(BuildContext context) => AdaptiveSheet.show<void>(
  context: context,
  title: context.tr.models.setupTitle,
  builder: (_) => const ModelSetupContent(),
);

/// Banner for the session screen while the Model_Pack is missing. Drawing keeps working (Requirement 30.7).
class ModelSetupPrompt extends ConsumerWidget {
  const ModelSetupPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(modelPackReadyProvider)) return const SizedBox.shrink();
    final t = context.tr.models;
    return StatusBanner(
      message: t.setupPrompt,
      actionLabel: t.setupAction,
      onAction: () => showModelSetup(context),
    );
  }
}

class ModelSetupContent extends ConsumerStatefulWidget {
  const ModelSetupContent({super.key});

  @override
  ConsumerState<ModelSetupContent> createState() => _ModelSetupContentState();
}

class _ModelSetupContentState extends ConsumerState<ModelSetupContent> {
  Preflight? _blocked;

  /// Optional files the Student ticked. They start unselected and are never downloaded without a tick
  /// (Requirement 30.12).
  final Set<String> _optional = {};

  Future<void> _start({bool confirmedMetered = false}) async {
    // The voice models are tested as soon as they are verified, so the session does not wait for the test.
    ref.read(capabilityControllerProvider.notifier).watchModelDownloads();
    final result = await ref
        .read(modelPackStateProvider.notifier)
        .start(
          confirmedMetered: confirmedMetered,
          where: (s) => s.required || _optional.contains(s.id),
        );
    if (!mounted) return;
    setState(() => _blocked = result);
    if (result is PreflightConfirmMetered) await _confirmMetered(result);
  }

  Future<void> _confirmMetered(PreflightConfirmMetered result) async {
    final t = context.tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: BoxConstraints(maxWidth: 560),
        title: Text(t.models.meteredTitle),
        content: Text(
          t.models.meteredMessage(size: formatBytes(result.downloadBytes)),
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
    if (ok == true) await _start(confirmedMetered: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.models;
    final states = ref.watch(modelPackStateProvider);
    final all = ref.watch(modelPackSpecsProvider);
    final specs = all.where((s) => s.required).toList();
    // Optional files that are not stored yet, offered as unselected options (Requirement 30.12).
    final optional = [
      for (final s in all)
        if (!s.required && states[s.id]?.status != FileStatus.ready) s,
    ];
    final wanted = [
      ...specs,
      for (final s in optional)
        if (_optional.contains(s.id)) s,
    ];
    final pending = [
      for (final s in wanted)
        if (states[s.id]?.status != FileStatus.ready) s,
    ];
    final busy = states.values.any(
      (s) =>
          s.status == FileStatus.downloading ||
          s.status == FileStatus.verifying,
    );
    final totalBytes = pending.fold<int>(0, (sum, s) => sum + s.sizeBytes);
    final blocked = _blocked;
    final notPersistent =
        ref.watch(modelStorePersistentProvider).value == false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.setupMessage),
        const SizedBox(height: DwinoSpacing.lg),
        for (final spec in specs) ...[
          _FileCard(
            spec: spec,
            state: states[spec.id],
            onRetry: () => _start(),
            onCancel: () => ref.read(modelPackStateProvider.notifier).cancel(),
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (optional.isNotEmpty) ...[
          Text(t.optionalTitle, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: DwinoSpacing.sm),
          for (final spec in optional) ...[
            if (busy && states[spec.id]?.status == FileStatus.downloading)
              _FileCard(
                spec: spec,
                name: optionalFileName(t, spec.id),
                state: states[spec.id],
                onRetry: () => _start(),
                onCancel: () =>
                    ref.read(modelPackStateProvider.notifier).cancel(),
              )
            else
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(optionalFileName(t, spec.id)),
                subtitle: Text(
                  optionalFileDescription(
                    t,
                    spec.id,
                    formatBytes(spec.sizeBytes),
                  ),
                ),
                value: _optional.contains(spec.id),
                onChanged: busy
                    ? null
                    : (v) => setState(
                        () => v == true
                            ? _optional.add(spec.id)
                            : _optional.remove(spec.id),
                      ),
              ),
          ],
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (blocked is PreflightInsufficientSpace) ...[
          StatusBanner(
            kind: StatusKind.danger,
            message: t.insufficientSpace(
              size: formatBytes(blocked.requiredBytes),
            ),
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (notPersistent) ...[
          StatusBanner(kind: StatusKind.warning, message: t.notPersistent),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (pending.isEmpty)
          Text(t.allReady)
        else
          PrimaryButton(
            label: '${t.download} · ${formatBytes(totalBytes)}',
            onPressed: busy ? null : () => _start(),
            loading: busy,
          ),
      ],
    );
  }
}

class _FileCard extends StatelessWidget {
  final ModelSpec spec;
  final String? name;
  final FileState? state;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  const _FileCard({
    required this.spec,
    this.name,
    required this.state,
    required this.onRetry,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.models;
    final s = state;
    final status = switch (s?.status) {
      FileStatus.downloading => DownloadStatus.downloading,
      FileStatus.verifying => DownloadStatus.verifying,
      FileStatus.ready => DownloadStatus.ready,
      FileStatus.failed || FileStatus.corrupt => DownloadStatus.failed,
      _ => DownloadStatus.idle,
    };
    final speed = s?.bytesPerSecond;
    final remaining = s?.remaining;
    return DownloadCard(
      name: name ?? spec.id,
      status: status,
      progress: s?.fraction,
      sizeLabel: status == DownloadStatus.downloading
          ? t.sizeOfTotal(
              received: formatBytes(s!.received),
              total: formatBytes(spec.sizeBytes),
            )
          : formatBytes(spec.sizeBytes),
      speedLabel: speed == null ? null : t.speed(speed: formatBytes(speed)),
      remainingLabel: remaining == null
          ? null
          : t.remaining(time: formatRemaining(remaining)),
      onCancel: onCancel,
      onRetry: onRetry,
    );
  }
}
