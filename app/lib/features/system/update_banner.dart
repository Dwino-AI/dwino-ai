// The notices about a newer app: the recommended version (dismissible, at most once per day, Requirement 16.7) and a
// newer deployed web build with a reload action (Requirement 16.9).
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/services/app_update/app_update_providers.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/system/banner_overlay.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(appUpdateProvider);
    final t = context.tr.system;
    final controller = ref.read(appUpdateProvider.notifier);
    final banner = switch (notice) {
      AppUpdateNotice.none => null,
      AppUpdateNotice.recommended => StatusBanner(message: t.updateRecommended, onDismiss: controller.dismiss),
      AppUpdateNotice.reload => StatusBanner(
        message: t.newBuildAvailable,
        actionLabel: t.reload,
        onAction: controller.reload,
      ),
    };
    if (banner == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.md),
        child: BannerOverlay(child: banner),
      ),
    );
  }
}
