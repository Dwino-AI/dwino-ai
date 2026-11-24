import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/age/age_providers.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/features/credits/credit_request_providers.g.dart';

/// The Credit_Request of a Workspace. Auto-disposed with the screens that show it.
@riverpod
Stream<CreditRequest?> creditRequest(Ref ref, String workspaceId) =>
    ref.watch(creditRequestRepositoryProvider).watch(workspaceId);

/// True while the signed-in user is a minor without recorded parental consent.
@riverpod
bool needsParentalConsent(Ref ref) {
  final profile = ref.watch(currentProfileProvider).value?.valueOrNull;
  final birthYear = profile?.birthYear;
  final birthMonth = profile?.birthMonth;
  if (birthYear == null || birthMonth == null) return false;
  final config = ref.watch(consentConfigProvider);
  final band = ageBand(
    birthYear: birthYear,
    birthMonth: birthMonth,
    now: ref.watch(ageClockProvider)(),
    config: config,
  );
  if (band != AgeBand.minor) return false;
  final consents = ref.watch(currentConsentsProvider).value;
  if (consents == null) return true; // locked until the records are known
  return !ConsentState.from(consents, config).parentalConsent;
}

/// The inputs of [CreditRequestPolicy] for a Workspace, or null while they load.
@riverpod
CreditRequestInputs? creditRequestInputs(Ref ref, String workspaceId) {
  final uid = ref.watch(currentUidProvider);
  final balance = ref.watch(creditBalanceProvider(workspaceId));
  final request = ref.watch(creditRequestProvider(workspaceId));
  if (uid == null || !balance.hasValue || !request.hasValue) return null;
  return CreditRequestInputs(
    availableMicro: balance.value!.availableMicro,
    status: request.value?.status,
    needsParentalConsent: ref.watch(needsParentalConsentProvider),
    flagOn: ref.watch(flagEnabledProvider(Flag.creditRequests)),
    online: ref.watch(onlineProvider).value ?? true,
    personal: workspaceId == Workspace.personalId(uid),
  );
}

/// Remembers that the dialog after onboarding was shown (user-scoped, so it is cleared at sign-out).
@riverpod
class CreditRequestDialogShown extends _$CreditRequestDialogShown {
  static final String key = userScopedKey('creditRequest.dialogShown');
  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(key) ?? false;
  Future<void> markShown() async {
    state = true;
    await ref.read(sharedPreferencesProvider).setBool(key, true);
  }
}
