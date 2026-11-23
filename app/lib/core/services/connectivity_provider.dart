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

/// Whether cloud actions may run: the link is up and Firestore still reaches the server. Offline, cloud calls,
/// settlement and search sync are disabled and the screens show the offline banner (Requirement 34.3).
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) {
  final controller = StreamController<bool>();
  ref.listen(connectivityStateProvider, (_, next) {
    final state = next.value;
    if (state != null && !controller.isClosed) controller.add(state.canUseCloud);
  }, fireImmediately: true);
  ref.onDispose(() => unawaited(controller.close()));
  return controller.stream.distinct();
}

/// Writes are queued and not acknowledged by the server yet.
@Riverpod(keepAlive: true)
bool hasPendingWrites(Ref ref) =>
    ref.watch(connectivityStateProvider.select((s) => s.value?.hasPendingWrites ?? false));
