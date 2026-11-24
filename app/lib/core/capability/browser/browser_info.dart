// Input of the browser gate. Plain data, no framework imports.

/// What the web adapter reads from the browser. All fields may be empty (an unusual or absent user agent).
class BrowserInfo {
  /// `navigator.userAgent`.
  final String userAgent;

  /// `navigator.userAgentData.brands` as brand to version (Chromium only, empty elsewhere). The version is
  /// usually just the major.
  final Map<String, String> brands;

  /// `navigator.userAgentData.platform`, or an empty string when absent.
  final String platform;

  /// `navigator.maxTouchPoints`, used to tell iPadOS in desktop mode from a Mac.
  final int maxTouchPoints;

  const BrowserInfo({required this.userAgent, this.brands = const {}, this.platform = '', this.maxTouchPoints = 0});
}
