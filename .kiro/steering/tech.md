# Tech Stack

## Stack
- **App:** Flutter (Dart SDK `^3.13.5`), in `app/`. Flavors: `dev`, `staging`, `production` (flutter_flavorizr). Web has no flavor.
- **State and routing:** Riverpod (`flutter_riverpod`, `riverpod_annotation`/generator), `go_router`.
- **Models and codegen:** `freezed`, `json_serializable`, `build_runner`, `envied` (compiled-in env files), `slang` (i18n, source `lib/i18n/en.i18n.json`).
- **Backend:** Firebase: Auth, Firestore Enterprise edition, Remote Config, App Check, Analytics, Crashlytics, Firebase AI Logic (`firebase_ai`).
- **Lint:** `flutter_lints` (`app/analysis_options.yaml`).
- **Backend tests and tools:** TypeScript with Bun, Vitest, fast-check, Firebase emulator (`tests/`, `tools/operator/`).
- **Shared data:** `shared/` JSON vectors and schemas used by both Dart and TS tests (credit math, remote config).

## Commands
Run from `app/` unless noted.
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # codegen (or ./gen.sh [watch|build|env])
flutter run -t lib/main_dev.dart --flavor dev              # Android/iOS/macOS
flutter run -t lib/main_dev.dart -d chrome                 # web
flutter analyze
flutter test
dart run tool/check_translations.dart                      # every language has identical keys
flutter test test/core/widgets --update-goldens            # refresh goldens after intended UI change
```
Staging/production: regenerate `Env` first, e.g. `dart run build_runner build --delete-conflicting-outputs --define=envied_generator:envied=path=.env.staging`, then run with `-t lib/main_staging.dart --flavor staging`. Regenerate with the default file to return to dev.

Security rules tests (from `tests/firestore-rules/`) and query plan tests (from `tests/query-plan/`): `bun install`, then `npm test`.

CI (`.github/workflows/ci.yml`) runs codegen, checks `git diff --exit-code -- lib/generated`, translation check, analyze, test, rules tests and query-plan tests.

## Conventions
- Never hand-edit `app/lib/generated/`. It is committed and CI fails if it is stale. Regenerate after changing annotated code, env, or i18n.
- Read env values through `Env`, never directly. Read Remote Config only through the `core/remote_config` providers.
- Use design tokens (`context.colors`, `context.tokens`), never color or size literals.
- All user-facing strings go through slang translations. Keep language files in key parity.
- Changes to `firestore.rules` or `firestore.indexes.json` need matching tests in `tests/firestore-rules` / `tests/query-plan`.
- Never commit secrets or `.env.*` files.
