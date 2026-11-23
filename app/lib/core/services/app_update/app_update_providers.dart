import 'dart:async';

import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/core/services/app_update/build_source.dart';
import 'package:dwino_ai/core/services/app_update/update_logic.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../../generated/core/services/app_update/app_update_providers.g.dart';

enum AppUpdateNotice {
  none,

  /// The installed version is below the recommended one (dismissible, at most once per day).
  recommended,

  /// A newer web build is deployed: reload to get it.
  reload,
}

const String kUpdateBannerShownKey = 'update.banner.shown.v1';

/// The update notice to show, if any. The recommended-version check runs at start and on each return to the
/// foreground; on the web the deployed build is read at the same moments (Requirement 16.7, 16.9). Starts after the
/// first frame and never blocks a screen.
@Riverpod(keepAlive: true)
class AppUpdate extends _$AppUpdate {
  String? _baseline;
  bool _baselineRead = false;

  @override
  AppUpdateNotice build() {
    final listener = AppLifecycleListener(onResume: () => unawaited(check()));
    ref.onDispose(listener.dispose);
    ref.listen(appSectionProvider, (_, _) => unawaited(check()));
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(check()));
    return AppUpdateNotice.none;
  }

  Future<void> check() async {
    if (state == AppUpdateNotice.reload) return;
    if (kIsWeb) {
      final latest = await readDeployedBuild();
      if (!_baselineRead) {
        _baseline = latest;
        _baselineRead = true;
      } else if (deployedBuildChanged(_baseline, latest)) {
        state = AppUpdateNotice.reload;
        return;
      }
    }
    if (state != AppUpdateNotice.none) return;
    final platform = currentAppPlatform();
    final recommended = platform == null ? null : ref.read(appSectionProvider).versions[platform]?.recommendedVersion;
    final installed = await ref.read(appVersionProvider.future);
    final prefs = ref.read(sharedPreferencesProvider);
    final last = prefs.getInt(kUpdateBannerShownKey);
    final now = DateTime.now();
    if (shouldShowRecommendedUpdate(
      installed: installed,
      recommended: recommended,
      lastShown: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
      now: now,
    )) {
      await prefs.setInt(kUpdateBannerShownKey, now.millisecondsSinceEpoch);
      state = AppUpdateNotice.recommended;
    }
  }

  void dismiss() {
    if (state == AppUpdateNotice.recommended) state = AppUpdateNotice.none;
  }

  void reload() => reloadApp();
}
