import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Balance badge. [balanceLabel] is already formatted for the locale. A low balance changes the icon and border,
/// not only the colour.
class CreditChip extends StatelessWidget {
  final String balanceLabel;
  final bool low;
  final VoidCallback? onTap;

  /// A narrow, stacked form for the folded navigation panel: the icon over the amount.
  final bool compact;

  /// Fills the width it is given, with the content centred (the expanded navigation panel).
  final bool expand;

  const CreditChip({
    super.key,
    required this.balanceLabel,
    this.low = false,
    this.onTap,
    this.compact = false,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tokens = context.tokens;
    final spooky = context.isSpooky;
    final foreground = low ? c.warningText : c.textPrimary;
    return Semantics(
      button: onTap != null,
      label: low
          ? '${context.tr.common.creditsLow}: $balanceLabel'
          : balanceLabel,
      excludeSemantics: true,
      child: Material(
        color: low ? c.warning.withValues(alpha: 0.12) : c.surfaceRaised,
        shape: spooky
            ? BeveledRectangleBorder(
                side: BorderSide(color: low ? c.warning : c.brand, width: low ? 1.5 : 1),
                borderRadius: .circular(10),
              )
            : RoundedRectangleBorder(
                side: BorderSide(
                  color: low ? c.warning : c.hairline,
                  width: low ? 1.2 : 0.8,
                ),
                borderRadius: .circular(10),
              ),
        child: InkWell(
          customBorder: spooky
              ? BeveledRectangleBorder(borderRadius: .circular(10))
              : RoundedRectangleBorder(borderRadius: .circular(8)),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: DwinoLayout.minTarget - 14,
            ),
            child: Padding(
              padding: compact
                  ? const EdgeInsets.symmetric(
                      horizontal: DwinoSpacing.xs,
                      vertical: DwinoSpacing.xs,
                    )
                  : const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg),
              child: compact
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          low ? Icons.warning_amber_rounded : Icons.bolt,
                          size: 18,
                          color: foreground,
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            balanceLabel,
                            style: tokens.numeric.copyWith(
                              fontSize: 12,
                              color: foreground,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          low ? Icons.warning_amber_rounded : Icons.bolt,
                          size: 18,
                          color: foreground,
                        ),
                        const SizedBox(width: DwinoSpacing.xs),
                        Text(
                          balanceLabel,
                          style: tokens.numeric.copyWith(
                            fontSize: 15,
                            color: foreground,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
