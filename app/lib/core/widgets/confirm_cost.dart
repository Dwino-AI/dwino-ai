import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/utils/credit_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Asks the user to confirm an estimated cost above the threshold (Requirement 13.3). Pass it to the AI gateway.
Future<bool> confirmCost(BuildContext context, int maxCostMicro) async {
  final t = context.tr.credits;
  final cost = formatCredits(maxCostMicro, roundUp: true, locale: LocaleSettings.currentLocale.languageTag);
  return await AdaptiveSheet.show<bool>(
        context: context,
        title: t.confirmTitle,
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.confirmMessage(amount: cost)),
            const SizedBox(height: DwinoSpacing.xl),
            PrimaryButton(label: t.confirmAction, onPressed: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: DwinoSpacing.sm),
            TextAction(label: ctx.tr.common.cancel, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
        ),
      ) ??
      false;
}
