import 'package:dwino_ai/core/capability/browser/browser_info.dart';
import 'package:dwino_ai/core/capability/browser/browser_info_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/capability/browser/browser_info_web.dart'
    as adapter;
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/capability/user_agent_override.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/capability/browser/browser_providers.g.dart';

/// What the browser reports, or null on native. The test seam [userAgentOverrideProvider] is read first.
@Riverpod(keepAlive: true)
BrowserInfo? browserInfo(Ref ref) {
  final override = ref.watch(userAgentOverrideProvider);
  if (override != null) return BrowserInfo(userAgent: override);
  return adapter.readBrowserInfo();
}

/// The browser gate result. Decided only by browser name and version and the effective `cfg_browser_support`
/// section, never by a Capability_Probe. Native builds are always supported.
@Riverpod(keepAlive: true)
BrowserVerdict browserVerdict(Ref ref) {
  final info = ref.watch(browserInfoProvider);
  if (info == null) return const BrowserSupported();
  return evaluateBrowser(info, ref.watch(browserSupportConfigProvider));
}
