import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/services/server_clock_provider.g.dart';

/// One clock for the app, updated from server timestamps. Used for leases, countdowns and reset times.
@Riverpod(keepAlive: true)
ServerClock serverClock(Ref ref) => ServerClock();
