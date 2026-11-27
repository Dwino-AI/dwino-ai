import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/widgets/states.dart' show StatusKind;
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the user when the look they chose could not be saved. The look itself stays applied, so the message is about
/// saving the choice, not about changing it.
class UiStyleSaveFailureToast extends ConsumerWidget {
  final Widget child;
  const UiStyleSaveFailureToast({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(uiStyleSaveFailuresProvider, (previous, next) {
      if (next > (previous ?? 0)) {
        Toast.show(context, context.tr.uiStyle.saveFailed, kind: StatusKind.danger);
      }
    });
    return child;
  }
}
