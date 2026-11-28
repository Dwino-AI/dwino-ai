import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Bottom sheet on compact windows, centred dialog on larger ones. Every sheet has a close button at the top right,
/// so closing never depends on knowing that a tap outside or a swipe closes it.
abstract final class AdaptiveSheet {
  /// [isDismissible] false keeps the sheet open on a tap outside and a swipe down. [canClose], when given, also
  /// disables the close button and the back gesture while it is false (a download or a check that must finish).
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    String? title,
    bool isDismissible = true,
    ValueListenable<bool>? canClose,
  }) {
    final lock = canClose ?? const _AlwaysTrue();
    Widget body(BuildContext ctx) => ValueListenableBuilder<bool>(
      valueListenable: lock,
      builder: (ctx, closable, child) => PopScope(canPop: closable, child: child!),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(DwinoSpacing.xl, DwinoSpacing.xs, DwinoSpacing.md, DwinoSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: DwinoSpacing.md),
                      child: title == null
                          ? const SizedBox.shrink()
                          : Semantics(header: true, child: Text(title, style: Theme.of(ctx).textTheme.titleLarge)),
                    ),
                  ),
                  SheetCloseButton(canClose: lock),
                ],
              ),
              const SizedBox(height: DwinoSpacing.md),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: DwinoSpacing.md),
                  child: SingleChildScrollView(child: builder(ctx)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (context.windowSize.isCompact) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        isDismissible: isDismissible,
        enableDrag: isDismissible,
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

/// The close button at the top right of a sheet or dialog. Disabled while [canClose] is false.
class SheetCloseButton extends StatelessWidget {
  final ValueListenable<bool>? canClose;
  const SheetCloseButton({super.key, this.canClose});

  @override
  Widget build(BuildContext context) {
    Widget button(bool enabled) => IconAction(
      icon: Icons.close,
      tooltip: context.tr.common.close,
      onPressed: enabled ? () => Navigator.of(context).maybePop() : null,
    );
    final lock = canClose;
    if (lock == null) return button(true);
    return ValueListenableBuilder<bool>(valueListenable: lock, builder: (_, enabled, _) => button(enabled));
  }
}

/// The title of an [AlertDialog] with the close button at the top right. Use it as the dialog's `title`, also for a
/// dialog without a title text ([text] null), so every dialog can be closed without knowing that a tap outside does.
/// Closing returns null, which callers read as "no" or "cancel".
class DialogTitle extends StatelessWidget {
  final String? text;
  const DialogTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: DwinoSpacing.sm),
            child: text == null ? const SizedBox.shrink() : Text(text),
          ),
        ),
        const SizedBox(width: DwinoSpacing.sm),
        const SheetCloseButton(),
      ],
    );
  }
}

class _AlwaysTrue implements ValueListenable<bool> {
  const _AlwaysTrue();
  @override
  bool get value => true;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}
