/// Estimates the offset between the device clock and server time.
///
/// Countdowns, reset times and lease expiry use [now]; device time is for display only.
class ServerClock {
  /// Offset beyond which displayed times must apply the estimate.
  static const skewThreshold = Duration(minutes: 5);

  final DateTime Function() _deviceNow;
  Duration _offset = Duration.zero;

  ServerClock({DateTime Function()? deviceNow}) : _deviceNow = deviceNow ?? DateTime.now;

  /// `serverTime - deviceTime`, zero until the first sample.
  Duration get offset => _offset;

  bool get isSkewed => _offset.abs() > skewThreshold;

  /// Estimated current server time.
  DateTime now() => _deviceNow().add(_offset);

  /// Records a sample. The server time is assumed to be taken at the midpoint of the round trip.
  void sample({required DateTime serverTime, required DateTime requestSentAt, required DateTime responseReceivedAt}) {
    final roundTrip = responseReceivedAt.difference(requestSentAt);
    final deviceAtServerTime = requestSentAt.add(Duration(microseconds: roundTrip.inMicroseconds ~/ 2));
    _offset = serverTime.difference(deviceAtServerTime);
  }

  /// Converts a server instant to the device timeline (for countdown display).
  DateTime toDeviceTime(DateTime serverInstant) => serverInstant.subtract(_offset);
}
