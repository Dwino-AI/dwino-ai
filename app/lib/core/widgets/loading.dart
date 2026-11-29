import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Placeholder block shaped like the content it stands for. The shimmer stops under reduced motion.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = DwinoRadius.sm});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = Container(
      width: width,
      height: height,
      decoration: context.isSpooky
          ? ShapeDecoration(
              color: c.surfaceSunken,
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(radius * 0.6)),
            )
          : BoxDecoration(color: c.surfaceSunken, borderRadius: BorderRadius.circular(radius)),
    );
    if (DwinoMotion.reduced(context)) return ExcludeSemantics(child: box);
    return ExcludeSemantics(
      child: Shimmer.fromColors(baseColor: c.surfaceSunken, highlightColor: c.hairline, child: box),
    );
  }
}

/// List of row skeletons (avatar, two text lines) that matches the [ListRow] dimensions.
class SkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const SkeletonList({super.key, this.itemCount = 6, this.itemHeight = 64});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr.common.loading,
    liveRegion: true,
    child: Column(
      children: [
        for (var i = 0; i < itemCount; i++)
          SizedBox(
            height: itemHeight,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.sm),
              child: Row(
                children: [
                  SkeletonBox(width: 40, height: 40, radius: DwinoRadius.pill),
                  SizedBox(width: DwinoSpacing.md),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 180, height: 14),
                        SizedBox(height: DwinoSpacing.sm),
                        SkeletonBox(width: 110, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Blocking progress over a screen or action.
class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? label;

  const LoadingOverlay({super.key, required this.isLoading, required this.child, this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      children: [
        child,
        if (isLoading)
          Positioned.fill(
            child: AbsorbPointer(
              child: Semantics(
                liveRegion: true,
                label: label ?? context.tr.common.loading,
                child: ColoredBox(
                  color: c.surface.withValues(alpha: 0.6),
                  child: const Center(child: ProgressRing()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Determinate (0 to 1) or indeterminate ring with an optional centre label.
class ProgressRing extends StatelessWidget {
  final double? value;
  final double size;
  final String? centerLabel;

  const ProgressRing({super.key, this.value, this.size = 40, this.centerLabel});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(value: value, strokeWidth: size > 32 ? 4 : 3),
          ),
          if (centerLabel != null)
            Text(centerLabel!, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: size * 0.24)),
        ],
      ),
    );
  }
}

enum DownloadStatus { idle, downloading, verifying, ready, failed }

/// One model file: name, progress, byte counts, speed, time left, and the cancel or retry action.
/// Display strings are formatted by the caller from the provisioner state.
class DownloadCard extends StatelessWidget {
  final String name;

  /// Optional plain-language line under the name.
  final String? description;
  final DownloadStatus status;
  final double? progress;
  final String? sizeLabel;
  final String? speedLabel;
  final String? remainingLabel;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  const DownloadCard({
    super.key,
    required this.name,
    this.description,
    required this.status,
    this.progress,
    this.sizeLabel,
    this.speedLabel,
    this.remainingLabel,
    this.onCancel,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final t = context.tr.common;
    final percent = progress == null ? null : '${(progress!.clamp(0, 1) * 100).round()}%';
    final details = [sizeLabel, speedLabel, remainingLabel].whereType<String>().join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.lg),
        child: Row(
          children: [
            switch (status) {
              DownloadStatus.ready => Icon(Icons.check_circle, color: c.successText, size: 40),
              DownloadStatus.failed => Icon(Icons.error_outline, color: c.dangerText, size: 40),
              _ => ProgressRing(value: progress, centerLabel: percent),
            },
            const SizedBox(width: DwinoSpacing.lg),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: theme.textTheme.titleSmall),
                  if (description != null) ...[
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(description!, style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: DwinoSpacing.xs),
                  Text(switch (status) {
                    DownloadStatus.ready => t.downloadReady,
                    DownloadStatus.failed => t.downloadFailed,
                    DownloadStatus.verifying => t.downloadVerifying,
                    _ => details,
                  }, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (status == DownloadStatus.downloading && onCancel != null)
              TextAction(label: t.cancel, onPressed: onCancel),
            if (status == DownloadStatus.failed && onRetry != null) TextAction(label: t.retry, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
