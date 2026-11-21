import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/server_clock_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/credits/credit_providers.g.dart';

/// The public-beta implementation. It lives as long as the signed-in user, because its in-flight limiter and queued
/// reports belong to that user.
@Riverpod(keepAlive: true)
ClientCreditService clientCreditService(Ref ref) {
  ref.watch(currentUidProvider);
  return ClientCreditService(
    refs: ref.watch(firestoreRefsProvider),
    clock: ref.watch(serverClockProvider),
    pending: PreferencesPendingCallStore(ref.watch(sharedPreferencesProvider)),
    confirmThresholdMicro: () => ref.read(creditsConfigProvider).confirmCostThresholdMicro,
  );
}

/// The Phase S implementation (calls the privileged backend). It does not exist in the public beta.
@Riverpod(keepAlive: true)
CreditService serverCreditService(Ref ref) => throw UnimplementedError('ServerCreditService ships with Phase S');

/// Feature code reads the credit service here and never knows which implementation it gets: the Feature_Flag
/// `serverCredits` selects it (Requirement 52.1).
@Riverpod(keepAlive: true)
CreditService creditService(Ref ref) => ref.watch(flagEnabledProvider(Flag.serverCredits))
    ? ref.watch(serverCreditServiceProvider)
    : ref.watch(clientCreditServiceProvider);
