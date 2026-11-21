#!/usr/bin/env bash
# Creates placeholder env files and Firebase options so CI can generate code, analyze and test without secrets.
set -euo pipefail
cd "$(dirname "$0")/.."
for env in dev staging production; do
  [ -f ".env.$env" ] || printf 'ENV=%s\nGOOGLE_OAUTH_CLIENT_ID=ci\nAPP_CHECK_DEBUG_TOKEN=ci\nRECAPTCHA_SITE_KEY=ci\n' "$env" > ".env.$env"
  dir=lib/generated/firebase_configs
  mkdir -p "$dir"
  [ -f "$dir/firebase_options.$env.dart" ] || cat > "$dir/firebase_options.$env.dart" <<DART
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: 'ci',
    appId: 'ci',
    messagingSenderId: 'ci',
    projectId: 'ci',
    iosClientId: 'ci',
  );
}
DART
done
