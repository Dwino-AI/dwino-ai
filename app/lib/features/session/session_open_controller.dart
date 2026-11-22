// Opening a session: load it, take the writer lease, keep it alive and release it (Requirement 19, 18.5).
import 'dart:async';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/lease_logic.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/core/services/device_id.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/session/session_open_controller.g.dart';

enum SessionLoad { loading, ready, notFound, failed }

/// Whether this device may write the session.
enum LeaseStatus {
  /// Not decided yet, or released while the app is in the background.
  none,

  /// This device holds the lease: it may write.
  holding,

  /// Another device holds a live lease: the session is read-only, with a take-over action.
  heldByOther,

  /// This device held the lease and another device took it: read-only, with the reason shown.
  takenOver,

  /// The lease could not be reached (offline): read-only until a retry succeeds.
  unreachable,
}

class SessionOpenState {
  final SessionLoad load;
  final Versioned<TutorSession>? session;
  final LeaseStatus lease;
  const SessionOpenState({this.load = SessionLoad.loading, this.session, this.lease = LeaseStatus.none});

  TutorSession? get value => session?.valueOrNull;

  /// A session of a newer app version, or one the lease does not allow, is read-only.
  bool get readOnly => session == null || session!.isForward || lease != LeaseStatus.holding;

  bool get needsUpdate => session?.isForward ?? false;

  SessionOpenState copyWith({SessionLoad? load, Versioned<TutorSession>? session, LeaseStatus? lease}) =>
      SessionOpenState(load: load ?? this.load, session: session ?? this.session, lease: lease ?? this.lease);
}

@riverpod
class SessionOpen extends _$SessionOpen {
  Timer? _renew;
  AppLifecycleListener? _lifecycle;
  bool _disposed = false;
  bool _holdingNow = false;
  late final SessionRepository _sessions;
  late final String _device;

  @override
  SessionOpenState build(String workspaceId, String sessionId) {
    _sessions = ref.watch(sessionRepositoryProvider);
    _device = ref.watch(deviceIdProvider);
    _lifecycle = AppLifecycleListener(
      // Background: release best effort and stop renewing. Foreground: take the lease again (Requirement 34, lifecycle).
      onInactive: () => unawaited(_release()),
      onPause: () => unawaited(_release()),
      onResume: () => unawaited(_acquire()),
    );
    ref.onDispose(() {
      _disposed = true;
      _renew?.cancel();
      _lifecycle?.dispose();
      if (_holdingNow) unawaited(_sessions.releaseLease(sessionId, _device).catchError((_) {}));
    });
    unawaited(_load());
    return const SessionOpenState();
  }

  void _set(SessionOpenState next) {
    if (_disposed) return;
    _holdingNow = next.lease == LeaseStatus.holding;
    state = next;
  }

  Future<void> _load() async {
    final uid = ref.read(currentUidProvider);
    try {
      final session = await _sessions.get(sessionId);
      // A session of another owner or Workspace looks like a missing one and reveals nothing about it.
      final foreign = switch (session) {
        null => true,
        Current<TutorSession>(:final value) => value.ownerId != uid || value.workspaceId != workspaceId,
        Forward<TutorSession>(:final raw) => raw['ownerId'] != uid || raw['workspaceId'] != workspaceId,
      };
      if (session == null || foreign) return _set(const SessionOpenState(load: SessionLoad.notFound));
      _set(SessionOpenState(load: SessionLoad.ready, session: session));
      if (session.isForward) return; // read-only with an update prompt, never written (Requirement 16.3)
      await _acquire();
    } catch (_) {
      _set(const SessionOpenState(load: SessionLoad.failed));
    }
  }

  Future<void> _acquire() async {
    if (_disposed || state.session == null || state.session!.isForward) return;
    try {
      await _sessions.acquireLease(sessionId, _device);
      _holding();
    } on LeaseHeldException {
      _set(state.copyWith(lease: LeaseStatus.heldByOther));
    } catch (_) {
      _set(state.copyWith(lease: LeaseStatus.unreachable));
    }
  }

  void _holding() {
    _set(state.copyWith(lease: LeaseStatus.holding));
    _renew?.cancel();
    // Renewed every 30 s, expiring 90 s after the last renewal (Requirement 19.2).
    _renew = Timer.periodic(kLeaseRenewEvery, (_) => unawaited(_renewLease()));
  }

  Future<void> _renewLease() async {
    try {
      await _sessions.renewLease(sessionId, _device);
    } on LeaseHeldException {
      _renew?.cancel();
      _set(state.copyWith(lease: LeaseStatus.takenOver));
    } catch (_) {
      // Offline: keep trying; the lease expires on its own if the device never comes back.
    }
  }

  Future<void> _release() async {
    _renew?.cancel();
    if (state.lease != LeaseStatus.holding) return;
    _set(state.copyWith(lease: LeaseStatus.none));
    try {
      await _sessions.releaseLease(sessionId, _device);
    } catch (_) {}
  }

  /// Takes the lease from the device that holds it.
  Future<void> takeOver() async {
    try {
      await _sessions.takeOverLease(sessionId, _device);
      _holding();
    } catch (_) {
      _set(state.copyWith(lease: LeaseStatus.unreachable));
    }
  }

  /// Tries again after [LeaseStatus.unreachable] or [LeaseStatus.heldByOther].
  Future<void> retry() => _acquire();
}
