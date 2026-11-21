/// Human-readable size with binary units, one decimal for MB and above. Pure.
String formatBytes(num bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return unit < 2 ? '${value.round()} ${units[unit]}' : '${value.toStringAsFixed(1)} ${units[unit]}';
}

/// `1:05` or `12 s`, for the time left.
String formatRemaining(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds < 1 ? 1 : d.inSeconds} s';
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '${d.inMinutes}:$s';
}
