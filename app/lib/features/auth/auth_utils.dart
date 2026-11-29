import 'package:firebase_ui_auth/firebase_ui_auth.dart';
// import 'package:firebase_ui_oauth_apple/firebase_ui_oauth_apple.dart';
import 'package:firebase_ui_oauth_google/firebase_ui_oauth_google.dart';
import 'package:flutter/foundation.dart';
import 'package:dwino_ai/core/constants.dart';

List<AuthProvider> getAuthProviders({String? webClientId, String? appleClientId}) {
  assert(!kIsWeb && kIsApple && appleClientId != null || webClientId != null);

  return [
    EmailAuthProvider(),
    GoogleProvider(clientId: !kIsWeb && kIsApple ? appleClientId! : webClientId!),
    // AppleProvider(), NEED SETUP on Apple dev account portal & xcode
  ];
}
