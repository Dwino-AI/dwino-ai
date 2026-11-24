final _softwareAdapter = RegExp('fallback|swiftshader|llvmpipe|software|lavapipe', caseSensitive: false);

/// True when a WebGPU adapter is a hardware adapter. Fallback flags (`adapter.info.isFallbackAdapter` or the
/// deprecated `adapter.isFallbackAdapter`) or a software renderer name in vendor, architecture or description
/// make it unavailable. Empty strings never match.
bool isHardwareWebGpuAdapter({
  bool infoIsFallback = false,
  bool adapterIsFallback = false,
  String vendor = '',
  String architecture = '',
  String description = '',
}) {
  if (infoIsFallback || adapterIsFallback) return false;
  return ![vendor, architecture, description].any(_softwareAdapter.hasMatch);
}
