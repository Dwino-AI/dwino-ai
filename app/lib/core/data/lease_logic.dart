import 'package:dwino_ai/core/data/models/session_models.dart';

/// How long a lease lives after it is written or renewed. The holder renews every 30 seconds.
const Duration kLeaseTtl = Duration(seconds: 90);
const Duration kLeaseRenewEvery = Duration(seconds: 30);

/// The rules accept an `expiresAt` at most this far after the server time of the write.
const Duration kLeaseMaxAhead = Duration(seconds: 120);

sealed class LeaseOutcome {
  const LeaseOutcome();
}

final class LeaseGranted extends LeaseOutcome {
  final Lease lease;
  const LeaseGranted(this.lease);
}

final class LeaseHeld extends LeaseOutcome {
  final Lease holder;
  const LeaseHeld(this.holder);
}

/// Pure lease decisions, mirrored by the Security_Rules (`holdsLease`). All times are server times.
abstract final class LeaseLogic {
  /// A device obtains the lease when none exists, the existing one expired, or it is already the holder's own.
  /// With [takeOver] it takes a live lease of another device as well.
  static LeaseOutcome acquire({
    required Lease? current,
    required String deviceId,
    required DateTime serverNow,
    bool takeOver = false,
    Duration ttl = kLeaseTtl,
  }) {
    final free = current == null || !current.isLiveAt(serverNow) || current.deviceId == deviceId;
    if (!free && !takeOver) return LeaseHeld(current);
    return LeaseGranted(Lease(deviceId: deviceId, expiresAt: serverNow.add(ttl)));
  }

  /// Renewal succeeds only for the current holder whose lease is still live. After expiry another device may have
  /// taken it, so the old holder must re-acquire instead.
  static LeaseOutcome renew({
    required Lease? current,
    required String deviceId,
    required DateTime serverNow,
    Duration ttl = kLeaseTtl,
  }) {
    if (current != null && current.deviceId == deviceId && current.isLiveAt(serverNow)) {
      return LeaseGranted(Lease(deviceId: deviceId, expiresAt: serverNow.add(ttl)));
    }
    return acquire(current: current, deviceId: deviceId, serverNow: serverNow, ttl: ttl);
  }

  /// The rule `holdsLease`: an event write is accepted only from the device with a live lease.
  static bool canWriteEvents(Lease? lease, String deviceId, DateTime serverNow) =>
      lease != null && lease.deviceId == deviceId && lease.isLiveAt(serverNow);
}
