import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

Widget _content(String label, IconData? icon, bool loading, Color progressColor) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (loading)
        SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: progressColor))
      else if (icon != null)
        Icon(icon, size: 20),
      if (loading || icon != null) const SizedBox(width: DwinoSpacing.sm),
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}

/// The one primary action of a screen. [loading] disables the button and shows progress.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  const PrimaryButton({super.key, required this.label, required this.onPressed, this.icon, this.loading = false});

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: loading ? null : onPressed,
    child: _content(label, icon, loading, context.colors.onBrand),
  );
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  const SecondaryButton({super.key, required this.label, required this.onPressed, this.icon, this.loading = false});

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: loading ? null : onPressed,
    child: _content(label, icon, loading, context.colors.textPrimary),
  );
}

class TextAction extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  const TextAction({super.key, required this.label, required this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: onPressed, child: _content(label, icon, false, context.colors.brandText));
}

/// Icon button with a mandatory [tooltip] that doubles as its semantic label. A [selected] button is tinted, so the
/// state does not rest on the icon alone.
class IconAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  /// Colour of the icon when it must differ from the theme, for example a danger action.
  final Color? color;

  const IconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      isSelected: selected,
      onPressed: onPressed,
      color: color,
      style: selected
          ? ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(c.brand.withValues(alpha: 0.16)),
              foregroundColor: WidgetStatePropertyAll(c.brandText),
            )
          : null,
    );
  }
}
