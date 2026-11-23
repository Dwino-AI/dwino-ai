import 'package:dwino_ai/core/data/lease_logic.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

enum _Op { acquire, renew, takeOver, advance, advancePastExpiry }

void main() {
  final start = DateTime.utc(2026, 1, 1);
  const devices = ['A', 'B', 'C'];

  // Feature: dwino-ai-platform, Property 61: Writer lease exclusivity
  property('Feature: dwino-ai-platform, Property 61: At most one device is the writer at any instant', () {
    forAll(
      list(
        combine3(constantFrom(_Op.values), constantFrom(devices), integer(min: 1, max: 100)),
        minLength: 1,
        maxLength: 40,
      ),
      (ops) {
        Lease? lease;
        var now = start;
        for (final (op, device, seconds) in ops) {
          switch (op) {
            case _Op.advance:
              now = now.add(Duration(seconds: seconds));
            case _Op.advancePastExpiry:
              now = now.add(kLeaseTtl + Duration(seconds: seconds));
            case _Op.acquire || _Op.renew || _Op.takeOver:
              final before = lease;
              final outcome = switch (op) {
                _Op.renew => LeaseLogic.renew(current: lease, deviceId: device, serverNow: now),
                _ => LeaseLogic.acquire(current: lease, deviceId: device, serverNow: now, takeOver: op == _Op.takeOver),
              };
              switch (outcome) {
                case LeaseGranted(lease: final granted):
                  lease = granted;
                  expect(granted.deviceId, device);
                  // The write stays within what the rules accept.
                  expect(granted.expiresAt.difference(now) <= kLeaseMaxAhead, isTrue);
                  // A live lease of another device is only taken over on request.
                  if (before != null && before.isLiveAt(now) && before.deviceId != device) {
                    expect(op, _Op.takeOver);
                  }
                case LeaseHeld(:final holder):
                  expect(holder, before);
                  expect(holder.isLiveAt(now), isTrue);
                  expect(holder.deviceId, isNot(device));
              }
          }
          final writers = [
            for (final d in devices)
              if (LeaseLogic.canWriteEvents(lease, d, now)) d,
          ];
          expect(writers.length, lessThanOrEqualTo(1));
          // A device that is not the holder, or whose lease expired, is rejected.
          if (lease == null || !lease.isLiveAt(now)) expect(writers, isEmpty);
        }
      },
    );
  });

  property('Feature: dwino-ai-platform, Property 61: An expired lease can be acquired by any device', () {
    forAll(combine3(constantFrom(devices), constantFrom(devices), integer(min: 0, max: 3600)), (v) {
      final (holder, other, extra) = v;
      final lease = Lease(deviceId: holder, expiresAt: start.add(kLeaseTtl));
      final now = start.add(kLeaseTtl).add(Duration(seconds: extra));
      final outcome = LeaseLogic.acquire(current: lease, deviceId: other, serverNow: now);
      expect(outcome, isA<LeaseGranted>());
      expect(LeaseLogic.canWriteEvents(lease, holder, now), isFalse);
    });
  });

  test('a renewal by the holder extends the lease and a late renewal after takeover is refused', () {
    final first = (LeaseLogic.acquire(current: null, deviceId: 'A', serverNow: start) as LeaseGranted).lease;
    final renewed = LeaseLogic.renew(current: first, deviceId: 'A', serverNow: start.add(const Duration(seconds: 30)));
    expect((renewed as LeaseGranted).lease.expiresAt, start.add(const Duration(seconds: 120)));

    final taken = (LeaseLogic.acquire(
      current: renewed.lease,
      deviceId: 'B',
      serverNow: start.add(const Duration(seconds: 40)),
      takeOver: true,
    ) as LeaseGranted).lease;
    expect(
      LeaseLogic.renew(current: taken, deviceId: 'A', serverNow: start.add(const Duration(seconds: 50))),
      isA<LeaseHeld>(),
    );
  });

  test('device without a lease or with an expired one cannot write events', () {
    expect(LeaseLogic.canWriteEvents(null, 'A', start), isFalse);
    final lease = Lease(deviceId: 'A', expiresAt: start.add(const Duration(seconds: 10)));
    expect(LeaseLogic.canWriteEvents(lease, 'A', start), isTrue);
    expect(LeaseLogic.canWriteEvents(lease, 'A', start.add(const Duration(seconds: 10))), isFalse);
    expect(LeaseLogic.canWriteEvents(lease, 'B', start), isFalse);
  });
}
