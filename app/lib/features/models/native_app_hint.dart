// Semantic search is not offered in Safari or any browser on iOS, because the retrieval package returns zero vectors
// there. The native app is recommended once per device, on the search screen and in the settings (Requirement 32.14).
import 'dart:async';

import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NativeAppHint extends ConsumerWidget {
  const NativeAppHint({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recommended = ref.watch(semanticSearchStatusProvider) == SemanticStatus.nativeAppRecommended;
    final seen = ref.watch(devicePreferencesControllerProvider.select((p) => p.nativeAppHintSeen));
    if (!recommended || seen) return const SizedBox.shrink();
    return StatusBanner(
      message: context.tr.search.nativeAppHint,
      onDismiss: () => unawaited(ref.read(devicePreferencesControllerProvider.notifier).markNativeAppHintSeen()),
    );
  }
}
