import 'package:dwino_ai/bootstrap/bootstrap.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/features/auth/auth_utils.dart';
import 'package:dwino_ai/generated/firebase_configs/firebase_options.dev.dart';

void main() async {
  await bootstrap(
    config: const AppConfig.dev(),
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
    authProviders: getAuthProviders(
      appleClientId: DefaultFirebaseOptions.currentPlatform.iosClientId,
      webClientId: 'TODO: get it from dev project console',
    ),
  );
}
