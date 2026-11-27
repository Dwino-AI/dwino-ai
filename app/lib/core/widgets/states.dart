import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Empty list or area: one illustration, one sentence, one primary action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    if (context.isSpooky) {
      return SpookyEmptyState(icon: icon, message: message, actionLabel: actionLabel, onAction: onAction);
    }
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(DwinoSpacing.xl),
                decoration: BoxDecoration(color: context.colors.surfaceSunken, shape: BoxShape.circle),
                child: Icon(icon, size: 40, color: context.colors.textSecondary),
              ),
              const SizedBox(height: DwinoSpacing.lg),
              Text(message, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: DwinoSpacing.xl),
                PrimaryButton(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading failed: the category message and a retry action.
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorState({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: context.colors.dangerText),
              const SizedBox(height: DwinoSpacing.lg),
              Text(context.tr.common.errorTitle, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: DwinoSpacing.sm),
              Text(message, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
              if (onRetry != null) ...[
                const SizedBox(height: DwinoSpacing.xl),
                SecondaryButton(label: context.tr.common.retry, onPressed: onRetry, icon: Icons.refresh),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum StatusKind { info, success, warning, danger }

/// Inline banner for degraded modes, fallbacks and notices. The icon and text carry the meaning, not colour alone.
class StatusBanner extends StatelessWidget {
  final StatusKind kind;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  /// Disables the action and shows a progress indicator in its place while the work behind it runs.
  final bool actionBusy;

  const StatusBanner({
    super.key,
    required this.message,
    this.kind = StatusKind.info,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.actionBusy = false,
  });

  IconData get _icon => switch (kind) {
    StatusKind.info => Icons.info_outline,
    StatusKind.success => Icons.check_circle_outline,
    StatusKind.warning => Icons.warning_amber_rounded,
    StatusKind.danger => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (accent, text) = switch (kind) {
      StatusKind.info => (c.info, c.infoText),
      StatusKind.success => (c.success, c.successText),
      StatusKind.warning => (c.warning, c.warningText),
      StatusKind.danger => (c.danger, c.dangerText),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.sm),
        decoration: context.isSpooky
            ? ShapeDecoration(
                color: accent.withValues(alpha: 0.10),
                shape: JaggedBorder(
                  side: BorderSide(color: accent.withValues(alpha: 0.6)),
                  chamfer: 8,
                  toothDepth: 4,
                  toothWidth: 14,
                ),
              )
            : BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(DwinoRadius.md),
                border: Border.all(color: accent.withValues(alpha: 0.5)),
              ),
        child: Row(
          children: [
            Icon(_icon, color: text, size: 22),
            const SizedBox(width: DwinoSpacing.md),
            Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium)),
            if (actionLabel != null && onAction != null)
              if (actionBusy)
                Semantics(
                  label: actionLabel,
                  child: const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                TextAction(label: actionLabel!, onPressed: onAction),
            if (onDismiss != null)
              IconAction(icon: Icons.close, tooltip: context.tr.common.dismiss, onPressed: onDismiss),
          ],
        ),
      ),
    );
  }
}

/// Shown while the device is offline; cloud actions are disabled behind it.
class OfflineBanner extends StatelessWidget {
  final VoidCallback? onRetry;
  const OfflineBanner({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => StatusBanner(
    kind: StatusKind.warning,
    message: context.tr.common.offline,
    actionLabel: onRetry == null ? null : context.tr.common.retry,
    onAction: onRetry,
  );
}
