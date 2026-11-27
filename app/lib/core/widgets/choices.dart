import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

class ChoiceOption<T> {
  final T value;
  final String label;
  final IconData? icon;
  const ChoiceOption({required this.value, required this.label, this.icon});
}

/// Compact single-choice control (for example theme mode).
class SegmentedChoice<T> extends StatelessWidget {
  final List<ChoiceOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// When false every option is shown (the stored choice stays marked) but none can be selected.
  final bool enabled;

  const SegmentedChoice({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SegmentedButton<T>(
      segments: [
        for (final o in options)
          ButtonSegment<T>(
            value: o.value,
            label: Text(o.label),
            icon: o.icon == null ? null : Icon(o.icon),
            enabled: enabled,
          ),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: enabled ? (s) => onChanged(s.first) : null,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(DwinoLayout.minTarget, DwinoLayout.minTarget)),
        side: WidgetStatePropertyAll(BorderSide(color: c.outline)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.brand.withValues(alpha: 0.16) : c.surfaceRaised,
        ),
        // A disabled choice stays readable: the label keeps the secondary text colour, which passes 4.5:1.
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? c.textSecondary : c.textPrimary,
        ),
      ),
    );
  }
}

/// A choice with a title and a description (inference preference, role).
class OptionCard extends StatelessWidget {
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// The title is long text (a quiz answer): it uses the plain face in every style.
  final bool longTitle;

  const OptionCard({
    super.key,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.icon,
    this.longTitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final spooky = context.isSpooky;
    final side = BorderSide(color: selected ? c.brandText : c.outline, width: selected ? 2 : 1);
    final shape = JaggedBorder(side: side, chamfer: 10, toothDepth: 5, toothWidth: 16);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        customBorder: spooky ? shape : null,
        borderRadius: spooky ? null : BorderRadius.circular(DwinoRadius.md),
        child: AnimatedContainer(
          duration: DwinoMotion.resolve(context, DwinoMotion.fast),
          curve: DwinoMotion.standard,
          constraints: const BoxConstraints(minHeight: DwinoLayout.minTarget),
          padding: const EdgeInsets.all(DwinoSpacing.lg),
          decoration: spooky
              ? ShapeDecoration(color: selected ? c.brand.withValues(alpha: 0.08) : c.surfaceRaised, shape: shape)
              : BoxDecoration(
                  color: selected ? c.brand.withValues(alpha: 0.08) : c.surfaceRaised,
                  borderRadius: BorderRadius.circular(DwinoRadius.md),
                  border: Border.all(color: selected ? c.brandText : c.outline, width: selected ? 2 : 1),
                ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, color: selected ? c.brandText : c.textSecondary),
                const SizedBox(width: DwinoSpacing.md),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: longTitle ? context.tokens.emphasisSmall : theme.textTheme.titleSmall),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: DwinoSpacing.xs),
                      Text(description, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DwinoSpacing.md),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: selected ? c.brandText : c.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
