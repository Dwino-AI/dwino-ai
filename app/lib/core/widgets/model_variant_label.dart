import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Shows whether a model runs on the device or in the cloud: an icon and text, read out as one phrase
/// (Requirement 31.13). [subject] names what runs, for example "Tutor model" or "Voice".
class ModelVariantLabel extends StatelessWidget {
  final ModelVariant variant;
  final String subject;
  const ModelVariantLabel({super.key, required this.variant, required this.subject});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tr.modelVariant;
    final spooky = context.isSpooky;
    final name = variant.isOnDevice ? t.onDevice : t.cloud;
    final text = t.label(subject: subject, variant: name);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: c.surfaceRaised,
          shape: spooky
              ? BeveledRectangleBorder(side: BorderSide(color: c.brand), borderRadius: .circular(DwinoRadius.sm))
              : RoundedRectangleBorder(side: BorderSide(color: c.hairline), borderRadius: .circular(DwinoRadius.md)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm, vertical: DwinoSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(variant.isOnDevice ? Symbols.smartphone : Symbols.cloud, size: 16, color: c.textSecondary),
              const SizedBox(width: DwinoSpacing.xs),
              Flexible(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
