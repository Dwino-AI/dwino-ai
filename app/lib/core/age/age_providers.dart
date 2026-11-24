import 'package:dwino_ai/core/services/server_clock_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/age/age_providers.g.dart';

/// The one clock every age decision reads (UTC). Tests override it.
@Riverpod(keepAlive: true)
DateTime Function() ageClock(Ref ref) =>
    () => ref.read(serverClockProvider).now().toUtc();
