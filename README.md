# Dwino AI

> An AI-powered STEM learning platform built around a human-like AI tutor that teaches the student on a whiteboard (draws, plots, speaks...). The experience is like a human tutor on a video call with the student, both having access to a collaborative whiteboard — powered by **Firebase AI Logic**, **Gemini**, **Google MediaPipe**, and **Firebase Services**.

![Dwino AI](branding/logo_full_animated_light.svg)

|                       |                                                                                                                          |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| **Platforms**         | Android 9+ (API 28), iOS 16+, macOS 14+, Web (Chrome 113+, Chrome Desktop 139+ for Web on-device Gemini Nano)            |
| **AI & ML Stack**     | Firebase AI Logic Hybrid Inference (Cloud + On-Device LLMs), Google MediaPipe for on-device Text-To-Speech and Embedding |
| **Firebase Services** | Firebase AI Logic, Firestore, Firebase Auth, Remote Config, Firebase Analytics, Crashlytics, App Check                   |
| **Development Stack** | Firebase Agent Skills, Flutter/Dart MCP server, Kiro IDE                                                                 |
| **Product Specs**     | [Requirements](.kiro/specs/01-dwino-ai-platform/requirements.md) · [Design](.kiro/specs/01-dwino-ai-platform/design.md)  |
| **License**           | [Apache License 2.0](LICENSE)                                                                                            |

---

## Contents

- [Why Dwino AI?](#why-dwino-ai)
- [Quick Start](#quick-start)
- [Features](#features)
- [AI Stack & Hybrid Architecture](#ai-stack--hybrid-architecture)
- [Firebase AI Logic Hybrid Inference in Flutter](#firebase-ai-logic-hybrid-inference-in-flutter)
- [Architecture Diagrams](#architecture-diagrams)
- [Configuration & Data](#configuration--data)
- [Troubleshooting](#troubleshooting)
- [Coming Soon (Teacher Workspace & Backend)](#coming-soon-teacher-workspace--backend)

---

## Why Dwino AI?

### The Problem:

Learning STEM is learning to do: sketching diagrams, plotting functions, solving problems step by step. Yet the help available to most students does not work that way:

- At home, many students have no one who can help them with studies and homework.
- General-purpose AI chatbots aren't good enough for a struggling student.
- Human tutoring works, but can be expensive, scheduled in advance, and sometimes unavailable exactly when they are needed most.

### The solution

Dwino AI is a patient, one-on-one AI tutor that speaks, writes, draws, and plots functions on a shared whiteboard. It runs on the devices students already have: Android, iOS, macOS, and Web. Available instantly, at the moment they get stuck.
**Dwino AI is not an answer machine.** Instead of simply generating finished solutions, it makes the student try and think for themselves first. It provides hints, leading questions, and step-by-step guidance so they build real understanding and confidence.

---

## Quick Start

### 1. Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) (stable channel, Dart SDK `^3.13.5`).
- Platform toolchains: Android Studio + JDK 17 (Android), Xcode + CocoaPods (iOS/macOS), or Chrome (Web).
- [Firebase CLI](https://firebase.google.com/docs/cli) and [FlutterFire CLI](https://firebase.flutter.dev/docs/cli) (`dart pub global activate flutterfire_cli`), logged in via `firebase login`.

### 2. Clone & Install Dependencies

```bash
git clone <repository-url> dwino_ai
cd dwino_ai/app
flutter pub get
```

> All commands below run from the `app/` directory unless stated otherwise.

### 3. Configure Firebase

Dwino AI supports `dev`, `staging`, and `production` environments, or you can point them all to a **single Firebase project** for quick local testing.

1. In the [Firebase Console](https://console.firebase.google.com/), create a Firebase project and enable:
   - **Authentication** (Email/Password; optionally Google and Apple)
   - **Cloud Firestore** (`default` database, Enterprise edition / native mode)
   - **Remote Config** (optional — the app ships with bundled defaults in `assets/config/config_default.json`)
   - **App Check** (debug provider for local testing; Play Integrity / App Attest / reCAPTCHA Enterprise for production)
   - **Firebase AI Logic** (Gemini Developer API / Vertex AI enabled)
2. Open [`app/setup-firebase.sh`](app/setup-firebase.sh) and replace `[your_project_id]-dev` (and `staging` / `production` if used) with your Firebase project ID. If you only have one Firebase project, use that same project ID for `dev`.
3. Generate the Firebase configuration files:

```bash
./setup-firebase.sh dev
```

This writes `lib/generated/firebase_configs/firebase_options.dev.dart`, `android/app/src/dev/google-services.json`, and `ios/flavors/dev/GoogleService-Info.plist` (plus macOS).

### 4. Create Environment File & Generate Code

Create `app/.env.dev` (git-ignored):

```env
ENV=dev
GOOGLE_OAUTH_CLIENT_ID=your-oauth-client-id-or-placeholder
APP_CHECK_DEBUG_TOKEN=your-app-check-debug-token
```

> Register `APP_CHECK_DEBUG_TOKEN` in **Firebase Console → App Check → Manage debug tokens** so local requests are accepted. For `production`, replace `APP_CHECK_DEBUG_TOKEN` with `RECAPTCHA_SITE_KEY` for web.

Generate `Env` and build artifacts:

```bash
dart run build_runner build --delete-conflicting-outputs
```

_(Use `./gen.sh` for watch mode, or `./gen.sh env` to regenerate only `Env`.)_

### 5. Run, Build & Check

```bash
# Run dev (uses .env.dev by default)
flutter run -t lib/main_dev.dart --flavor dev       # Android, iOS, macOS
flutter run -t lib/main_dev.dart -d chrome          # Web (no --flavor on web)
```

To run `staging` or `production`, regenerate `Env` with the matching `.env.*` file first:

```bash
dart run build_runner build --delete-conflicting-outputs --define=envied_generator:envied=path=.env.production
flutter run -t lib/main_production.dart --flavor production
```

**Release builds & checks:**

```bash
flutter build apk --flavor production -t lib/main_production.dart
flutter build ios --flavor production -t lib/main_production.dart
flutter build web -t lib/main_production.dart

flutter analyze
flutter test
dart run tool/check_translations.dart
```

---

## Features

All student features in Dwino AI 1.0 are implemented across Android, iOS, macOS, and Web.

| Feature                            | Description                                                                                                                                                                                                                                                                                                                  |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Human-like AI STEM Tutor**       | Interactive **1600 × 1200 shared whiteboard** and voice tutoring. Students draw and think aloud; the tutor responds with streaming voice and synchronized board actions (`write_text`, `write_math` LaTeX, `draw_svg`, `plot_function`, `mark_landmarks`, `point_at`, `focus_viewport`) and supports natural voice barge-in. |
| **Companion Tools & Study Games**  | **Summarize**, **Translate** (text and images), **Quiz**, and a **True/False game** to help students review their own study material.                                                                                                                                                                                        |
| **Tutor Memory & Semantic Search** | Tracks live `Session_Observation` notes, generates `Session_Summary` records, and maintains cross-session `Student_Memory`. Students can search across sessions and companion results using local **FTS5 keyword** and **on-device semantic vector search**.                                                                 |
| **Flexible Voice Pipeline**        | On-device **Silero VAD** + **Smart Turn v3.2** detect speech and natural end-of-turn pauses. For tutor speech output, students can choose **free on-device TTS** (Phonon via MediaPipe) or **Cloud Gemini TTS**.                                                                                                             |
| **Accounts, Privacy & Consent**    | Email, Google, and Apple sign-in; age-gated onboarding and parental consent for minors; separate opt-ins for Analytics and Crashlytics; on-device data export; and session/memory/account deletion.                                                                                                                          |
| **Workspaces, Credits & Requests** | Personal workspaces with micro-credit accounting, daily caps, and an in-app credit request workflow.                                                                                                                                                                                                                         |
| **Remote Config & Design System**  | Live-updatable model registry, pricing, limits, and feature flags (with safe bundled defaults), adaptive light/dark themes, responsive layouts, and localization.                                                                                                                                                            |

---

## AI Stack & Hybrid Architecture

Dwino AI is made possible by **Firebase AI Logic** (Cloud + Hybrid Inference), **Gemini** models, and **Google MediaPipe** on-device libraries—allowing one Flutter codebase to deliver rich multimodal reasoning alongside fast, zero-cost on-device AI.

| Capability                       | Provider / Model                                                                            | Where it Runs                    | Notes                                                                                                                                                                                                                                     |
| -------------------------------- | ------------------------------------------------------------------------------------------- | -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **AI Tutor (Reasoning & Video)** | **Firebase AI Logic** → `gemini-4-hydrogen`                                                 | Cloud                            | Understands 1 FPS turn video (whiteboard + embedded mic audio), streams spoken explanations, and emits synchronized whiteboard tool calls.                                                                                                |
| **AI Tutor Voice (Cloud)**       | **Firebase AI Logic** → `gemini-3.8-flash-lite-tts`                                         | Cloud                            | High-quality streaming cloud text-to-speech when selected or when local TTS is unavailable.                                                                                                                                               |
| **AI Tutor Voice (Local)**       | **Google MediaPipe** (`mediapipe_audio`) → Phonon (`phonon_int8.litertlm`)                  | On-device                        | Free, low-latency streaming on-device TTS—ideal for students conserving credits.                                                                                                                                                          |
| **Session Summaries**            | **Firebase AI Logic Hybrid Inference** (fallback: `gemini-3.5-flash-lite`)                  | On-device first → Cloud fallback | Summarizes each tutoring session to build cross-feature context for the tutor and search.                                                                                                                                                 |
| **Companion Tools & Games**      | **Firebase AI Logic Hybrid Inference** (fallback: `gemini-3.5-flash-lite`)                  | On-device first → Cloud fallback | Powers Summarize, Translate (text & image), Quiz, and the True/False game using ML Kit Prompt API (Android), Apple Foundation Models (iOS/macOS), or Chrome Prompt API / Gemini Nano (Web 139+), falling back seamlessly to cloud Gemini. |
| **Semantic Search Embeddings**   | **Google MediaPipe** (`mediapipe_retrieval`) → `embeddinggemma-2-text-vision-440m.litertlm` | On-device                        | Generates local vector embeddings stored in SQLite alongside FTS5 for private, offline-capable semantic search.                                                                                                                           |
| **Turn & Voice Detection**       | **ONNX Runtime** (`flutter_onnxruntime`) → Silero VAD + Smart Turn v3.2                     | On-device                        | Detects speech vs. silence and distinguishes mid-thought pauses from completed turns locally.                                                                                                                                             |

### Why a Custom Real-Time Pipeline?

Instead of relying solely on a fixed end-to-end live audio API, Dwino AI uses a custom real-time pipeline so we can:

- Run the most capable reasoning model (`gemini-4-hydrogen`) with 1 FPS whiteboard video + audio understanding.
- Give students the choice between **free on-device MediaPipe Phonon TTS** and **cloud Gemini TTS**, while keeping VAD, turn-end detection, and barge-in local and responsive.
- Pair **Session Observations**, **Hybrid-summarized Session Summaries**, and **Student Memory** with local MediaPipe semantic search so context flows effortlessly between the tutor and companion tools.

---

## Firebase AI Logic Hybrid Inference in Flutter

The official Flutter Firebase AI Logic package (`firebase_ai`) currently supports cloud inference only and does not yet expose Firebase AI Logic's hybrid on-device/cloud APIs. To bring true multiplatform hybrid inference to Flutter, we built a unified Dart **Hybrid Bridge** backed by platform-native integrations:

- **Android:** Native Kotlin handlers communicating with Dart over `MethodChannel` and `EventChannel`, wrapping the Firebase AI Logic Android hybrid SDK (ML Kit Prompt API + Gemini cloud fallback).
- **iOS & macOS:** Created the local [`firebase_ai_hybrid_apple`](app/packages/firebase_ai_hybrid_apple) Flutter plugin (Swift) wrapping the Firebase AI Logic SDK with Apple Foundation Models + Gemini cloud fallback.
- **Web:** Dart `js_interop` bindings to the Firebase JS SDK hybrid mode (Chrome Prompt API / Gemini Nano on Chrome Desktop 139+ with Gemini cloud fallback).

All the logic: capability checks, model preparation, and credit settlement stay in shared Dart code behind one typed interface, giving Dwino AI a consistent multiplatform **Firebase AI Logic Hybrid Inference** experience across Android, iOS, macOS, and Web.

---

## Architecture Diagrams

For full component specs, data schemas, and edge cases, see [design.md](.kiro/specs/01-dwino-ai-platform/design.md) and [requirements.md](.kiro/specs/01-dwino-ai-platform/requirements.md).

### System Overview

```mermaid
flowchart LR
  Student(["Student<br/>Voice · Whiteboard · Study Material"])

  subgraph App["Dwino AI Flutter App (Android · iOS · macOS · Web)"]
    direction TB
    UI["Whiteboard & Companion UI"]
    Voice["On-Device Voice & Audio<br/>Silero VAD · Smart Turn · MediaPipe Phonon TTS"]
    Search["Local Index & Retrieval<br/>SQLite FTS5 · MediaPipe EmbeddingGemma"]
    Bridge["Firebase AI Logic Client & Hybrid Bridge"]
  end

  subgraph OnDevice["On-Device Hybrid Models"]
    LocalLLM["ML Kit Prompt API (Android)<br/>Apple Foundation Models (iOS/macOS)<br/>Chrome Prompt API / Gemini Nano (Web)"]
  end

  subgraph Firebase["Firebase & Cloud AI"]
    AILogic["Firebase AI Logic<br/>gemini-4-hydrogen · gemini-3.8-flash-lite-tts · gemini-3.5-flash-lite"]
    Core["Firebase Core<br/>Auth · Firestore · Remote Config · App Check"]
  end

  Student --> UI
  UI --> Voice
  UI --> Search
  UI --> Bridge
  Bridge -->|"Prefer on-device"| LocalLLM
  Bridge -->|"Tutor & Cloud fallback"| AILogic
  App <--> Core
```

### One Tutoring Turn

```mermaid
sequenceDiagram
  participant S as Student
  participant A as Dwino AI (On-Device)
  participant G as Firebase AI Logic (gemini-4-hydrogen)

  S->>A: Draws on whiteboard and speaks
  A->>A: Silero VAD + Smart Turn v3.2 detect turn end
  A->>A: Encode turn as 1 FPS MP4 (board + audio)
  A->>G: Send MP4 turn + memory & session context
  loop Streamed response
    G-->>A: Streamed explanation sentence
    A->>A: Speak via MediaPipe Phonon (local) or gemini-3.8-flash-lite-tts (cloud)
    G-->>A: Whiteboard tool call (draw, plot, LaTeX, point)
    A->>A: Animate on board in sync with speech
  end
  Note over S,A: Speaking during playback triggers instant local barge-in.
```

### Hybrid Inference Routing (Companion Tools & Session Summaries)

```mermaid
flowchart LR
  Req["Companion Tool or<br/>Session Summary Request"] --> Router["Firebase AI Logic<br/>Hybrid Router"]
  Router -->|"On-device ready"| Local["On-Device Model<br/>(ML Kit / Apple Foundation / Chrome Nano)"]
  Router -->|"Unsupported, offline fallback,<br/>or cloud preferred"| Cloud["Cloud Fallback<br/>gemini-3.5-flash-lite"]
  Local -->|"Invalid / empty"| Cloud
  Local --> Out["Result (Free, on-device)"]
  Cloud --> Out2["Result (Billed via credits)"]
```

---

## Configuration & Data

- **Three-layer configuration:** build-time `.env.<env>` secrets (`ENV`, `GOOGLE_OAUTH_CLIENT_ID`, `APP_CHECK_DEBUG_TOKEN` / `RECAPTCHA_SITE_KEY`), per-environment settings in [`app/lib/core/config/app_config.dart`](app/lib/core/config/app_config.dart), and live Firebase Remote Config parameters (`cfg_models`, `cfg_pricing`, `cfg_credits`, `cfg_limits`, `cfg_thresholds`, `cfg_flags`, `cfg_app`, `cfg_consent`, `cfg_browser_support`) with bundled fallbacks in [`app/assets/config/config_default.json`](app/assets/config/config_default.json).
- **Credits & Firestore:** Every cloud AI call settles micro-credits against the active workspace ledger. Data is scoped per user/workspace under strict Firestore security rules (`firestore.rules`) and protected by Firebase App Check. See [design.md](.kiro/specs/01-dwino-ai-platform/design.md) for collection schemas and security rules.

---

## Troubleshooting

| Problem                                                         | Fix                                                                                                     |
| --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `build_runner` fails on `Env`                                   | Ensure `.env.dev` (and any targeted `.env.*` file) exists in `app/`.                                    |
| App stops at start: env mismatch                                | Regenerate `Env` with the `.env.*` file matching the `main_<env>.dart` entry point you run.             |
| Missing `firebase_options.<env>.dart` or `google-services.json` | Run `./setup-firebase.sh <env>` from `app/`.                                                            |
| Firebase calls rejected in `dev` or `staging`                   | Register `APP_CHECK_DEBUG_TOKEN` in **Firebase Console → App Check → Manage debug tokens**.             |
| Production build rejected by App Check on simulator             | Production uses real attestation (Play Integrity / App Attest); test on a physical device or use `dev`. |

---

## Coming Soon (Teacher Workspace & Backend)

The following teacher and server-side capabilities are specified in [requirements.md](.kiro/specs/01-dwino-ai-platform/requirements.md) and [design.md](.kiro/specs/01-dwino-ai-platform/design.md) and are planned for upcoming releases:

| Feature                               | Planned Scope                                                                                               |
| ------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| **Teacher Workspaces & Invitations**  | Create dedicated class workspaces, invite students, and manage workspace memberships.                       |
| **Groups & Assignments**              | Organize students into class groups and create structured assignments with session guardrails and guidance. |
| **Spending Limits**                   | Per-student and per-group credit caps managed by teachers within a class workspace.                         |
| **Teacher Review & Session Replay**   | Review student session summaries, observations, and full synchronized whiteboard + audio replays.           |
| **Teacher Search**                    | Semantic and keyword search across class sessions and student assignment submissions.                       |
| **Server-Enforced Credits & Billing** | Cloud Functions backend for privileged workspace/credit enforcement and payment integration.                |
