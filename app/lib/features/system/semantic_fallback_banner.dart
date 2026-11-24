// The one-time warning that semantic search is unavailable in this browser (no WebGPU hardware adapter) and keyword
// search is used (Requirement 2.17). It is shown above every screen, so it is not tied to a search UI. No Retry.
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/system/banner_overlay.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SemanticFallbackBanner extends ConsumerWidget {
  const SemanticFallbackBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(semanticFallbackWarningProvider)) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.md),
        // The banner sits above the Navigator, so it brings its own Material and Overlay for the dismiss button.
        child: BannerOverlay(
          child: StatusBanner(
            kind: StatusKind.warning,
            message: context.tr.search.semanticUnavailableWebGpu,
            onDismiss: () => ref.read(semanticFallbackWarningProvider.notifier).dismiss(),
          ),
        ),
      ),
    );
  }
}
