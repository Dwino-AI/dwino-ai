// Pure user agent parser for the browser gate. No framework imports. Never throws.

import 'browser_info.dart';

/// Browser family recognized by [parseBrowser].
enum BrowserFamily {
  chrome,

  /// Chromium based browser other than Chrome and Edge (Brave, Opera, Samsung Internet, Vivaldi). Compared by its
  /// `Chrome/` token against the Chrome minimum.
  chromium,
  edge,
  firefox,

  /// Safari on macOS (`Version/` token).
  safari,

  /// Any browser on iOS or iPadOS. They all use WebKit, so [ParsedBrowser.version] is the iOS version.
  iosWebKit,
  unknown,
}

/// Platform of a WebKit browser.
enum WebkitPlatform { ios, macos }

/// Result of [parseBrowser].
class ParsedBrowser {
  final BrowserFamily family;

  /// Version string (for example `157.0.8103.79`, or `18.2` for the iOS version). Empty for [BrowserFamily.unknown].
  final String version;

  /// Set for [BrowserFamily.safari] and [BrowserFamily.iosWebKit].
  final WebkitPlatform? platform;

  const ParsedBrowser(this.family, this.version, [this.platform]);

  static const unknown = ParsedBrowser(BrowserFamily.unknown, '');

  @override
  String toString() => 'ParsedBrowser($family, $version, $platform)';
}

const _ver = r'(\d+(?:\.\d+)*)';
final _edge = RegExp('\\bEdg(?:A)?/$_ver');
final _firefox = RegExp('\\bFirefox/$_ver');
final _iosToken = RegExp(r'\b(?:CriOS|FxiOS|EdgiOS|OPiOS)/');
final _iosDevice = RegExp(r'\b(?:iPhone|iPad|iPod)\b');
final _iosVersion = RegExp(r'\bOS (\d+)_(\d+)(?:_(\d+))?');
final _chrome = RegExp('\\bChrome/$_ver');
final _versionToken = RegExp('\\bVersion/$_ver');
final _chromiumToken = RegExp(r'\bChromium/');

String? _brandMajor(Map<String, String> brands, List<String> names) {
  for (final name in names) {
    final v = brands[name];
    if (v == null) continue;
    final m = RegExp(r'^\s*(\d+)').firstMatch(v);
    if (m != null) return v.trim();
  }
  return null;
}

/// Parses [info] into a browser family and version. First match wins: Edge, Firefox, iOS WebKit, Chromium, Safari,
/// everything else is [BrowserFamily.unknown]. A token that does not parse as a version gives `unknown`.
ParsedBrowser parseBrowser(BrowserInfo info) {
  try {
    return _parse(info);
  } catch (_) {
    return ParsedBrowser.unknown;
  }
}

ParsedBrowser _parse(BrowserInfo info) {
  final ua = info.userAgent;
  if (ua.trim().isEmpty) return ParsedBrowser.unknown;

  // 1. Edge. `EdgiOS/` does not match and falls to the iOS rule.
  final edge = _edge.firstMatch(ua);
  if (edge != null) {
    final brand = _brandMajor(info.brands, const ['Microsoft Edge']);
    return ParsedBrowser(BrowserFamily.edge, brand ?? edge.group(1)!);
  }

  // 2. Firefox on desktop and Android. `FxiOS/` does not match.
  final firefox = _firefox.firstMatch(ua);
  if (firefox != null) return ParsedBrowser(BrowserFamily.firefox, firefox.group(1)!);

  final chrome = _chrome.firstMatch(ua);

  // 3 and 6. WebKit on iOS or iPadOS: the engine version is the OS version.
  final isIosDevice = _iosDevice.hasMatch(ua);
  final isIosToken = _iosToken.hasMatch(ua);
  final isIpadAsMac = chrome == null && ua.contains('Macintosh') && info.maxTouchPoints > 1;
  if (isIosDevice || isIosToken || isIpadAsMac) {
    final os = _iosVersion.firstMatch(ua);
    if (os != null) {
      return ParsedBrowser(BrowserFamily.iosWebKit, '${os.group(1)}.${os.group(2)}', WebkitPlatform.ios);
    }
    // iPadOS in desktop mode freezes the OS token, but `Version/` is the real Safari version.
    final v = _versionToken.firstMatch(ua);
    if (v != null) return ParsedBrowser(BrowserFamily.iosWebKit, v.group(1)!, WebkitPlatform.ios);
    return ParsedBrowser.unknown;
  }

  // 4. Chrome and every Chromium browser that keeps the `Chrome/` token.
  if (chrome != null) {
    final brand = _brandMajor(info.brands, const ['Google Chrome', 'Chromium']);
    final isChrome =
        !ua.contains('OPR/') &&
        !ua.contains('SamsungBrowser/') &&
        !ua.contains('Vivaldi/') &&
        !info.brands.keys.any((b) => b == 'Brave' || b == 'Opera' || b == 'Samsung Internet' || b == 'Vivaldi');
    return ParsedBrowser(isChrome ? BrowserFamily.chrome : BrowserFamily.chromium, brand ?? chrome.group(1)!);
  }

  // 5. Safari: `Version/` token, never the frozen `Safari/` token.
  if (ua.contains('Safari/') && !_chromiumToken.hasMatch(ua)) {
    final v = _versionToken.firstMatch(ua);
    if (v != null) return ParsedBrowser(BrowserFamily.safari, v.group(1)!, WebkitPlatform.macos);
  }

  // 7. Anything else.
  return ParsedBrowser.unknown;
}
