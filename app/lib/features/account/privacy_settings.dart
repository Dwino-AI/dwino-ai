import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart' show needsParentalConsentProvider;
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The telemetry channels the user decides on separately (Requirement 36.6).
enum TelemetryChannel { usage, crashReports }

ConsentType consentTypeOf(TelemetryChannel c) =>
    c == TelemetryChannel.usage ? ConsentType.analytics : ConsentType.crashReports;

/// Records a change of one telemetry consent and applies it at once (Requirements 4.10, 36.7). Granting appends a
/// consent record; refusing withdraws every active record of that type (records are append-only, only
/// `withdrawnAt` can change). The local copy is updated first, so collection stops even when offline.
Future<void> changeTelemetryConsent(WidgetRef ref, TelemetryChannel channel, bool granted) async {
  final uid = ref.read(currentUidProvider);
  if (uid == null) return;
  final notifier = ref.read(telemetryConsentProvider.notifier);
  final current = ref.read(telemetryConsentProvider);
  await notifier.apply(
    channel == TelemetryChannel.usage ? current.copyWith(analytics: granted) : current.copyWith(crashReports: granted),
  );
  final profiles = ref.read(profileRepositoryProvider);
  final type = consentTypeOf(channel);
  final records = await profiles.consents(uid);
  if (granted) {
    if (latestConsent(records, type) == null) {
      await profiles.addConsent(
        uid,
        ConsentRecord(id: '', type: type, version: ref.read(consentConfigProvider).privacyVersion),
      );
    }
  } else {
    for (final r in records) {
      if (r.type == type && r.withdrawnAt == null) await profiles.withdrawConsent(uid, r.id);
    }
  }
  ref.invalidate(currentConsentsProvider);
}

Future<void> showPrivacySettings(BuildContext context) => AdaptiveSheet.show<void>(
  context: context,
  title: context.tr.account.privacyTitle,
  builder: (_) => const PrivacySettingsSheet(),
);

/// Two switches, one per channel. Each change is saved on its own.
class PrivacySettingsSheet extends ConsumerStatefulWidget {
  const PrivacySettingsSheet({super.key});
  @override
  ConsumerState<PrivacySettingsSheet> createState() => _PrivacySettingsSheetState();
}

class _PrivacySettingsSheetState extends ConsumerState<PrivacySettingsSheet> {
  TelemetryChannel? _saving;

  Future<void> _change(TelemetryChannel channel, bool granted) async {
    setState(() => _saving = channel);
    try {
      await changeTelemetryConsent(ref, channel, granted);
    } catch (_) {
      // The local choice already applies; the record syncs when Firestore reconnects or on the next change.
      if (mounted) Toast.show(context, context.tr.account.privacySaveFailed, kind: StatusKind.warning);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.account;
    final o = context.tr.onboarding;
    final consent = ref.watch(telemetryConsentProvider);
    final minor = ref.watch(needsParentalConsentProvider);
    Widget row(TelemetryChannel channel, String title, String description, bool? value) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(description),
      value: value == true,
      onChanged: minor || _saving != null ? null : (v) => _change(channel, v),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(o.analyticsDescription),
        const SizedBox(height: DwinoSpacing.md),
        if (minor) ...[
          StatusBanner(kind: StatusKind.warning, message: t.privacyMinor),
          const SizedBox(height: DwinoSpacing.md),
        ],
        row(TelemetryChannel.usage, o.usageDataTitle, o.usageDataDescription, consent.analytics),
        row(TelemetryChannel.crashReports, o.crashReportsTitle, o.crashReportsDescription, consent.crashReports),
        const SizedBox(height: DwinoSpacing.lg),
        TextAction(label: context.tr.common.close, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
