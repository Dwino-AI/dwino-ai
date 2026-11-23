// What the app knows about its connection (Requirement 34): the platform's link and the Firestore snapshot metadata
// (`isFromCache`, `hasPendingWrites`). Pure Dart.

/// The metadata of a Firestore listener on a document that is always watched.
class SyncMetadata {
  final bool fromCache;
  final bool hasPendingWrites;
  const SyncMetadata({required this.fromCache, required this.hasPendingWrites});
}

class ConnectivityState {
  /// The device has a network link. It does not prove that Firestore is reachable.
  final bool linkUp;

  /// Firestore served the last snapshot from its cache after it had served one from the server: the server was
  /// reached and then lost, although the link looks up.
  final bool serverUnreachable;

  /// Writes are queued and not acknowledged by the server yet.
  final bool hasPendingWrites;

  const ConnectivityState({this.linkUp = true, this.serverUnreachable = false, this.hasPendingWrites = false});

  /// Cloud calls, settlement and search sync need the server: they are disabled when this is false and the screens
  /// show the offline banner.
  bool get canUseCloud => linkUp && !serverUnreachable;

  @override
  bool operator ==(Object other) =>
      other is ConnectivityState &&
      other.linkUp == linkUp &&
      other.serverUnreachable == serverUnreachable &&
      other.hasPendingWrites == hasPendingWrites;

  @override
  int get hashCode => Object.hash(linkUp, serverUnreachable, hasPendingWrites);
}

/// Folds link changes and snapshot metadata into a [ConnectivityState].
///
/// The first snapshot of a listener often comes from the cache, so a cache snapshot alone proves nothing. Only a
/// cache snapshot after a server snapshot means the server was lost. When the link comes back the tracker trusts it
/// again until the next snapshot says otherwise.
class ConnectivityTracker {
  bool _linkUp = true;
  bool _reachedServer = false;
  bool _unreachable = false;
  bool _pending = false;

  ConnectivityState get state =>
      ConnectivityState(linkUp: _linkUp, serverUnreachable: _unreachable, hasPendingWrites: _pending);

  ConnectivityState onLink(bool up) {
    if (up && !_linkUp) {
      _reachedServer = false;
      _unreachable = false;
    }
    _linkUp = up;
    return state;
  }

  ConnectivityState onSnapshot(SyncMetadata metadata) {
    _pending = metadata.hasPendingWrites;
    if (!metadata.fromCache) {
      _reachedServer = true;
      _unreachable = false;
    } else if (_reachedServer) {
      _unreachable = true;
    }
    return state;
  }

  /// The metadata listener was replaced (another user, or the stream ended).
  ConnectivityState onListenerReset() {
    _reachedServer = false;
    _unreachable = false;
    _pending = false;
    return state;
  }
}
