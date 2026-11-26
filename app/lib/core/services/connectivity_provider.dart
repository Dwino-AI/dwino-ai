import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/connectivity_state.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/services/connectivity_provider.g.dart';

/// The platform's network link combined with the Firestore snapshot metadata of the signed-in user (Requirement
/// 34): whether the server is reachable and whether writes are waiting.
@Riverpod(keepAlive: true)
Stream<ConnectivityState> connectivityState(Ref ref) async* {
  final tracker = ConnectivityTracker();
  final controller = StreamController<ConnectivityState>();
  final connectivity = Connectivity();
  bool isUp(List<ConnectivityResult> r) => r.any((c) => c != ConnectivityResult.none);

  final subscriptions = <StreamSubscription<Object?>>[
    connectivity.onConnectivityChanged.listen((r) => controller.add(tracker.onLink(isUp(r)))),
  ];
  unawaited(
    connectivity.checkConnectivity().then((r) {
      if (!controller.isClosed) controller.add(tracker.onLink(isUp(r)));
    }),
  );
  final uid = ref.watch(currentUidProvider);
  if (uid != null) {
    subscriptions.add(
      ref
          .watch(syncStatusRepositoryProvider)
          .watch(uid)
          .listen(
            (m) => controller.add(tracker.onSnapshot(m)),
            // A listener error (for example a permission change) says nothing about the connection.
            onError: (Object _) {},
          ),
    );
  }
  ref.onDispose(() {
    for (final s in subscriptions) {
      unawaited(s.cancel());
    }
    unawaited(controller.close());
  });
  yield tracker.state;
  yield* controller.stream.distinct();
}

/// How long the connection must stay down before the app reports being offline.
const Duration kOfflineDebounce = Duration(seconds: 2);

/// Whether cloud actions may run: the link is up and Firestore still reaches the server. Offline, cloud calls,
/// settlement and search sync are disabled and the screens show the offline banner (Requirement 34.3).
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) {
  final controller = StreamController<bool>();
  Timer? offlineTimer;
  ref.listen(connectivityStateProvider, (_, next) {
    final state = next.value;
    if (state == null || controller.isClosed) return;
    if (state.canUseCloud) {
      // Back online: show it at once and drop a pending offline switch.
      offlineTimer?.cancel();
      offlineTimer = null;
      controller.add(true);
    } else {
      // On an unstable connection the state flips for a moment. Offline is only reported after it has lasted
      // [kOfflineDebounce] without a break, so the offline banner does not flicker.
      offlineTimer ??= Timer(kOfflineDebounce, () {
        offlineTimer = null;
        if (!controller.isClosed) controller.add(false);
      });
    }
  }, fireImmediately: true);
  ref.onDispose(() {
    offlineTimer?.cancel();
    unawaited(controller.close());
  });
  return controller.stream.distinct();
}

/// Writes are queued and not acknowledged by the server yet.
@Riverpod(keepAlive: true)
bool hasPendingWrites(Ref ref) =>
    ref.watch(connectivityStateProvider.select((s) => s.value?.hasPendingWrites ?? false));
