import 'dart:typed_data';

import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

/// Grouped content on a raised surface with a hairline border.
class SectionCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final EdgeInsetsGeometry padding;

  /// Opts in to the torn [SpookyCard] look in the Spooky style; the number picks the outline, so neighbouring
  /// cards differ. Null keeps the themed [Card] in both styles.
  final int? spookyIndex;

  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(DwinoSpacing.lg),
    this.spookyIndex,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final index = spookyIndex;
    if (index != null && context.isSpooky) {
      return SpookyCard(
        index: index,
        margin: const EdgeInsets.symmetric(vertical: DwinoSpacing.xs),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null) ...[
                Semantics(header: true, child: SpookyHeading(title!, style: theme.textTheme.titleMedium)),
                const SizedBox(height: DwinoSpacing.md),
              ],
              child,
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Semantics(header: true, child: Text(title!, style: theme.textTheme.titleMedium)),
              const SizedBox(height: DwinoSpacing.md),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// One row of a list: session list, settings, ledger.
class ListRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;

  /// Shown under the subtitle, for a state chip.
  final Widget? badge;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  /// Overrides the title style, for rows whose title is long text rather than a name.
  final TextStyle? titleStyle;

  const ListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.badge,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.titleStyle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      leading: leading,
      title: Text(title, style: titleStyle),
      subtitle: badge == null
          ? (subtitle == null ? null : Text(subtitle!))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (subtitle != null) Text(subtitle!),
                Padding(padding: const EdgeInsets.only(top: DwinoSpacing.xs), child: badge),
              ],
            ),
      trailing: trailing,
      onTap: onTap,
      selected: selected,
      tileColor: colors.surfaceRaised,
      selectedTileColor: colors.brand.withValues(alpha: 0.10),
      selectedColor: colors.textPrimary,
      minTileHeight: DwinoLayout.minTarget,
      contentPadding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.xs),
    );
  }
}

/// Round identity image with an initials fallback.
class Avatar extends StatelessWidget {
  final String name;
  final Uint8List? imageBytes;
  final double size;

  const Avatar({super.key, required this.name, this.imageBytes, this.size = 40});

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return first.toUpperCase();
    return (first + String.fromCharCode(parts.last.runes.first)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: name,
      image: true,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: context.isSpooky
            ? ShapeDecoration(
                color: colors.surfaceSunken,
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(size * 0.3),
                  side: BorderSide(color: colors.outline),
                ),
              )
            : BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surfaceSunken,
                border: Border.all(color: colors.hairline),
              ),
        alignment: Alignment.center,
        child: imageBytes != null
            ? Image.memory(imageBytes!, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true)
            : Text(
                initials,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: size * 0.36, color: colors.textPrimary),
              ),
      ),
    );
  }
}
