import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

/// A small raised panel that floats over a canvas, for tool bars and control groups. Slightly see-through, so the
/// work underneath stays in sight.
class FloatingPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const FloatingPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(DwinoBoardChrome.barPadding),
    this.radius = DwinoBoardChrome.barRadius,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The spooky panel is a torn slab; it grows no taller, so the board and the tool layout stay as they are.
    final ShapeBorder? slab = context.isSpooky
        ? JaggedBorder(
            side: BorderSide(color: c.brand.withValues(alpha: 0.6)),
            chamfer: 8,
            toothDepth: 4,
            toothWidth: 14,
          )
        : null;
    // Opaque to pointers, so a touch in a gap of the panel never reaches the canvas underneath.
    return Listener(
      behavior: HitTestBehavior.opaque,
      child: Material(
        elevation: DwinoBoardChrome.elevation,
        color: c.surfaceRaised.withValues(alpha: DwinoBoardChrome.opacity),
        shape: slab,
        borderRadius: slab == null ? BorderRadius.circular(radius) : null,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A compact icon button for floating panels. The [tooltip] doubles as its semantic label. A [selected] button
/// shows its icon in the brand colour.
class PanelButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final double iconSize;

  /// Icon colour when it must differ from the theme, for example a muted microphone.
  final Color? color;

  /// Compact density, as in the bars. Off for a lone toggle button.
  final bool dense;

  const PanelButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.iconSize = DwinoBoardChrome.icon,
    this.color,
    this.dense = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final touch = switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => MaterialTapTargetSize.padded,
      _ => MaterialTapTargetSize.shrinkWrap,
    };
    return IconButton(
      visualDensity: dense ? VisualDensity.compact : VisualDensity.standard,
      iconSize: iconSize,
      tooltip: tooltip,
      isSelected: selected,
      onPressed: onPressed,
      icon: Icon(icon, color: color),
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.square(DwinoBoardChrome.buttonSize)),
        tapTargetSize: touch,
        backgroundColor: context.isSpooky
            ? WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected) ? c.brand.withValues(alpha: 0.18) : null,
              )
            : null,
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return c.textSecondary.withValues(alpha: 0.38);
          if (states.contains(WidgetState.selected)) return c.brandText;
          return c.textPrimary;
        }),
      ),
    );
  }
}
