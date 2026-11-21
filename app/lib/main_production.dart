import 'package:dwino_ai/bootstrap/bootstrap.dart';
import 'package:dwino_ai/core/env.dart';
import 'package:dwino_ai/features/auth/auth_utils.dart';
import 'package:dwino_ai/generated/firebase_configs/firebase_options.production.dart';

void main() async {
  await bootstrap(
    expectedEnv: AppEnv.production,
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
    authProviders: getAuthProviders(
      appleClientId: DefaultFirebaseOptions.currentPlatform.iosClientId,
      webClientId: Env.googleOauthClientId,
    ),
  );
}
