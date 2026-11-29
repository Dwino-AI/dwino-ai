// The Inference_Preference setting and the on-device model status (Requirements 31.1, 31.2, 31.8). The model is
// downloaded here from an explicit action, so a feature never waits for it on its first call.
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/models/on_device_model_card.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class InferenceSettings extends ConsumerStatefulWidget {
  const InferenceSettings({super.key});

  @override
  ConsumerState<InferenceSettings> createState() => _InferenceSettingsState();
}

class _InferenceSettingsState extends ConsumerState<InferenceSettings> {
  @override
  void initState() {
    super.initState();
    // Read the status of the on-device model once the section is open, never at start-up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(inferencePreferenceProvider) == InferencePreference.onDeviceWithCloudFallback) _ensure();
    });
  }

  void _ensure() => unawaited(ref.read(capabilityControllerProvider.notifier).ensure(Feature.hybrid));

  Future<void> _choose(BuildContext context, InferencePreference value) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    try {
      await ref.read(profileRepositoryProvider).update(uid, inferencePreference: value);
    } on Object {
      if (context.mounted) Toast.show(context, context.tr.settings.inferenceSaveFailed, kind: StatusKind.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final pref = ref.watch(inferencePreferenceProvider);
    ref.listen(inferencePreferenceProvider, (previous, next) {
      if (next == InferencePreference.onDeviceWithCloudFallback && previous != next) _ensure();
    });
    final bridge = ref.watch(hybridBridgeProvider);
    final hybrid = ref.watch(capabilityControllerProvider.select((s) => s.resolution(Feature.hybrid).state));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.settings.inferenceIntro, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.lg),
        OptionCard(
          icon: Icons.cloud_outlined,
          title: t.onboarding.cloudOnlyTitle,
          description: t.onboarding.cloudOnlyDescription,
          selected: pref == InferencePreference.cloudOnly,
          onTap: () => _choose(context, InferencePreference.cloudOnly),
        ),
        const SizedBox(height: DwinoSpacing.md),
        OptionCard(
          icon: Icons.phone_android_outlined,
          title: t.onboarding.onDeviceTitle,
          description: t.onboarding.onDeviceDescription,
          selected: pref == InferencePreference.onDeviceWithCloudFallback,
          onTap: () => _choose(context, InferencePreference.onDeviceWithCloudFallback),
        ),
        if (pref == InferencePreference.onDeviceWithCloudFallback) ...[
          const SizedBox(height: DwinoSpacing.xl),
          bridge.available ? const OnDeviceModelCard() : StatusBanner(message: t.settings.onDeviceUnsupported),
          if (needsFeatureNotice(hybrid)) ...[
            const SizedBox(height: DwinoSpacing.md),
            FeatureUnavailableNotice(feature: Feature.hybrid, reason: hybrid),
          ],
        ],
      ],
    );
  }
}
