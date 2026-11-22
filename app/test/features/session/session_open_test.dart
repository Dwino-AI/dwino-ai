import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/device_id.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/session/session_open_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_session_repository.dart';

Future<(ProviderContainer, FakeSessionRepository, String)> _setup({String? uid = 'u1'}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = FakeSessionRepository();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionRepositoryProvider.overrideWithValue(repo),
      currentUidProvider.overrideWithValue(uid),
    ],
  );
  addTearDown(container.dispose);
  return (container, repo, container.read(deviceIdProvider));
}

Future<SessionOpenState> _settled(ProviderContainer c, String workspaceId, String id) async {
  final provider = sessionOpenProvider(workspaceId, id);
  c.listen(provider, (_, _) {});
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
    final s = c.read(provider);
    if (s.load != SessionLoad.loading && s.lease != LeaseStatus.none) return s;
    if (s.load == SessionLoad.notFound || s.load == SessionLoad.failed || s.needsUpdate) return s;
  }
  return c.read(provider);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('opening a free session takes the lease and may write', () async {
    final (c, repo, device) = await _setup();
    repo.seed('s1');
    final s = await _settled(c, 'p-u1', 's1');
    expect(s.load, SessionLoad.ready);
    expect(s.lease, LeaseStatus.holding);
    expect(s.readOnly, isFalse);
    expect(repo.leaseOf('s1')!.deviceId, device);
  });

  test('a live lease of another device opens it read-only, and take over makes it writable', () async {
    final (c, repo, device) = await _setup();
    repo.seed(
      's1',
      lease: Lease(deviceId: 'other', expiresAt: repo.now.add(const Duration(seconds: 60))),
    );
    final s = await _settled(c, 'p-u1', 's1');
    expect(s.lease, LeaseStatus.heldByOther);
    expect(s.readOnly, isTrue);

    await c.read(sessionOpenProvider('p-u1', 's1').notifier).takeOver();
    expect(c.read(sessionOpenProvider('p-u1', 's1')).lease, LeaseStatus.holding);
    expect(repo.leaseOf('s1')!.deviceId, device);
  });

  test('an expired lease of another device is simply taken', () async {
    final (c, repo, _) = await _setup();
    repo.seed(
      's1',
      lease: Lease(deviceId: 'other', expiresAt: repo.now.subtract(const Duration(seconds: 1))),
    );
    expect((await _settled(c, 'p-u1', 's1')).lease, LeaseStatus.holding);
  });

  test('a session of another owner, another Workspace or a missing id looks the same: not found', () async {
    final (c, repo, _) = await _setup();
    repo.seed('theirs', ownerId: 'u2');
    repo.seed('elsewhere', workspaceId: 'p-other');
    for (final id in ['theirs', 'elsewhere', 'missing']) {
      final s = await _settled(c, 'p-u1', id);
      expect(s.load, SessionLoad.notFound, reason: id);
      expect(s.session, isNull);
    }
    expect(repo.calls, isNot(contains('acquire')));
  });

  test('a session of a newer app version is read-only and the lease is never touched', () async {
    final (c, repo, _) = await _setup();
    repo.forward['f1'] = {'id': 'f1', 'ownerId': 'u1', 'workspaceId': 'p-u1', 'title': 'Future'};
    final s = await _settled(c, 'p-u1', 'f1');
    expect(s.needsUpdate, isTrue);
    expect(s.readOnly, isTrue);
    expect(repo.calls, isNot(contains('acquire')));
  });

  test('offline the lease is unreachable and the session stays read-only; retry works once online', () async {
    final (c, repo, _) = await _setup();
    repo.seed('s1');
    repo.offline = true;
    final s = await _settled(c, 'p-u1', 's1');
    expect(s.lease, LeaseStatus.unreachable);
    expect(s.readOnly, isTrue);
    repo.offline = false;
    await c.read(sessionOpenProvider('p-u1', 's1').notifier).retry();
    expect(c.read(sessionOpenProvider('p-u1', 's1')).lease, LeaseStatus.holding);
  });

  test('the lease is renewed every 30 s and a takeover by another device is noticed', () async {
    final (c, repo, device) = await _setup();
    repo.seed('s1');
    fakeAsync((async) {
      final provider = sessionOpenProvider('p-u1', 's1');
      c.listen(provider, (_, _) {});
      async.flushMicrotasks();
      expect(c.read(provider).lease, LeaseStatus.holding);

      async.elapse(const Duration(seconds: 31));
      expect(repo.calls.where((x) => x == 'renew'), hasLength(1));
      async.elapse(const Duration(seconds: 30));
      expect(repo.calls.where((x) => x == 'renew'), hasLength(2));

      // Another device takes over; the next renewal fails and the session becomes read-only with the reason.
      repo.now = repo.now.add(const Duration(seconds: 1));
      repo.sessions['s1'] = TutorSession(
        id: 's1',
        workspaceId: 'p-u1',
        ownerId: 'u1',
        title: 'Session',
        lease: Lease(deviceId: 'other', expiresAt: repo.now.add(const Duration(seconds: 90))),
      );
      async.elapse(const Duration(seconds: 30));
      expect(c.read(provider).lease, LeaseStatus.takenOver);
      expect(c.read(provider).readOnly, isTrue);
      final renewals = repo.calls.where((x) => x == 'renew').length;
      async.elapse(const Duration(minutes: 2));
      expect(repo.calls.where((x) => x == 'renew'), hasLength(renewals)); // no more renewals
      expect(device, isNotEmpty);
    });
  });

  test('going to the background releases the lease and returning takes it again', () async {
    final (c, repo, device) = await _setup();
    repo.seed('s1');
    await _settled(c, 'p-u1', 's1');
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sessionOpenProvider('p-u1', 's1')).lease, LeaseStatus.none);
    expect(repo.leaseOf('s1')!.isLiveAt(repo.now), isFalse);

    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(sessionOpenProvider('p-u1', 's1')).lease, LeaseStatus.holding);
    expect(repo.leaseOf('s1')!.deviceId, device);
  });

  test('closing the screen releases the lease', () async {
    final (c, repo, _) = await _setup();
    repo.seed('s1');
    final sub = c.listen(sessionOpenProvider('p-u1', 's1'), (_, _) {});
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(c.read(sessionOpenProvider('p-u1', 's1')).lease, LeaseStatus.holding);
    sub.close();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repo.calls, contains('release'));
    expect(repo.leaseOf('s1')!.isLiveAt(repo.now), isFalse);
  });
}
