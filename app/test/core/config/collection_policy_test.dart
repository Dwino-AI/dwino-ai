import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const prod = AppConfig.production();
  const staging = AppConfig.staging();
  const dev = AppConfig.dev();

  test('production collects only after consent', () {
    expect(CollectionPolicy.resolve(prod, const StoredConsent()).analytics, isFalse);
    expect(CollectionPolicy.resolve(prod, const StoredConsent(analytics: true)).crashlytics, isTrue);
  });

  test('minors and explicit refusals disable everything in every environment', () {
    for (final c in [prod, staging, dev]) {
      for (final consent in [
        const StoredConsent(analytics: true, blockedForMinor: true),
        const StoredConsent(analytics: false),
      ]) {
        final p = CollectionPolicy.resolve(c, consent);
        expect(p.analytics || p.crashlytics, isFalse);
      }
    }
  });

  test('staging collects by default and dev has analytics off', () {
    expect(CollectionPolicy.resolve(staging, const StoredConsent()).analytics, isTrue);
    expect(CollectionPolicy.resolve(dev, const StoredConsent()).analytics, isFalse);
  });

  test('only dev and staging use the App Check debug provider', () {
    expect(dev.useAppCheckDebugProvider, isTrue);
    expect(staging.useAppCheckDebugProvider, isTrue);
    expect(prod.useAppCheckDebugProvider, isFalse);
  });

  test('remote config fetch intervals per environment', () {
    expect(dev.remoteConfigMinFetchInterval, Duration.zero);
    expect(staging.remoteConfigMinFetchInterval, const Duration(minutes: 15));
    expect(prod.remoteConfigMinFetchInterval, const Duration(hours: 3));
  });

  test('ServerClock applies the sampled offset and flags large skew', () {
    final t = DateTime.utc(2026, 1, 1, 12);
    final clock = ServerClock(deviceNow: () => t);
    clock.sample(
      serverTime: t.add(const Duration(minutes: 10)),
      requestSentAt: t,
      responseReceivedAt: t.add(const Duration(seconds: 2)),
    );
    expect(clock.offset, const Duration(minutes: 10) - const Duration(seconds: 1));
    expect(clock.isSkewed, isTrue);
    expect(clock.now().isAfter(t), isTrue);
    expect(clock.toDeviceTime(clock.now()), t);
  });
}
