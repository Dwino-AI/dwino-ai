import 'package:dwino_ai/features/account/account_auth.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:dwino_ai/features/account/account_service.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_ui_auth/firebase_ui_auth.dart' show FirebaseUIAuth;
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/features/account/account_providers.g.dart';

@Riverpod(keepAlive: true)
AccountAuth accountAuth(Ref ref) => FirebaseAccountAuth(FirebaseAuth.instance);
@Riverpod(keepAlive: true)
AccountService accountService(Ref ref) => AccountService(ref.watch(accountAuthProvider));

/// The methods this build offers: those that bootstrap configured for the sign-in screen, so dev and staging (email
/// and password only) never offer Google or Apple.
@Riverpod(keepAlive: true)
Set<SignInMethod> availableSignInMethods(Ref ref) {
  final ids = {for (final p in FirebaseUIAuth.providersFor(FirebaseAuth.instance.app)) p.providerId};
  return {
    for (final m in SignInMethod.values)
      if (ids.contains(m.providerId)) m,
  };
}

/// The methods the user can re-authenticate with: the linked ones that this build offers.
List<SignInMethod> reauthMethods(WidgetRef ref) {
  final linked = linkedMethods(ref.read(authSnapshotProvider).value?.providerIds ?? const []);
  final available = ref.read(availableSignInMethodsProvider);
  return [
    for (final m in linked)
      if (m == SignInMethod.password || available.contains(m)) m,
  ];
}
