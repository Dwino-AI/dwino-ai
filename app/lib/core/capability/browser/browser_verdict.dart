// Pure browser gate. No framework imports and no probe input: only the browser name and version decide.

import '../../remote_config/config_types.dart';
import 'browser_info.dart';
import 'browser_parser.dart';
import 'version_compare.dart';

/// Result of [evaluateBrowser].
sealed class BrowserVerdict {
  const BrowserVerdict();
}

/// Native, or a known browser at or above its minimum.
final class BrowserSupported extends BrowserVerdict {
  const BrowserSupported();
}

/// A recognized browser below its minimum. [browser] is the `cfg_browser_support` key (`chrome`, `edge`,
/// `firefox`), [version] the detected version.
final class BrowserUnsupported extends BrowserVerdict {
  final String browser;
  final String version;
  const BrowserUnsupported(this.browser, this.version);
}

/// WebKit below the Safari minimum: the app is not blocked, only tutor sessions are unavailable.
final class BrowserWebkitTutorUnavailable extends BrowserVerdict {
  final WebkitPlatform platform;
  const BrowserWebkitTutorUnavailable(this.platform);
}

/// Not recognized, spoofed or undeterminable: not blocked, a dismissible warning is shown.
final class BrowserUnknown extends BrowserVerdict {
  const BrowserUnknown();
}

bool _meetsMinimum(BrowserFamily family, String version, String minimum) {
  final reduced = family == BrowserFamily.chrome || family == BrowserFamily.chromium || family == BrowserFamily.edge;
  if (reduced && hasZeroMinor(minimum)) {
    // The reduced user agent zeroes minor, build and patch, so only the major is trusted.
    return compareVersions(majorOf(version), majorOf(minimum)) >= 0;
  }
  return compareVersions(version, minimum) >= 0;
}

/// Decides the unsupported-browser screen from the parsed browser and `cfg_browser_support` only.
BrowserVerdict evaluateBrowser(BrowserInfo info, BrowserSupportConfig config) {
  final parsed = parseBrowser(info);
  final mins = config.minVersions;

  BrowserVerdict byKey(String key) {
    final minimum = mins[key];
    if (minimum == null || _meetsMinimum(parsed.family, parsed.version, minimum)) return const BrowserSupported();
    return BrowserUnsupported(key, parsed.version);
  }

  switch (parsed.family) {
    case BrowserFamily.chrome:
    case BrowserFamily.chromium:
      return byKey('chrome');
    case BrowserFamily.edge:
      return byKey('edge');
    case BrowserFamily.firefox:
      return byKey('firefox');
    case BrowserFamily.safari:
    case BrowserFamily.iosWebKit:
      final minimum = mins['safari'];
      if (minimum == null || _meetsMinimum(parsed.family, parsed.version, minimum)) {
        return const BrowserSupported();
      }
      return BrowserWebkitTutorUnavailable(parsed.platform ?? WebkitPlatform.ios);
    case BrowserFamily.unknown:
      return const BrowserUnknown();
  }
}
