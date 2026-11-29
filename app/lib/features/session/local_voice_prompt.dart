// The recommendation to download the on-device voice, shown on the session screen while it is not installed. During
// the beta the tutor and its cloud voice use the same remote API, so the on-device voice keeps a session away from
// that API's rate limit. The Student can download it and switch to it at once, or close the dialog, and can ask not to
// be shown it again. Only the Student's tap starts a download or a check (the session screen runs none by itself).
import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show Flag;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart' show flagEnabledProvider;
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/utils/byte_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/models/local_voice_card.dart';
import 'package:dwino_ai/features/tutor/speech/local_speech.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart' show kPhononFileId;
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Whether this device should be offered the on-device voice now: the voice is listed, the platform and the language
/// support it, it is not installed, and the Student did not ask to stop being asked.
Future<bool> shouldOfferLocalVoice(WidgetRef ref) async {
  if (ref.read(devicePreferencesControllerProvider).localVoicePromptDismissed) return false;
  if (!ref.read(flagEnabledProvider(Flag.localTts))) return false;
  if (!localTtsCovers(LocaleSettings.currentLocale.languageTag)) return false;
  if (ref.read(modelPackSpecsProvider).where((s) => s.id == kPhononFileId).isEmpty) return false;
  // Reads what the platform supports and any stored pass. It runs no Self_Test.
  await ref.read(capabilityControllerProvider.notifier).restore(Feature.localTts);
  if (ref.read(capabilityControllerProvider).resolution(Feature.localTts).state == FeatureState.unavailable) {
    return false;
  }
  await ref.read(modelPackStateProvider.notifier).refresh();
  return ref.read(modelPackStateProvider)[kPhononFileId]?.status != FileStatus.ready;
}

/// Shows the recommendation when [shouldOfferLocalVoice] says so. Completes when the dialog closes.
Future<void> offerLocalVoice(BuildContext context, WidgetRef ref) async {
  if (!await shouldOfferLocalVoice(ref) || !context.mounted) return;
  final container = ProviderScope.containerOf(context);
  final dontShowAgain = ValueNotifier(false);
  try {
    await AdaptiveSheet.show<void>(
      context: context,
      title: context.tr.localVoicePrompt.title,
      builder: (_) => LocalVoicePromptContent(dontShowAgain: dontShowAgain),
    );
  } finally {
    // Every way of closing the dialog (the buttons, the close button, a tap outside) keeps the choice.
    final dismissed = dontShowAgain.value;
    dontShowAgain.dispose();
    if (dismissed) {
      unawaited(container.read(devicePreferencesControllerProvider.notifier).setLocalVoicePromptDismissed(true));
    }
  }
}

/// The dialog: a tip for a quiet place, then the on-device voice with its download. Standard and spooky styles come
/// from the shared cards and theme; descriptions use the normal text style.
class LocalVoicePromptContent extends ConsumerStatefulWidget {
  /// Set by the "Don't show this again" checkbox; read when the dialog closes.
  final ValueNotifier<bool> dontShowAgain;
  const LocalVoicePromptContent({super.key, required this.dontShowAgain});

  @override
  ConsumerState<LocalVoicePromptContent> createState() => _LocalVoicePromptContentState();
}

class _LocalVoicePromptContentState extends ConsumerState<LocalVoicePromptContent> {
  Preflight? _blocked;

  Future<void> _downloadAndUse() async {
    // Chosen at once: the voice of the session switches to it as soon as it is installed and checked.
    await ref.read(devicePreferencesControllerProvider.notifier).setLocalVoice(true);
    final result = await startLocalVoiceDownload(ref);
    if (mounted) setState(() => _blocked = result);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.localVoicePrompt;
    final theme = Theme.of(context);
    final c = context.colors;
    final spec = ref.watch(modelPackSpecsProvider).where((s) => s.id == kPhononFileId).firstOrNull;
    final status = ref.watch(modelPackStateProvider.select((m) => m[kPhononFileId]?.status));
    final capability = ref.watch(capabilityControllerProvider);
    final installed = status == FileStatus.ready;
    final working =
        status == FileStatus.downloading ||
        status == FileStatus.verifying ||
        capability.checking.contains(Feature.localTts);
    final usable = installed && !working && capability.resolution(Feature.localTts).usable;
    final blocked = _blocked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionCard(
          spookyIndex: 0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Symbols.volume_off, color: c.brandText),
              const SizedBox(width: DwinoSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.tipTitle, style: theme.textTheme.titleSmall),
                    const SizedBox(height: DwinoSpacing.xs),
                    Text(t.tipBody, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.md),
        SectionCard(
          spookyIndex: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.voiceTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: DwinoSpacing.xs),
              Text(t.voiceBody, style: theme.textTheme.bodyMedium),
              const SizedBox(height: DwinoSpacing.md),
              const LocalVoiceCard(showDownloadButton: false),
              if (blocked is PreflightInsufficientSpace) ...[
                const SizedBox(height: DwinoSpacing.sm),
                StatusBanner(
                  kind: StatusKind.danger,
                  message: context.tr.models.insufficientSpace(size: formatBytes(blocked.requiredBytes)),
                ),
              ],
              if (usable) ...[
                const SizedBox(height: DwinoSpacing.sm),
                StatusBanner(kind: StatusKind.success, message: t.ready),
              ] else if (working) ...[
                const SizedBox(height: DwinoSpacing.sm),
                Text(t.closeWhileDownloading, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.dontShowAgain,
          builder: (context, value, _) => CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(t.dontShowAgain),
            value: value,
            onChanged: (v) => widget.dontShowAgain.value = v ?? false,
          ),
        ),
        const SizedBox(height: DwinoSpacing.sm),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: DwinoSpacing.sm,
          runSpacing: DwinoSpacing.sm,
          children: [
            if (!installed) SecondaryButton(label: t.notNow, onPressed: () => Navigator.of(context).maybePop()),
            if (installed && !working)
              PrimaryButton(label: t.done, onPressed: () => Navigator.of(context).maybePop())
            else
              PrimaryButton(
                label: t.downloadAndUse,
                loading: working,
                onPressed: spec == null ? null : () => unawaited(_downloadAndUse()),
              ),
          ],
        ),
      ],
    );
  }
}
