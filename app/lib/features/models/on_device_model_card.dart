// The built-in on-device language model (Gemini Nano on Android, Chrome's model on the web, Apple's system model on
// iOS and macOS) with its availability and download progress. Optional: the cloud answers when it is not there.
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/browser/browser_parser.dart';
import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/constants.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Status of the on-device model with a Download action and its progress. Reads the status when it first shows (never
/// at start-up). Also used by features that run on the device, to offer the download before their first call.
class OnDeviceModelCard extends ConsumerStatefulWidget {
  const OnDeviceModelCard({super.key});

  @override
  ConsumerState<OnDeviceModelCard> createState() => _OnDeviceModelCardState();
}

class _OnDeviceModelCardState extends ConsumerState<OnDeviceModelCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bridge = ref.read(hybridBridgeProvider);
      if (bridge.available && bridge.status is HybridUnknown)
        unawaited(bridge.refresh());
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.settings;
    final m = context.tr.models;
    final theme = Theme.of(context);
    final c = context.colors;
    final bridge = ref.watch(hybridBridgeProvider);
    final HybridStatus status = bridge.available
        ? (ref.watch(hybridStatusProvider).value ?? bridge.status)
        : const HybridUnsupported();
    // The tap itself starts the work: on the web the model can only be initialised inside a user gesture.
    void prepare() => unawaited(bridge.prepare());
    final unavailable = status is HybridUnsupported;
    final (String label, IconData icon, Color color) = switch (status) {
      HybridUnknown() => (
        m.onDeviceStateChecking,
        Symbols.progress_activity,
        c.textSecondary,
      ),
      HybridUnsupported() => (
        m.onDeviceStateUnavailable,
        Symbols.block,
        c.textSecondary,
      ),
      HybridDownloadable() => (
        m.onDeviceStateDownloadable,
        Symbols.download,
        c.info,
      ),
      HybridDownloading() => (
        m.onDeviceStateDownloading,
        Symbols.progress_activity,
        c.info,
      ),
      HybridReady() => (
        m.onDeviceStateReady,
        Symbols.check_circle,
        c.successText,
      ),
      HybridFailed(failure: HybridFailure(code: kHybridAppleIntelligenceOff)) =>
        (m.onDeviceStateNeedsSetup, Symbols.settings, c.warningText),
      HybridFailed() => (m.onDeviceStateFailed, Symbols.error, c.dangerText),
    };
    final (String message, Widget? trailing) = switch (status) {
      HybridUnknown() => (t.onDeviceChecking, const ProgressRing(size: 24)),
      HybridUnsupported(:final reason) => (
        switch (reason) {
          kHybridNoPromptApi => t.onDeviceNoPromptApi,
          kHybridDeviceNotEligible => t.onDeviceNotEligible,
          kHybridNoSdk => t.onDeviceNoSdk,
          _ => t.onDeviceUnsupported,
        },
        null,
      ),
      HybridDownloadable() => (
        t.onDeviceDownloadable,
        SecondaryButton(label: t.onDevicePrepare, onPressed: prepare),
      ),
      HybridDownloading(:final progress) => (
        t.onDeviceDownloading,
        ProgressRing(value: progress),
      ),
      HybridReady() => (t.onDeviceReady, null),
      // Only the user can turn it on; the OS then downloads the model.
      HybridFailed(failure: HybridFailure(code: kHybridAppleIntelligenceOff)) =>
        (t.onDeviceAppleIntelligence, null),
      HybridFailed() => (
        t.onDeviceFailed,
        SecondaryButton(label: context.tr.common.retry, onPressed: prepare),
      ),
    };
    final browserInfo = ref.watch(browserInfoProvider);
    final isChrome =
        kIsWeb &&
        browserInfo != null &&
        parseBrowser(browserInfo).family == .chrome;
    final isAndroid = defaultTargetPlatform == .android && !kIsWeb;
    final isApple = kIsApple && !kIsWeb;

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
                    Wrap(
                      spacing: DwinoSpacing.sm,
                      runSpacing: DwinoSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      children: [
                        Column(
                          mainAxisSize: .min,
                          crossAxisAlignment: .start,
                          children: [
                            Text(
                              t.onDeviceModelTitle,
                              style: theme.textTheme.titleSmall,
                            ),
                            if (isApple || isAndroid || isChrome)
                              Text(
                                isApple ? t.appleFoundationModel : t.geminiNano,
                                style: theme.textTheme.labelSmall,
                              ),
                          ],
                        ),
                        _StateChip(label: label, icon: icon, color: color),
                      ],
                    ),
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(
                      t.onDeviceModelDescription,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(message, style: theme.textTheme.bodyMedium),
                    if (unavailable) ...[
                      const SizedBox(height: DwinoSpacing.xs),
                      Text(
                        m.onDeviceUnavailableHint,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: DwinoSpacing.md),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The availability as an icon and a word, so colour is never the only signal. Beveled in the spooky style.
class _StateChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _StateChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(DwinoRadius.sm);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.surfaceSunken,
        shape: context.isSpooky
            ? BeveledRectangleBorder(
                side: BorderSide(color: color),
                borderRadius: radius,
              )
            : RoundedRectangleBorder(
                side: BorderSide(color: c.hairline),
                borderRadius: radius,
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DwinoSpacing.sm,
          vertical: DwinoSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: DwinoSpacing.xs),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
