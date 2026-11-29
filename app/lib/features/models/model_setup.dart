import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_manifest.dart' show kPhononModelId;
import 'package:dwino_ai/core/search/text_embedder.dart' show kEmbeddingModelFileId;
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/models/model_setup_flow.dart';
import 'package:dwino_ai/features/models/on_device_model_card.dart';
import 'package:dwino_ai/features/models/speech_helpers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The plain-language name of an optional file; an unknown id shows as it is.
String optionalFileName(Translations$models$en t, String id) => switch (id) {
  kPhononModelId => t.localVoiceName,
  kEmbeddingModelFileId => t.embeddingName,
  _ => id,
};

String optionalFileDescription(Translations$models$en t, String id, String size) => switch (id) {
  kPhononModelId => t.localVoiceOption(size: size),
  kEmbeddingModelFileId => t.embeddingOption(size: size),
  _ => size,
};

/// Opens the setup sheet with one [DownloadCard] per file (Requirement 30.3). A tap outside never closes it, and the
/// close button and the back gesture are off while a download or the compatibility check runs. [checkVoice] starts
/// the voice check at once (models stored earlier whose pass is not stored). With [closeWhenReady] the sheet closes
/// by itself once the models are ready, which lets a screen continue (opening a session).
Future<void> showModelSetup(BuildContext context, {bool checkVoice = false, bool closeWhenReady = false}) async {
  final canClose = ValueNotifier(true);
  try {
    await AdaptiveSheet.show<void>(
      context: context,
      title: context.tr.models.setupTitle,
      isDismissible: false,
      canClose: canClose,
      builder: (_) =>
          ModelSetupContent(closeLock: canClose, checkVoiceOnOpen: checkVoice, closeWhenReady: closeWhenReady),
    );
  } finally {
    canClose.dispose();
  }
}

/// Banner for the session screen while voice cannot start yet: the Model_Pack is missing, or its models are stored
/// but have no passed check (for example after an app update). Drawing keeps working (Requirement 30.7).
class ModelSetupPrompt extends ConsumerWidget {
  const ModelSetupPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.models;
    if (!ref.watch(modelPackReadyProvider)) {
      return StatusBanner(
        message: t.setupPrompt,
        actionLabel: t.setupAction,
        onAction: () => unawaited(showModelSetup(context)),
      );
    }
    if (!ref.watch(voiceCheckNeededProvider)) return const SizedBox.shrink();
    return StatusBanner(
      message: t.checkNeededPrompt,
      actionLabel: t.checkAction,
      onAction: () => unawaited(showModelSetup(context, checkVoice: true)),
    );
  }
}

/// The setup: file cards, the optional files, the download, then the compatibility check and its result. Shown in
/// the setup sheet and inline in Settings. [closeLock] (the sheet only) is false while the sheet must stay open, and
/// the sheet then shows Close and Retry actions of its own.
class ModelSetupContent extends ConsumerStatefulWidget {
  final ValueNotifier<bool>? closeLock;
  final bool checkVoiceOnOpen;

  /// Closes the sheet when the models are ready (the sheet only).
  final bool closeWhenReady;

  /// Whether the optional on-device language model is listed here (Settings shows it in its own section).
  final bool showOnDeviceModel;
  const ModelSetupContent({
    super.key,
    this.closeLock,
    this.checkVoiceOnOpen = false,
    this.closeWhenReady = false,
    this.showOnDeviceModel = true,
  });

  @override
  ConsumerState<ModelSetupContent> createState() => _ModelSetupContentState();
}

class _ModelSetupContentState extends ConsumerState<ModelSetupContent> {
  Preflight? _blocked;
  bool _closing = false;

  /// Optional files the Student ticked. They start unselected and are never downloaded without a tick
  /// (Requirement 30.12).
  final Set<String> _optional = {};

  bool get _inSheet => widget.closeLock != null;

  /// The sheet that gates a session ran the preparation (downloads, checks) once; only then may it close by itself.
  bool _prepared = false;

  @override
  void initState() {
    super.initState();
    if (widget.checkVoiceOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(ref.read(modelSetupFlowProvider.notifier).checkVoice());
      });
    }
    if (widget.closeWhenReady) {
      // Does what the start-up run has not finished yet, or shows its progress when it is still running.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await ref.read(modelSetupFlowProvider.notifier).prepareVoiceModels();
        if (mounted) setState(() => _prepared = true);
      });
    }
  }

  Future<void> _start({bool confirmedMetered = false}) async {
    final result = await ref
        .read(modelSetupFlowProvider.notifier)
        .download(optional: {..._optional}, confirmedMetered: confirmedMetered);
    if (!mounted) return;
    setState(() => _blocked = result);
    if (result is PreflightConfirmMetered) await _confirmMetered(result);
  }

  Future<void> _confirmMetered(PreflightConfirmMetered result) async {
    final t = context.tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: DialogTitle(t.models.meteredTitle),
        content: Text(t.models.meteredMessage(size: formatBytes(result.downloadBytes))),
        actions: [
          TextAction(label: t.common.cancel, onPressed: () => Navigator.pop(ctx, false)),
          TextAction(label: t.models.meteredConfirm, onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok == true) await _start(confirmedMetered: true);
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final t = context.tr.models;
    final states = ref.watch(modelPackStateProvider);
    final all = ref.watch(modelPackSpecsProvider);
    final flow = ref.watch(modelSetupFlowProvider);
    final check = ref.watch(setupCheckResultProvider);
    final checkNeeded = ref.watch(voiceCheckNeededProvider);
    final specs = all.where((s) => s.required).toList();
    // The two voice models show as one item.
    final helpers = specs.where((s) => kSpeechHelperIds.contains(s.id)).toList();
    final others = specs.where((s) => !kSpeechHelperIds.contains(s.id)).toList();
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
    final downloading = states.values.any(
      (s) => s.status == FileStatus.downloading || s.status == FileStatus.verifying,
    );
    final busy = downloading || flow.running || check == SetupCheckResult.checking;
    final lock = widget.closeLock;
    if (lock != null && lock.value == busy) {
      // After the frame: a listenable must not change while widgets build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) lock.value = !busy;
      });
    }
    if (widget.closeWhenReady &&
        _prepared &&
        specs.every((s) => states[s.id]?.status == FileStatus.ready) &&
        !busy &&
        !checkNeeded) {
      if (check == SetupCheckResult.passed || check == SetupCheckResult.none) {
        // After the frame: a route must not pop while widgets build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_closing) {
            _closing = true;
            Navigator.of(context).pop();
          }
        });
      }
    }
    final totalBytes = pending.fold<int>(0, (sum, s) => sum + s.sizeBytes);
    final blocked = _blocked;
    final notPersistent = ref.watch(modelStorePersistentProvider).value == false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.setupMessage),
        const SizedBox(height: DwinoSpacing.lg),
        if (helpers.isNotEmpty) ...[
          _FileCard(
            name: t.speechHelpersName,
            description: t.speechHelpersDescription,
            sizeBytes: helpers.fold<int>(0, (sum, s) => sum + s.sizeBytes),
            state: combineFileStates(helpers, states),
            onRetry: () => _start(),
            onCancel: () => ref.read(modelPackStateProvider.notifier).cancel(),
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        for (final spec in others) ...[
          _FileCard(
            name: spec.id,
            sizeBytes: spec.sizeBytes,
            state: states[spec.id],
            onRetry: () => _start(),
            onCancel: () => ref.read(modelPackStateProvider.notifier).cancel(),
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (optional.isNotEmpty || widget.showOnDeviceModel) ...[
          Text(t.optionalTitle, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: DwinoSpacing.sm),
          // The built-in language model comes first, before the voice and search downloads.
          if (widget.showOnDeviceModel) ...[const OnDeviceModelCard(), const SizedBox(height: DwinoSpacing.md)],
          for (final spec in optional) ...[
            if (downloading && states[spec.id]?.status == FileStatus.downloading)
              _FileCard(
                name: optionalFileName(t, spec.id),
                sizeBytes: spec.sizeBytes,
                state: states[spec.id],
                onRetry: () => _start(),
                onCancel: () => ref.read(modelPackStateProvider.notifier).cancel(),
              )
            else
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(optionalFileName(t, spec.id)),
                subtitle: Text(optionalFileDescription(t, spec.id, formatBytes(spec.sizeBytes))),
                value: _optional.contains(spec.id),
                onChanged: busy
                    ? null
                    : (v) => setState(() => v == true ? _optional.add(spec.id) : _optional.remove(spec.id)),
              ),
          ],
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (blocked is PreflightInsufficientSpace) ...[
          StatusBanner(
            kind: StatusKind.danger,
            message: t.insufficientSpace(size: formatBytes(blocked.requiredBytes)),
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (notPersistent) ...[
          StatusBanner(kind: StatusKind.warning, message: t.notPersistent),
          const SizedBox(height: DwinoSpacing.md),
        ],
        ..._footer(
          context,
          check: check,
          busy: busy,
          pending: pending.isNotEmpty,
          totalBytes: totalBytes,
          checkNeeded: checkNeeded,
        ),
      ],
    );
  }

  List<Widget> _footer(
    BuildContext context, {
    required SetupCheckResult check,
    required bool busy,
    required bool pending,
    required int totalBytes,
    required bool checkNeeded,
  }) {
    final t = context.tr;
    final flow = ref.read(modelSetupFlowProvider.notifier);
    if (check == SetupCheckResult.checking) return [const _CheckingPanel()];
    if (pending) {
      return [
        PrimaryButton(
          label: '${t.models.download} · ${formatBytes(totalBytes)}',
          onPressed: busy ? null : () => _start(),
          loading: busy,
        ),
      ];
    }
    if (check == SetupCheckResult.failed) {
      return [
        _CheckFailures(features: ref.watch(setupFailedFeaturesProvider)),
        const SizedBox(height: DwinoSpacing.md),
        _Actions(
          inSheet: _inSheet,
          onClose: _close,
          primary: PrimaryButton(label: t.common.retry, onPressed: () => unawaited(flow.retryFailed())),
        ),
      ];
    }
    if (checkNeeded) {
      return [
        Text(t.models.checkNeeded),
        const SizedBox(height: DwinoSpacing.md),
        _Actions(
          inSheet: _inSheet,
          onClose: _close,
          primary: PrimaryButton(label: t.models.checkAction, onPressed: () => unawaited(flow.checkVoice())),
        ),
      ];
    }
    return [
      StatusBanner(kind: StatusKind.success, message: t.models.checkPassed),
      if (_inSheet) ...[
        const SizedBox(height: DwinoSpacing.md),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(label: t.common.close, onPressed: _close),
        ),
      ],
    ];
  }
}

/// Close (in the sheet only) next to the [primary] action, at the end of the row.
class _Actions extends StatelessWidget {
  final bool inSheet;
  final VoidCallback onClose;
  final Widget primary;
  const _Actions({required this.inSheet, required this.onClose, required this.primary});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.end,
    spacing: DwinoSpacing.sm,
    runSpacing: DwinoSpacing.sm,
    children: [
      if (inSheet) SecondaryButton(label: context.tr.common.close, onPressed: onClose),
      primary,
    ],
  );
}

class _CheckingPanel extends StatelessWidget {
  const _CheckingPanel();

  @override
  Widget build(BuildContext context) {
    final t = context.tr.models;
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      label: t.checkingTitle,
      child: ExcludeSemantics(
        child: Row(
          children: [
            const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: DwinoSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.checkingTitle, style: theme.textTheme.titleSmall),
                  const SizedBox(height: DwinoSpacing.xs),
                  Text(t.checkingMessage, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What did not pass, one line per feature, in plain language.
class _CheckFailures extends ConsumerWidget {
  final List<Feature> features;
  const _CheckFailures({required this.features});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr;
    final capability = ref.watch(capabilityControllerProvider);
    String line(Feature f) {
      final inconclusive = capability.resolution(f).state == FeatureState.inconclusive;
      return switch (f) {
        Feature.vad => inconclusive ? t.models.checkVadInconclusive : t.capability.fallbackVad,
        Feature.turnDetector => inconclusive ? t.models.checkTurnInconclusive : t.capability.fallbackTurnDetector,
        Feature.localTts => inconclusive ? t.capability.localTtsCouldNotVerify : t.capability.fallbackLocalTts,
        Feature.retrieval => inconclusive ? t.search.couldNotVerify : t.settings.searchUnavailable,
        _ => t.capability.couldNotVerify,
      };
    }

    return StatusBanner(
      kind: StatusKind.warning,
      message: [t.models.checkFailedTitle, for (final f in features) line(f)].join('\n'),
    );
  }
}

class _FileCard extends StatelessWidget {
  final String name;
  final String? description;
  final int sizeBytes;
  final FileState? state;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  const _FileCard({
    required this.name,
    this.description,
    required this.sizeBytes,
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
      name: name,
      description: description,
      status: status,
      progress: s?.fraction,
      sizeLabel: status == DownloadStatus.downloading
          ? t.sizeOfTotal(received: formatBytes(s!.received), total: formatBytes(sizeBytes))
          : formatBytes(sizeBytes),
      speedLabel: speed == null ? null : t.speed(speed: formatBytes(speed)),
      remainingLabel: remaining == null ? null : t.remaining(time: formatRemaining(remaining)),
      onCancel: onCancel,
      onRetry: onRetry,
    );
  }
}
