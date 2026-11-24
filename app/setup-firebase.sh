#!/bin/bash
# Script to generate Firebase configuration files for different environments/flavors
# Feel free to reuse and adapt this script for your own projects

if [[ $# -eq 0 ]]; then
  echo "Error: No environment specified. Use 'dev', 'staging', or 'production'."
  exit 1
fi

case $1 in
  dev)
    flutterfire config \
      --project=[your_project_id]-dev \
      --out=lib/generated/firebase_configs/firebase_options.dev.dart \
      --ios-bundle-id=dev.berete.dwinoai.dev \
      --ios-build-config=Debug-dev \
      --ios-out=ios/flavors/dev/GoogleService-Info.plist \
      --macos-bundle-id=dev.berete.dwinoai.dev \
      --macos-build-config=Debug-dev \
      --macos-out=macos/flavors/dev/GoogleService-Info.plist \
      --android-package-name=dev.berete.dwinoai.dev \
      --android-out=android/app/src/dev/google-services.json
    ;;
  staging)
    flutterfire config \
      --project=[your_project_id]-staging \
      --out=lib/generated/firebase_configs/firebase_options.staging.dart \
      --ios-bundle-id=dev.berete.dwinoai.staging \
      --ios-build-config=Release-staging \
      --ios-out=ios/flavors/staging/GoogleService-Info.plist \
      --macos-bundle-id=dev.berete.dwinoai.staging \
      --macos-build-config=Release-staging \
      --macos-out=macos/flavors/staging/GoogleService-Info.plist \
      --android-package-name=dev.berete.dwinoai.staging \
      --android-out=android/app/src/staging/google-services.json
    ;;
  production)
    flutterfire config \
      --project=[your_project_id] \
      --out=lib/generated/firebase_configs/firebase_options.production.dart \
      --ios-bundle-id=dev.berete.dwinoai \
      --ios-build-config=Release-production \
      --ios-out=ios/flavors/production/GoogleService-Info.plist \
      --macos-bundle-id=dev.berete.dwinoai \
      --macos-build-config=Release-production \
      --macos-out=macos/flavors/production/GoogleService-Info.plist \
      --android-package-name=dev.berete.dwinoai \
      --android-out=android/app/src/production/google-services.json
    ;;
  *)
    echo "Error: Invalid environment specified. Use 'dev', 'staging', or 'production'."
    exit 1
    ;;
esac
