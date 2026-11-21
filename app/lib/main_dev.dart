import 'package:dwino_ai/bootstrap/bootstrap.dart';
import 'package:dwino_ai/core/env.dart';
import 'package:dwino_ai/generated/firebase_configs/firebase_options.dev.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart';

void main() async {
  await bootstrap(
    expectedEnv: AppEnv.dev,
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
    authProviders: [EmailAuthProvider()], // TODO: add oauth for dev env after initial beta launch
  );
}
