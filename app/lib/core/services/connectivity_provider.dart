import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/services/connectivity_provider.g.dart';

/// Whether the device has a network connection. It reports the link, not reachability of Firebase: a request can
/// still fail, and callers treat that as offline too.
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) async* {
  final connectivity = Connectivity();
  bool isOnline(List<ConnectivityResult> r) => r.any((c) => c != ConnectivityResult.none);
  yield isOnline(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(isOnline).distinct();
}
