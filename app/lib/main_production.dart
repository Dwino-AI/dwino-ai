import 'package:dwino_ai/bootstrap/bootstrap.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/features/auth/auth_utils.dart';
import 'package:dwino_ai/generated/firebase_configs/firebase_options.production.dart';

void main() async {
  await bootstrap(
    config: const AppConfig.production(),
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
    authProviders: getAuthProviders(
      appleClientId: DefaultFirebaseOptions.currentPlatform.iosClientId,
      webClientId: 'TODO: get it from production project console',
    ),
  );
}
