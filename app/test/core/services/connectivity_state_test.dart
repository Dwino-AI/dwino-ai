import 'package:dwino_ai/core/services/connectivity_state.dart';
import 'package:flutter_test/flutter_test.dart';

const cache = SyncMetadata(fromCache: true, hasPendingWrites: false);
const server = SyncMetadata(fromCache: false, hasPendingWrites: false);
const cachePending = SyncMetadata(fromCache: true, hasPendingWrites: true);

void main() {
  test('a fresh tracker trusts the link', () {
    expect(ConnectivityTracker().state.canUseCloud, isTrue);
  });

  test('a cache snapshot before any server snapshot says nothing: it is how a listener starts', () {
    final t = ConnectivityTracker();
    expect(t.onSnapshot(cache).canUseCloud, isTrue);
  });

  test('a cache snapshot after a server snapshot means the server was lost, even with the link up', () {
    final t = ConnectivityTracker();
    t.onSnapshot(server);
    final lost = t.onSnapshot(cache);
    expect(lost.linkUp, isTrue);
    expect(lost.serverUnreachable, isTrue);
    expect(lost.canUseCloud, isFalse);
    expect(t.onSnapshot(server).canUseCloud, isTrue);
  });

  test('no link disables cloud actions, and the link coming back trusts it again until the next snapshot', () {
    final t = ConnectivityTracker();
    t.onSnapshot(server);
    t.onSnapshot(cache);
    expect(t.onLink(false).canUseCloud, isFalse);
    final back = t.onLink(true);
    expect(back.canUseCloud, isTrue);
    expect(t.onSnapshot(cache).canUseCloud, isTrue, reason: 'the cache snapshot before the reconnect is not a loss');
  });

  test('pending writes are reported and clear when the server acknowledges them', () {
    final t = ConnectivityTracker();
    expect(t.onSnapshot(cachePending).hasPendingWrites, isTrue);
    expect(t.onSnapshot(server).hasPendingWrites, isFalse);
  });

  test('a reset (another user, no listener) forgets the server state', () {
    final t = ConnectivityTracker();
    t.onSnapshot(server);
    t.onSnapshot(cache);
    expect(t.onListenerReset().canUseCloud, isTrue);
  });

  test('states compare by value', () {
    expect(const ConnectivityState(), const ConnectivityState());
    expect(const ConnectivityState(linkUp: false), isNot(const ConnectivityState()));
  });
}
