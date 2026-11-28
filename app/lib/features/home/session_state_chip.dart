import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/session/processing/processing_types.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// The processing state of a session on its list tile (Requirement 55.11). The icon and the label carry the state,
/// not only the colour. Standard style rounds the corners, the spooky style bevels them.
class SessionStateChip extends StatelessWidget {
  final ProcessingState state;
  const SessionStateChip({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tr.home;
    final (label, icon, color) = switch (state) {
      ProcessingState.processing => (t.stateProcessing, Symbols.progress_activity, c.info),
      ProcessingState.processed => (t.stateProcessed, Symbols.check_circle, c.successText),
      ProcessingState.unprocessed => (t.stateUnprocessed, Symbols.circle, c.textSecondary),
    };
    final radius = BorderRadius.circular(DwinoRadius.sm);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: c.surfaceSunken,
          shape: context.isSpooky
              ? BeveledRectangleBorder(side: BorderSide(color: color), borderRadius: radius)
              : RoundedRectangleBorder(side: BorderSide(color: c.hairline), borderRadius: radius),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm, vertical: DwinoSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: DwinoSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
