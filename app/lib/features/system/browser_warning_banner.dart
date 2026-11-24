// Non-blocking warning for a browser that is not recognized (Requirements 2.9, 2.9a). It names the recommended
// browsers from `cfg_browser_support`, can be dismissed, and the dismissal is remembered per browser.
import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/system/banner_overlay.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String kBrowserWarningDismissedPrefix = 'device.unknownBrowserWarningDismissed.v1.';

/// Stable 32-bit FNV-1a hash of the user agent (String.hashCode is not stable across runs).
String browserFingerprint(String userAgent) {
  var hash = 0x811c9dc5;
  for (final unit in userAgent.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16);
}

/// Whether the warning is still visible in this session. It starts visible unless this browser was dismissed
/// before, and it turns off for the rest of the run once dismissed, so it never comes back after navigation.
final browserWarningVisibleProvider = NotifierProvider<BrowserWarningVisible, bool>(BrowserWarningVisible.new);

class BrowserWarningVisible extends Notifier<bool> {
  String get _key {
    final info = ref.read(browserInfoProvider);
    return '$kBrowserWarningDismissedPrefix${browserFingerprint(info?.userAgent ?? '')}';
  }

  @override
  bool build() {
    if (ref.read(browserVerdictProvider) is! BrowserUnknown) return false;
    return !(ref.read(sharedPreferencesProvider).getBool(_key) ?? false);
  }

  Future<void> dismiss() async {
    state = false;
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}

class BrowserWarningBanner extends ConsumerWidget {
  const BrowserWarningBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(browserVerdictProvider) is! BrowserUnknown) return const SizedBox.shrink();
    if (!ref.watch(browserWarningVisibleProvider)) return const SizedBox.shrink();
    final t = context.tr.system;
    final browsers = [
      for (final v in SupportMatrix.minimumVersions(ref.watch(browserSupportConfigProvider)))
        t.minimumVersion(browser: _title(v.browser), version: v.version),
    ].join(', ');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.md),
        // The banner sits above the Navigator, so it brings its own Material and Overlay for the dismiss button.
        child: BannerOverlay(
          child: StatusBanner(
            kind: StatusKind.warning,
            message: t.unknownBrowserWarning(browsers: browsers),
            onDismiss: () => ref.read(browserWarningVisibleProvider.notifier).dismiss(),
          ),
        ),
      ),
    );
  }
}

String _title(String name) => name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);
