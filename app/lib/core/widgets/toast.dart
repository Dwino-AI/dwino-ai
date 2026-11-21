import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:flutter/material.dart';

/// Non-blocking confirmation or error message (replaces the stock snackbar).
abstract final class Toast {
  static void show(
    BuildContext context,
    String message, {
    StatusKind kind = StatusKind.info,
    Duration duration = const Duration(seconds: 5),
    String? actionLabel,
    VoidCallback? onAction,
    bool afterFrame = false,
  }) {
    void present() {
      if (!context.mounted) return;
      final c = context.colors;
      final (icon, color) = switch (kind) {
        StatusKind.info => (Icons.info_outline, c.infoText),
        StatusKind.success => (Icons.check_circle_outline, c.successText),
        StatusKind.warning => (Icons.warning_amber_rounded, c.warningText),
        StatusKind.danger => (Icons.error_outline, c.dangerText),
      };
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: duration,
            content: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: DwinoSpacing.md),
                  Expanded(child: Text(message)),
                ],
              ),
            ),
            action: actionLabel == null || onAction == null
                ? null
                : SnackBarAction(label: actionLabel, textColor: c.brandText, onPressed: onAction),
            width: MediaQuery.sizeOf(context).width > 640 ? 560 : null,
          ),
        );
    }

    if (afterFrame) {
      WidgetsBinding.instance.addPostFrameCallback((_) => present());
    } else {
      present();
    }
  }
}
