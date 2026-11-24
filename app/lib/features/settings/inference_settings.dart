// The Inference_Preference setting and the on-device model status (Requirements 31.1, 31.2, 31.8). The model is
// downloaded here from an explicit action, so a feature never waits for it on its first call.
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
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

/// Status of the on-device model with a Download action and its progress. Also used by features that run on the
/// device, to offer the download before their first call.
class OnDeviceModelCard extends ConsumerWidget {
  const OnDeviceModelCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.settings;
    final bridge = ref.watch(hybridBridgeProvider);
    final status = ref.watch(hybridStatusProvider).value ?? bridge.status;
    // The tap itself starts the work: on the web the model can only be initialised inside a user gesture.
    void prepare() => unawaited(bridge.prepare());
    final (String message, Widget? trailing) = switch (status) {
      HybridUnknown() => (t.onDeviceChecking, const ProgressRing()),
      HybridUnsupported(:final reason) => (
        switch (reason) {
          kHybridNoPromptApi => t.onDeviceNoPromptApi,
          kHybridDeviceNotEligible => t.onDeviceNotEligible,
          kHybridNoSdk => t.onDeviceNoSdk,
          _ => t.onDeviceUnsupported,
        },
        null,
      ),
      HybridDownloadable() => (t.onDeviceDownloadable, SecondaryButton(label: t.onDevicePrepare, onPressed: prepare)),
      HybridDownloading(:final progress) => (t.onDeviceDownloading, ProgressRing(value: progress)),
      HybridReady() => (t.onDeviceReady, const Icon(Icons.check_circle_outline)),
      // Only the user can turn it on; the OS then downloads the model.
      HybridFailed(failure: HybridFailure(code: kHybridAppleIntelligenceOff)) => (t.onDeviceAppleIntelligence, null),
      HybridFailed() => (t.onDeviceFailed, SecondaryButton(label: context.tr.common.retry, onPressed: prepare)),
    };
    return SectionCard(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.lg),
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.onDeviceModelTitle, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(t.onDeviceModelDescription, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(message, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: DwinoSpacing.md), trailing],
            ],
          ),
        ),
      ),
    );
  }
}
