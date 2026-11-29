import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/model_variant_label.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Share of the ring that is filled while [stage] runs: each stage adds a quarter, indexing fills it.
double processingProgress(ProcessingStage stage) =>
    (stage.index + 1) / ProcessingStage.values.length;

/// The persistent bar of Session_Processing (Requirement 55.7, 55.9): the running job with its stage, the number of
/// jobs waiting and Cancel, the last failure with its reason, Retry and Dismiss, and below them the completion notice
/// ("`title` processed with `model`") with one OK action (55.17). It shows nothing while the queue is idle and no
/// notice is pending. The bar lives in the workspace shell, so the full-screen Tutor session route has none. All parts
/// are live regions and their actions are at least 48 dp high. It follows the Standard and spooky
/// styles, like the shared status banner.
class ProcessingStatusBar extends ConsumerWidget {
  const ProcessingStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(sessionProcessingProvider);
    final job = snapshot.current;
    final failure = snapshot.failure;
    final completion = snapshot.completion;
    if (job == null && failure == null && completion == null) {
      return const SizedBox.shrink();
    }
    final controller = ref.read(sessionProcessingProvider.notifier);
    final t = context.tr.processingBar;
    final tv = context.tr.modelVariant;
    // Before the first answer the bar shows the expected variant; after it, the variant that answered.
    final expected = ref.watch(expectedModelVariantProvider);
    String variantText(ProcessingJob j) => tv.label(
      subject: j.produced == null ? tv.expected : tv.model,
      variant: (j.produced ?? expected).isOnDevice ? tv.onDevice : tv.cloud,
    );
    String titleOf(ProcessingJob j) =>
        j.title.trim().isEmpty ? t.untitled : j.title.trim();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DwinoSpacing.sm,
          DwinoSpacing.sm,
          DwinoSpacing.sm,
          0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (job != null)
              _BarFrame(
                accent: _Accent.brand,
                semanticLabel: [
                  t.running(
                    title: titleOf(job),
                    stage: _stageLabel(t, job.stage),
                  ),
                  variantText(job),
                  if (snapshot.waitingCount > 0)
                    t.waiting(count: snapshot.waitingCount),
                ].join('. '),
                leading: SizedBox.square(
                  dimension: 24,
                  child: ExcludeSemantics(
                    child: CircularProgressIndicator(
                      key: const ValueKey('processing-ring'),
                      value: processingProgress(job.stage),
                      strokeWidth: 3,
                      color: context.colors.brand,
                      backgroundColor: context.colors.hairline,
                    ),
                  ),
                ),
                body: _Texts(
                  title: titleOf(job),
                  detail: _stageLabel(t, job.stage),
                  trailing: snapshot.waitingCount > 0
                      ? t.waiting(count: snapshot.waitingCount)
                      : null,
                  variant: job.produced ?? expected,
                  variantSubject: job.produced == null ? tv.expected : tv.model,
                ),
                actions: [
                  _BarAction(
                    label: t.cancel,
                    onPressed: () => controller.cancel(job.sessionId),
                  ),
                ],
              ),
            if (job != null && failure != null)
              const SizedBox(height: DwinoSpacing.xs),
            if (failure != null)
              _BarFrame(
                accent: _Accent.danger,
                semanticLabel:
                    '${t.failedTitle(title: titleOf(failure.job))}. ${_reason(t, failure.reason)}',
                leading: Icon(
                  Icons.error_outline,
                  color: context.colors.dangerText,
                  size: 24,
                ),
                body: _Texts(
                  title: t.failedTitle(title: titleOf(failure.job)),
                  detail: _reason(t, failure.reason),
                ),
                actions: [
                  _BarAction(label: t.retry, onPressed: controller.retry),
                  _BarAction(
                    label: t.dismiss,
                    onPressed: controller.dismissFailure,
                  ),
                ],
              ),
            if ((job != null || failure != null) && completion != null)
              const SizedBox(height: DwinoSpacing.xs),
            if (completion != null)
              Builder(
                builder: (context) {
                  final model = completion.model;
                  final modelText =
                      model.name ??
                      (model.variant.isOnDevice
                          ? t.completedOnDeviceModel
                          : t.completedCloudModel);
                  final text = t.completed(
                    title: titleOf(completion.job),
                    model: modelText,
                  );
                  return _BarFrame(
                    accent: _Accent.brand,
                    semanticLabel: text,
                    leading: Icon(
                      Icons.check_circle_outline,
                      color: context.colors.brand,
                      size: 24,
                    ),
                    body: Text(
                      text,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    actions: [
                      _BarAction(
                        label: t.completedOk,
                        onPressed: controller.dismissCompletion,
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  static String _stageLabel(
    Translations$processingBar$en t,
    ProcessingStage stage,
  ) => switch (stage) {
    ProcessingStage.preparing => t.preparing,
    ProcessingStage.optimizing => t.optimizing,
    ProcessingStage.summarizing => t.summarizing,
    ProcessingStage.indexing => t.indexing,
  };

  static String _reason(
    Translations$processingBar$en t,
    ProcessingFailure reason,
  ) => switch (reason) {
    ProcessingFailure.offline => t.offline,
    ProcessingFailure.insufficientCredits => t.insufficientCredits,
    ProcessingFailure.modelFailed => t.modelFailed,
    ProcessingFailure.timeout => t.timeout,
    ProcessingFailure.storageFailed => t.storageFailed,
    ProcessingFailure.nothingToProcess => t.nothingToProcess,
  };
}

enum _Accent { brand, danger }

/// The tinted, bordered strip (torn edge in the spooky style) that holds one state of the bar.
class _BarFrame extends StatelessWidget {
  final _Accent accent;
  final String semanticLabel;
  final Widget leading;
  final Widget body;
  final List<Widget> actions;
  const _BarFrame({
    required this.accent,
    required this.semanticLabel,
    required this.leading,
    required this.body,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = accent == _Accent.danger ? c.danger : c.brand;
    return Semantics(
      liveRegion: true,
      container: true,
      label: semanticLabel,
      child: Container(
        padding: const EdgeInsetsDirectional.only(
          start: DwinoSpacing.md,
          end: DwinoSpacing.xs,
        ),
        constraints: const BoxConstraints(minHeight: DwinoLayout.minTarget),
        decoration: context.isSpooky
            ? ShapeDecoration(
                color: color.withValues(alpha: 0.10),
                shape: JaggedBorder(
                  side: BorderSide(color: color.withValues(alpha: 0.6)),
                  chamfer: 8,
                  toothDepth: 4,
                  toothWidth: 14,
                ),
              )
            : BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(DwinoRadius.md),
                border: Border.all(color: color.withValues(alpha: 0.5)),
              ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: DwinoSpacing.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.xs),
                child: ExcludeSemantics(child: body),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

class _Texts extends StatelessWidget {
  final String title;
  final String detail;
  final String? trailing;
  final ModelVariant? variant;
  final String? variantSubject;
  const _Texts({required this.title, required this.detail, this.trailing, this.variant, this.variantSubject});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.labelLarge,
        ),
        Text(
          trailing == null ? detail : '$detail · $trailing',
          style: text.bodySmall?.copyWith(color: c.textSecondary),
        ),
        if (variant != null && variantSubject != null) ...[
          const SizedBox(height: DwinoSpacing.xs),
          ModelVariantLabel(variant: variant!, subject: variantSubject!),
        ],
      ],
    );
  }
}

/// A text action with a 48 dp target.
class _BarAction extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _BarAction({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: DwinoLayout.minTarget,
      minHeight: DwinoLayout.minTarget,
    ),
    child: TextAction(label: label, onPressed: onPressed),
  );
}
