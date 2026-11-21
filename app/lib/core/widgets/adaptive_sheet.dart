import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:flutter/material.dart';

/// Bottom sheet on compact windows, centred dialog on larger ones.
abstract final class AdaptiveSheet {
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    String? title,
    bool isDismissible = true,
  }) {
    Widget body(BuildContext ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(DwinoSpacing.xl, DwinoSpacing.xs, DwinoSpacing.xl, DwinoSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Semantics(header: true, child: Text(title, style: Theme.of(ctx).textTheme.titleLarge)),
              const SizedBox(height: DwinoSpacing.lg),
            ],
            Flexible(child: SingleChildScrollView(child: builder(ctx))),
          ],
        ),
      ),
    );

    if (context.windowSize.isCompact) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        isDismissible: isDismissible,
        useSafeArea: true,
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        builder: body,
      );
    }
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: body(ctx)),
      ),
    );
  }
}
