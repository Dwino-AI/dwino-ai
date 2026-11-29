# Dwino AI

> [!IMPORTANT]
> **TODO before release (accounts and hosting, not code):**
>
> 1. **Host the link files on `app.dwinoai.com`.** The app already opens `https://app.dwinoai.com/<path>` and
>    `dwinoai://app/<path>` on the same route. Verified links also need these two files, served over HTTPS with
>    `Content-Type: application/json` and no redirect. If the web app is deployed with Firebase Hosting, put them in
>    `app/web/.well-known/` and `firebase.json` already sets the header.
>    - `/.well-known/assetlinks.json` (Android App Links). Use the **SHA-256 of the signing key per app**; for Play
>      builds that is the *app signing key* from Play Console, Test and release, App integrity:
>      ```json
>      [
>        { "relation": ["delegate_permission/common.handle_all_urls"],
>          "target": { "namespace": "android_app", "package_name": "dev.berete.dwinoai",
>                      "sha256_cert_fingerprints": ["<PRODUCTION_SHA256>"] } },
>        { "relation": ["delegate_permission/common.handle_all_urls"],
>          "target": { "namespace": "android_app", "package_name": "dev.berete.dwinoai.staging",
>                      "sha256_cert_fingerprints": ["<STAGING_SHA256>"] } },
>        { "relation": ["delegate_permission/common.handle_all_urls"],
>          "target": { "namespace": "android_app", "package_name": "dev.berete.dwinoai.dev",
>                      "sha256_cert_fingerprints": ["<DEV_SHA256>"] } }
>      ]
>      ```
>    - `/.well-known/apple-app-site-association` (no file extension; iOS and macOS Universal Links). Team ID
>      `ZJFQA8WC4Z` is the one in the Xcode project:
>      ```json
>      { "applinks": { "details": [ {
>          "appIDs": ["ZJFQA8WC4Z.dev.berete.dwinoai", "ZJFQA8WC4Z.dev.berete.dwinoai.staging", "ZJFQA8WC4Z.dev.berete.dwinoai.dev"],
>          "components": [ { "/": "/*" } ] } ] } }
>      ```
> 2. **Apple Developer account.**
>    - Enable the **Associated Domains** capability on the App IDs `dev.berete.dwinoai`, `.staging` and `.dev`
>      (iOS and macOS). The entitlement `applinks:app.dwinoai.com` is already in `ios/Runner/Runner.entitlements`
>      and the macOS entitlements; signing fails until the provisioning profiles include it.
>    - Enable **App Attest** on the same App IDs, create a **DeviceCheck key** (.p8), and register the iOS and macOS
>      apps in Firebase console, App Check, with App Attest and DeviceCheck (key file, Key ID, Team ID).
> 3. **Google Play Console.**
>    - Create the app `dev.berete.dwinoai`, link the Firebase project's Google Cloud project under App integrity,
>      Play Integrity API, and upload a first build (Play Integrity only attests Play-distributed installs).
>    - Add the **app signing key SHA-256** to the Android app in Firebase project settings and register the app in
>      App Check with the Play Integrity provider. Use the same SHA-256 in `assetlinks.json` above.
> 4. **Nightly query-plan check (GitHub).** Create a Firestore Enterprise test database with the same
>    `firestore.indexes.json` deployed, a service account that can read it, and add the repository secrets
>    `FIRESTORE_TEST_PROJECT`, `FIRESTORE_TEST_DATABASE` and `FIRESTORE_TEST_SERVICE_ACCOUNT` (the key JSON).
>    The workflow `query-plan-nightly.yml` fails until they exist. The per-push `query-plan` job needs nothing.

# TODO: Add required os versions (for native) and supported browsers and their versions (for web).
# TODO: Explain why we used a custom realtime pipeline instead of gemini live: Use the latest most capable gemini model (e.g. 4 hydrogen), flexibility to alow the user to use a local free tts model (ideal for student) or the latest gemini tts models.
# TODO: configure apple and google oauth (gcp & apple dev account & xcode capability)
# TODO: how I used kiro (agent in specs mode, then default to implement, then bug-fix.), skils, steering, mcp...
# TODO: mention the tutor memory, observations, session summaries, and how they are used to provide context in different places

An AI-powered e-learning platform built around a human-like STEM tutor.

- **The tutor:** a student talks to the tutor and works with it on a shared whiteboard. The student draws and speaks;
  the tutor answers by voice and by writing, drawing, plotting and pointing on the same board.
- **Companion tools:** Summarize, Translate, Quiz and a True/False game the student can play with an AI to help students study their own material.
- **Workspaces and teachers:** AI use is paid with credits that belong to a workspace. Every student has a personal
  workspace; teachers can create workspaces for their classes, invite students, set assignments and spending
  limits, and review and replay sessions (teacher features come in later releases).

One Flutter app for **Android, iOS, macOS and web**, built on Firebase (Authentication, Firestore Enterprise edition,
Remote Config, App Check, Analytics, Crashlytics and Firebase AI Logic).

The detailed requirements, design and task list are in [`.kiro/specs/dwino-ai-platform`](.kiro/specs/dwino-ai-platform)
(`requirements.md`, `design.md`, `tasks.md`). This file is the short version.

## Contents

- [What it does](#what-it-does) · [Quick start](#quick-start) · [Run, build and test](#run-build-and-test)
- [Configuration](#configuration) · [Credits](#credits) · [Data and privacy](#data-and-privacy)
- [How the code is organised](#how-the-code-is-organised) · [Design system](#design-system) · [Localisation](#localisation)
- [Release plan](#release-plan) · [Troubleshooting](#troubleshooting)

## What it does

**Users:** students (Release 1) tutor themselves on any STEM subject. Teachers (later) get workspaces for classes,
invitations, assignments, spending limits and session review.

| Feature | Purpose | Status |
|---------|---------|--------|
| Accounts | Email, Google and Apple sign-in, email verification, account deletion | Sign-in and verification built; account screen planned |
| Onboarding and consent | Name, birth year, terms, parental consent for minors | Built |
| Workspaces | Each user has a personal workspace holding their credits and sessions | Data layer built |
| Credits | Every AI request costs credits from the active workspace | Data layer and config built |
| Credit requests | A new account has no credits: users apply in the app and operators grant them | Planned |
| Tutor sessions | Voice and whiteboard tutoring; each student turn is a short video | Planned |
| Companion tools | Summarize, Translate, Quiz, True/False game | Planned |
| Search | Find your own sessions and notes by meaning or keyword | Planned |
| Remote configuration | Models, prices, limits and kill switches change without a release | Built |
| Design system | Consistent look, light and dark themes, responsive layouts | Built |

**Built** means in the code now; **Planned** means specified but not built yet (see `tasks.md`).

## Quick start

### 1. Install

- [Flutter](https://docs.flutter.dev/get-started/install) (stable channel; the Dart SDK must satisfy `^3.13.5`).
- For Android: Android Studio with the Android SDK and a JDK 17 (minimum Android version is 9, API 28).
- For iOS and macOS: Xcode and CocoaPods.
- For web: Chrome.
- [Firebase CLI](https://firebase.google.com/docs/cli) and the [FlutterFire CLI](https://firebase.flutter.dev/docs/cli)
  (`dart pub global activate flutterfire_cli`), then `firebase login`.

### 2. Clone and install packages

```bash
git clone <repository-url> dwino_ai
cd dwino_ai/app
flutter pub get
```

All commands below run from the `app/` folder unless stated otherwise.

### 3. Firebase projects

There is one Firebase project per environment:

| Environment | Firebase project | Bundle / application id |
|-------------|------------------|-------------------------|
| dev | `[your_project_id]-dev` | `dev.berete.dwinoai.dev` |
| staging | `[your_project_id]-staging` | `dev.berete.dwinoai.staging` |
| production | `[your_project_id]` | `dev.berete.dwinoai` |

Each project needs: Authentication with Email/Password, Google and Apple enabled; a Firestore database named
`default` (Enterprise edition, native mode); Remote Config; App Check; Analytics; Crashlytics and Firebase AI Logic.
You need access to these projects (ask the owner), or create your own with the same ids and adapt
`setup-firebase.sh`.

Generate the (uncommitted) Firebase configuration files for each environment you want to run:

```bash
./setup-firebase.sh dev        # also: staging, production
```

This writes `lib/generated/firebase_configs/firebase_options.<env>.dart` plus the `google-services.json` (Android)
and `GoogleService-Info.plist` (iOS and macOS) of that environment.

### 4. Environment files

Create one file per environment in `app/` (they are git-ignored, ask a teammate for the values):

```
# .env.dev (use ENV=staging in .env.staging)
ENV=dev
GOOGLE_OAUTH_CLIENT_ID=...
APP_CHECK_DEBUG_TOKEN=...

# .env.production
ENV=production
GOOGLE_OAUTH_CLIENT_ID=...
RECAPTCHA_SITE_KEY=...
```

Write each value on its own line without quotes or trailing comments. Register the debug token in the Firebase console
(App Check, Manage debug tokens). `RECAPTCHA_SITE_KEY` is the reCAPTCHA Enterprise key that App Check uses on the web.

`.env.production` has no debug token on purpose: production builds always use real App Check.

### 5. Generate code

Models, providers and translations are generated into `lib/generated` and committed. The `Env` class
(`lib/generated/core/env.g.dart`) and the Firebase options are generated or created per machine and are not committed.
The env files must exist before generating.

```bash
dart run build_runner build --delete-conflicting-outputs
```

`./gen.sh` runs the generator in watch mode, and `./gen.sh env` regenerates only `Env`.

`Env` reads **one** env file per build, `.env.dev` by default. To build staging or production, regenerate it with that
file before building (see below).

## Run, build and test

Each environment has its own entry point. Use a physical device or simulator; web has no `--flavor`.

```bash
# dev (uses .env.dev, the default)
flutter run -t lib/main_dev.dart --flavor dev            # Android, iOS, macOS
flutter run -t lib/main_dev.dart -d chrome               # web

# staging
dart run build_runner build --delete-conflicting-outputs --define=envied_generator:envied=path=.env.staging
flutter run -t lib/main_staging.dart --flavor staging

# production
dart run build_runner build --delete-conflicting-outputs --define=envied_generator:envied=path=.env.production
flutter run -t lib/main_production.dart --flavor production
```

If the compiled env file belongs to another environment than the entry point, the app stops at start with a clear
error. After building staging or production, regenerate with the default file to go back to dev.

**Release builds** (regenerate `Env` with the matching file first):

```bash
flutter build apk --flavor production -t lib/main_production.dart        # Android (signing config is still the debug one)
flutter build appbundle --flavor production -t lib/main_production.dart
flutter build ios --flavor production -t lib/main_production.dart        # needs an Apple signing team
flutter build macos --flavor production -t lib/main_production.dart
flutter build web -t lib/main_production.dart
```

**Checks:**

```bash
flutter analyze
flutter test
dart run tool/check_translations.dart      # fails if a language lacks or has extra keys
```

Continuous integration (`.github/workflows/ci.yml`) runs the same steps with placeholder secrets.

Golden images in `test/core/widgets/goldens` depend on the machine's font rendering. After an intended visual change,
refresh them with `flutter test test/core/widgets --update-goldens`.

## Configuration

Three layers, from least to most changeable.

### 1. Environment files (fixed per build)

| Key | Used for | In |
|-----|----------|----|
| `ENV` | `dev`, `staging` or `production` | all |
| `GOOGLE_OAUTH_CLIENT_ID` | Google sign-in | all |
| `APP_CHECK_DEBUG_TOKEN` | App Check debug provider | dev, staging |
| `RECAPTCHA_SITE_KEY` | App Check on the web | production |

Read them in code through `Env` (`Env.isProduction`, `Env.googleOauthClientId`, ...). They are compiled in with
obfuscation, which makes extraction harder but not impossible.

### 2. Per-environment settings (in code, `lib/core/config/app_config.dart`)

| | Dev | Staging | Production |
|---|-----|---------|------------|
| Log detail | everything | info | warnings |
| App Check | debug token | debug token | real attestation (Play Integrity, App Attest, reCAPTCHA) |
| Analytics | off | on | on after the user consents |
| Crash reports | debug builds | on | on after the user consents |
| Remote Config refresh | each fetch | 15 minutes | 3 hours |

Analytics and crash reports are always off for users under the age of consent.

### 3. Remote Config (changed any time, no release)

Each section is one JSON parameter with `"v": 1`: `cfg_models`, `cfg_pricing`, `cfg_credits`, `cfg_limits`,
`cfg_thresholds`, `cfg_flags`, `cfg_app`, `cfg_consent`, `cfg_browser_support`. Per section the app uses the fetched
value if valid, else the last valid one, else the bundled default
([`app/assets/config/config_default.json`](app/assets/config/config_default.json)). A broken section never affects
another. New values apply at the next screen change, and a running request keeps the values it started with. The
structure is defined by [`shared/remote-config/schema.json`](shared/remote-config) with example inputs in
`vectors.json`; the future backend will validate with the same files. The app works with the bundled defaults alone,
so you do not need to create the parameters to run it.

Defaults. Values marked **placeholder** are mine and must be replaced with real ones before launch.

| Section | Defaults |
|---------|----------|
| Models | Tutor, transcription, summary, companion: `gemini-4-hydrogen`; speech: `gemini-3.8-flash-lite-tts`; no fallbacks |
| Pricing | **Placeholder** prices (see Credits) |
| Credits | Low-balance warning at 0.5 credits, confirm before spending over 1, largest hold 2 (**placeholder**); hold lifetime 10 min, margin 20%, overrun cap 25%. There is no initial grant |
| Limits | 200 requests per user and 1,000 per workspace per day (**placeholder**); 45 MB uploads; 900 KiB turn video; 45 s turns; 20 reservations per minute |
| Thresholds | Video window of 7 turns, voice and turn-detection tuning, self-test limits, True/False scores |
| App | Minimum and recommended app version `0.0.0`; the voice model files to download (pinned, with checksums) |
| Consent | Minimum age 13, parental consent below 16, terms and privacy version `2026-01` |
| Browsers | Chrome and Edge 113, Firefox 130, Safari 16.4 |

**Switches (flags).** A flag turns a feature off for everyone; a missing flag uses its default.

| Flag | Default | Controls |
|------|---------|----------|
| `tutor` | on | The tutor session |
| `summarize`, `translate`, `quiz`, `game` | on | Each Companion tool |
| `cloudTts`, `localTts` | on | Cloud and on-device tutor voice |
| `semanticSearch`, `analytics`, `creditRequests` | on | Search by meaning, analytics, the credit request form |
| `hybridInference` | off | Running Companion tools on the device first |
| `creditTopUp` | off | Buying credits (no provider yet) |
| `serverCredits` | off | Server-enforced credits instead of app-managed |
| `workspaceJoining`, `teacherWorkspaces` | off | Teacher features (later) |
| `maintenance` | off | Shows a maintenance screen to everyone |

## Credits

Every AI request costs credits. They belong to a **workspace**, not a person. Amounts are whole micro-credits
(1 credit = 1,000,000); the app shows two decimals.

1. **Check:** before a call the app estimates the highest possible cost and refuses if the balance or the daily cap
   does not allow it.
2. **Call:** the model runs and the answer shows immediately.
3. **Settle:** the app records the real cost (from the model's reported usage) as one ledger entry and lowers the
   balance in one transaction. Repeating the same request id changes nothing.

A request that fails before any answer is not charged. If the app closes mid-request, the next start settles it from
the saved usage or discards it. When credits run out the tutor still draws and reviews; only AI requests stop, and a
reply already paid for plays to the end. Buying credits is shown as unavailable until a payment provider exists.

**Getting credits.** Credits are not granted at sign-up: a new personal workspace has a balance of zero. After
onboarding the app offers a short **credit request** form (purpose of use, optional organization). The same form stays
reachable from the credits screen, the balance chip, the empty home screen and the "not enough credits" message while
the workspace has none, and it shows the request status (pending, approved, rejected with a note). An operator reviews
requests with the operator script (Admin SDK) and approves with an amount, which raises the balance and writes the
ledger entry in one transaction, or rejects with a note. Users under the age of consent cannot apply until a parent
confirms consent. Billing replaces this later.

**Public beta limits.** Credits are not enforced on a server yet, so the app does the accounting under database
rules: a balance can only go down, never below zero, only with a matching ledger entry, within a maximum single charge
and daily caps, and it can only be created at zero. Members of a teacher workspace spend its balance under the same
rules. The rules read the maximum charge and daily caps from the Firestore document `config/credits`, so keep it in
step with Remote Config.

**Known risk:** a modified app can skip charges. This is accepted for the beta and limited by granting credits only on
approved requests, App Check, Firebase AI Logic rate limits and a daily comparison of model usage with charged credits.
A Cloud Functions backend that enforces credits on the server follows the teacher phases (Phase S). The release-note
statement is in [`docs/release-notes/public-beta.md`](docs/release-notes/public-beta.md); the daily comparison script
is in [`tools/operator`](tools/operator/README.md). Dashboards and alerts are listed in
[`docs/observability.md`](docs/observability.md).

Placeholder prices (per million tokens unless noted): text, image and video in 0.5 credit; audio in 1; cached in
0.125; all output 3. Speech: 0.01 credit per 1,000 characters in and 0.025 per second of audio out.

## Data and privacy

| Data | Where | Readable by |
|------|-------|-------------|
| Profile, consent records | `users/{uid}`, `.../consents` | the user |
| Tutor memory (one short note), Companion results | `users/{uid}/memory`, `.../companionResults` | the user |
| Workspace, membership, balance, ledger, daily usage | `workspaces/{id}/...` | members (ledger: its actor) |
| Sessions and their events | `sessions/{id}` | the owner (a teacher workspace's owner later) |
| Credit requests | `creditRequests/{workspaceId}` | the requester (operators decide) |
| Credit limits | `config/credits` | signed-in users, read only |

Student speech is stored as short video clips inside session events; a data export includes recordings only if chosen.
Everything is denied by default, each field is checked by the rules, documents stay under 1 MiB (binary fields under
900 KiB), and logs and crash reports carry codes and numbers only, never student content. Usage statistics
(Analytics) and crash reports (Crashlytics) are two separate choices in onboarding; each starts only after its own
consent in production.

**Minors.** Only birth year is asked, and the youngest possible age is assumed. Under **13** no account is created.
From 13 to under **16** a parent or guardian must confirm consent; until then the tutor, Companion tools and
analytics and crash reports are blocked and they cannot request credits. Confirm both ages legally for each region.

**User rights.** Export all data (built on the device), delete a session or the tutor memory any time, or delete the
account (resumable, finished within 24 hours). Daily usage records expire after 90 days and deletion markers after 30.

## How the code is organised

```
Screens (widgets) -> Controllers/providers (Riverpod) -> Core services -> Repositories (interfaces) -> Firestore
```

- Widgets only show state. Features use repository **interfaces**; only the Firestore classes touch the database.
- Logic testable without a device (credit math, config validation, route guard) is plain Dart.
- Platform differences sit behind interfaces with a fallback. No feature reads Remote Config directly.

| Folder (`app/lib`) | Contents |
|--------------------|----------|
| `main_<env>.dart` | One entry point per environment |
| `bootstrap/` | Start-up order, App Check, analytics and crash set-up |
| `core/config/`, `core/env.dart` | Per-environment settings, telemetry policy, secrets |
| `core/remote_config/` | Validation, defaults, fetching and providers for Remote Config |
| `core/data/` | Models, converters, typed collection references, repositories |
| `core/design/`, `core/widgets/` | Design tokens, themes, shared components |
| `core/i18n/`, `core/utils/` | Translation provider; errors, logging, retry timing, server clock |
| `features/` | Screens and logic per feature (`auth` so far) |
| `generated/` | All generated code |

**Start-up order:** check the env file matches the entry point; initialise Firebase and **activate App Check before any
other Firebase call**; set analytics and crash collection from the environment default and the stored consent; set the
database cache (100 MB, multi-tab on web) and load the cached Remote Config; draw the first frame from cached state with
no network call; after the first frame fetch Remote Config.

**Reliability rules.** Sessions open offline from the cache. A session is one small document and everything that
happens is an immutable event whose id comes from its sequence number, so retries cannot duplicate. One device at a time
writes to a session (a lease that expires after 90 seconds). Data newer than the app understands opens read-only.

## Design system

Calm and minimal: white space, thin borders, one green brand colour, motion that explains. Light and dark are separate
palettes. Screens read **tokens** (`context.colors`, `context.tokens`), never colour or size literals.
Tokens live in `lib/core/design/tokens.dart`; components in `lib/core/widgets`:

- Layout: `AppScaffold` (bottom bar, rail or sidebar by window size), `ContentFrame`, `AdaptiveTwoPane`
- Actions: `PrimaryButton`, `SecondaryButton`, `TextAction`, `IconAction`
- Content: `SectionCard`, `ListRow`, `Avatar`, `OptionCard`, `SegmentedChoice`
- State and loading: `EmptyState`, `ErrorState`, `OfflineBanner`, `StatusBanner`, `Toast`, `SkeletonBox`,
  `SkeletonList`, `LoadingOverlay`, `ProgressRing`, `DownloadCard`
- Overlays and workspace: `AdaptiveSheet`, `CreditChip`, `WorkspaceSwitcher`

Window sizes: compact < 600, medium 600 to 839, expanded 840 to 1199, large from 1200. Touch targets are at least
48 by 48, text scales to 200%, every control has a label, and meaning never relies on colour alone. A pattern used on
two or more screens becomes a shared component. Each component has golden images in light and dark, plus overflow,
touch-target and contrast tests.

## Localisation

All visible text comes from Slang translation files; only English ships today. Add a key to
`app/lib/i18n/en.i18n.json`, regenerate, and use `context.tr.<group>.<key>` (outside widgets, read `Translations` from
`translationsProvider`). Feature code must not pass a string literal to `Text`, tooltips, snackbars or semantics
labels; a test enforces it. The device language is matched at start-up (with region and script), falling back to
English. To add a language, copy `en.i18n.json` to `<locale>.i18n.json`, translate it, regenerate, and declare the
language once per platform (Android resources, Apple `CFBundleLocalizations`, web `lang`). A missing key shows the
English text, and CI fails when a language lacks or has extra keys.

## Release plan

1. **Release 1, public beta:** the student experience. Credits are granted on request and accounted for by the app.
2. **Release 1, step 2:** Companion tools.
3. **Phase B and the teacher phases** (same beta, once Release 1 is tested): a small Cloud Functions backend for the
   operations a client cannot be trusted with (workspaces, invitations, memberships), then teacher workspaces and
   invitations, groups and assignments, session review and replay, and teacher search.
4. **Phase S:** the backend enforces credits on the server (reservation and settlement, spending limits).
5. **Billing** replaces credit requests.

Progress is tracked in [`tasks.md`](.kiro/specs/dwino-ai-platform/tasks.md).

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `build_runner` fails on `Env` | The three `.env.*` files must exist in `app/` (see step 4) |
| App stops at start-up: "Built with the X env file but started the Y entry point" | Regenerate `Env` with the env file of the entry point you run |
| Missing `firebase_options.<env>.dart` or `google-services.json` | Run `./setup-firebase.sh <env>` |
| Firebase calls rejected in dev or staging | Register `APP_CHECK_DEBUG_TOKEN` in the Firebase console, App Check, debug tokens |
| Production build rejected by App Check on a simulator | Production always uses real attestation; use a real device or the dev environment |
| Golden tests fail on another machine | Goldens depend on font rendering; refresh them after checking the change is intended |
