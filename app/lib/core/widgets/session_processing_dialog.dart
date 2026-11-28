import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Shown instead of a session that is being processed (Requirement 55.16). It takes the dialog theme of the current
/// style (Standard or spooky); the buttons come from the shared components, which keep 48 dp targets.
class SessionProcessingDialog extends StatelessWidget {
  final String title;
  const SessionProcessingDialog({super.key, required this.title});

  /// Completes with true for Cancel processing and false for Continue processing or any dismissal.
  static Future<bool> show(BuildContext context, {required String title}) async {
    final cancel = await showDialog<bool>(
      context: context,
      builder: (_) => SessionProcessingDialog(title: title),
    );
    return cancel ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.processingGuard;
    final shown = title.trim().isEmpty ? context.tr.processingBar.untitled : title.trim();
    return AlertDialog(
      constraints: BoxConstraints(maxWidth: 560),
      // Closing keeps the processing going, like a tap outside.
      title: DialogTitle(t.title),
      content: SingleChildScrollView(
        child: Text(t.body(title: shown), style: Theme.of(context).textTheme.bodyMedium),
      ),
      actions: [
        SecondaryButton(label: t.cancelProcessing, onPressed: () => Navigator.of(context).pop(true)),
        PrimaryButton(label: t.continueProcessing, onPressed: () => Navigator.of(context).pop(false)),
      ],
    );
  }
}
