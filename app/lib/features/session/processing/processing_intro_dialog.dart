import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Explains session processing once per user, before the first job (Requirement 55.12). The job starts after the
/// dialog is dismissed. The dialog takes the dialog theme of the current style (Standard or spooky).
class ProcessingIntroDialog extends StatelessWidget {
  const ProcessingIntroDialog({super.key});

  /// Shows the dialog and completes once it is dismissed.
  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const ProcessingIntroDialog(),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tr.processingIntro;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      constraints: BoxConstraints(maxWidth: 560),
      title: DialogTitle(t.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.body, style: text.bodyMedium),
            const SizedBox(height: DwinoSpacing.md),
            Text(t.switchNote, style: text.bodyMedium),
          ],
        ),
      ),
      actions: [
        PrimaryButton(
          label: t.confirm,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
