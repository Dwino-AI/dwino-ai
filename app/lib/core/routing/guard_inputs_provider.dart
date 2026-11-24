import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart' show compareVersions;
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:dwino_ai/core/routing/target_path_store.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/routing/guard_inputs_provider.g.dart';

@Riverpod(keepAlive: true)
TargetPathStore targetPathStore(Ref ref) => TargetPathStore(ref.watch(sharedPreferencesProvider));

/// The installed version (for the minimum-version gate).
@Riverpod(keepAlive: true)
Future<String> appVersion(Ref ref) async => (await PackageInfo.fromPlatform()).version;

/// The platform the app runs on, as Remote_Config names it, or null for one the app does not ship on.
AppPlatform? currentAppPlatform() {
  if (kIsWeb) return AppPlatform.web;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => AppPlatform.android,
    TargetPlatform.iOS => AppPlatform.ios,
    TargetPlatform.macOS => AppPlatform.macos,
    _ => null,
  };
}

/// Combines every source the Route_Guard reads into one immutable snapshot. The stored Target_Path is read by the
/// redirect itself, so storing or clearing it never triggers a refresh.
@Riverpod(keepAlive: true)
GuardInputs guardInputs(Ref ref) {
  final flags = ref.watch(flagsConfigProvider);
  final app = ref.watch(appSectionProvider);
  final version = ref.watch(appVersionProvider).value;
  final platform = currentAppPlatform();
  final minimum = platform == null ? null : app.versions[platform]?.minVersion;
  final blocking = flags.isOn(Flag.maintenance)
      ? BlockingState.maintenance
      : (version != null && minimum != null && compareVersions(version, minimum) < 0)
      ? BlockingState.updateRequired
      : ref.watch(browserVerdictProvider) is BrowserUnsupported
      ? BlockingState.unsupportedBrowser
      : BlockingState.none;

  final auth = ref.watch(authSnapshotProvider);
  final snapshot = auth.value;
  if (snapshot == null) return GuardInputs(blocking: blocking);
  if (!snapshot.isSignedIn) {
    return GuardInputs(blocking: blocking, auth: GuardAuth.signedOut);
  }

  final profileAsync = ref.watch(currentProfileProvider);
  final profile = profileAsync.value?.valueOrNull;
  final consents = ref.watch(currentConsentsProvider).value;
  final memberships = ref.watch(membershipsProvider).value;
  final loaded = profileAsync.hasValue;
  return GuardInputs(
    blocking: blocking,
    auth: GuardAuth.signedIn,
    uid: snapshot.uid,
    verified: snapshot.isVerified,
    // A profile written by a newer app version is read-only here; it has necessarily completed onboarding.
    onboardingComplete: !loaded
        ? null
        : (profileAsync.value?.isForward == true || (profile?.onboardingComplete ?? false)),
    legalCurrent: consents == null ? null : ConsentState.from(consents, ref.watch(consentConfigProvider)).legalCurrent,
    memberships: memberships == null ? null : {for (final m in memberships) m.workspaceId},
    lastWorkspaceId: profile?.lastActiveWorkspaceId,
    deletionPending: profile?.deletionPending == true,
  );
}
