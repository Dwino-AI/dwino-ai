# Dwino AI

![Dwino AI](branding/logo_full_animated_light.svg)

## About

**Dwino AI** is a cross-platform STEM learning platform built around a human-like AI tutor that teaches on a shared **collaborative whiteboard** — speaking, writing formulas, sketching diagrams, plotting functions, and pointing at student work in real time. Instead of typing math into a text box or getting handed final answers, students **draw and talk** while Dwino AI watches their work unfold, guides them step by step, and helps them review with built-in Companion Tools and study games.

|                         |                                                                                                                                                                              |
| ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Built with Kiro IDE** | Spec-Driven Development (`.kiro/specs/`), Property-Based Testing, Kiro Steering Docs, Flutter/Dart MCP Server, Firebase Agent Skills                                         |
| **Platforms**           | Android 9+ (API 28), iOS 16+, macOS 14+, Web (Chrome 113+, Edge 113+, Firefox 130+, Safari 26+; Chrome Desktop 139+ for Web on-device AI)                                    |
| **Product Specs**       | [Requirements](.kiro/specs/01-dwino-ai-platform/requirements.md) · [Design](.kiro/specs/01-dwino-ai-platform/design.md) · [Tasks](.kiro/specs/01-dwino-ai-platform/tasks.md) |
| **License**             | [Apache License 2.0](LICENSE)                                                                                                                                                |

---

## Contents

- [Why Dwino AI?](#why-dwino-ai)
- [Quick Start](#quick-start)
- [Features](#features)
- [How the Tutor & Architecture Work](#how-the-tutor--architecture-work)
- [Built with Kiro](#built-with-kiro)
- [Architecture Diagrams](#architecture-diagrams)
- [Configuration & Data](#configuration--data)
- [Troubleshooting](#troubleshooting)
- [Coming Soon (Teacher Workspace & Backend)](#coming-soon-teacher-workspace--backend)

---

## Why Dwino AI?

### The Problem:

Learning STEM is learning to do: sketching diagrams, plotting functions, solving problems step by step. Yet the help available to most students does not work that way:

- At home, many students have no one who can help them with STEM studies and homework.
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
git clone https://github.com/Dwino-AI/dwino-ai dwino_ai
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

### 5. Run, Build & Check

```bash
# Run dev (uses .env.dev by default)
flutter run -t lib/main_dev.dart -d chrome          # Web (no --flavor on web)
flutter run -t lib/main_dev.dart -d [macos|android-emulator-id|ios-simulator-id] --flavor dev       # Android, iOS, macOS
# NOTE: By default, flutter run builds in debug mode, which is not as performant and smooth as release. If you face performance issues (you shouldn't), you can add the `--release` flag to the run command.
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

Checkout the operator's [readme](/tools/operator/README.md) to see how to approve credits requests or grant some.

---

## Features

All student features in Dwino AI 1.0 are implemented across Android, iOS, macOS, and Web.
| Feature | Description |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Human-like AI STEM Tutor** | Interactive **1600 × 1200 shared whiteboard** and voice tutoring. Students draw and think aloud; the tutor responds with streaming voice and synchronized board actions (`write_text`, `write_math` LaTeX, `draw_svg`, `plot_function`, `mark_landmarks`, `point_at`, `focus_viewport`) with instant voice barge-in. |
| **Companion Tools & Study Games** | **Summarize**, **Translate** (text and images), **Quiz**, and a **True/False game** to help students review their own study material, running on-device first with automatic cloud fallback. |
| **Tutor Memory & Semantic Search** | Captures live `Session_Observation` notes, generates `Session_Summary` records, and maintains cross-session `Student_Memory`. Students search across sessions and study results via local **SQLite FTS5** and **on-device semantic vector search**. |
| **Custom Real-Time Voice Pipeline**| On-device **Silero VAD** + **Smart Turn v3.2** detect speech and natural end-of-turn pauses. Tutor replies support **free on-device TTS** (Phonon) or **streaming Cloud TTS** with sentence-level prefetch and synchronized captions. |
| **Accounts, Privacy & Consent** | Email, Google, and Apple sign-in; age-gated onboarding and parental consent for minors; separate opt-ins for Analytics and Crashlytics; on-device data export; and session/memory/account deletion. |
| **Workspaces, Credits & Requests** | Personal workspaces with micro-credit accounting, daily caps, and an in-app credit request workflow. |
| **Design System & Spooky Style** | Adaptive light/dark themes, responsive layouts, localization, and a dedicated **Spooky UI** style ([`spooky-ui-style`](.kiro/specs/spooky-ui-style/requirements.md)) with custom typography (`GrenzeGotisch`). |

---

---

### 1. On-Device Voice & Turn Detection (Silero VAD + Smart Turn v3.2)

Instead of pushing raw microphone streams to the cloud or cutting students off mid-thought, Dwino AI runs a two-stage local audio pipeline via `flutter_onnxruntime`:

- **Silero VAD** continuously classifies 16 kHz microphone frames into speech vs. silence on-device, buffering audio and triggering speech start/stop events.
- **Smart Turn v3.2 (int8)** evaluates silence gaps to distinguish a student pausing to think (_"uh, let me check..."_) from a genuinely completed turn preventing premature interruptions.
- **Echo & Barge-In Control:** If the student speaks while the tutor is talking, playback suspends within 200 ms. Brief noise (< 300 ms sustained speech) automatically resumes playback; a real interruption becomes the next turn with full `interruptionContext`.

### 2. 1 FPS Turn Video Encoding (Efficiency Without Losing Context)

Rather than sending separate OCR snapshots, stroke coordinates, and audio transcripts, Dwino AI captures each student turn as a **single compact MP4 at 1 FPS** combining the **1600 × 1200 whiteboard canvas** and **embedded microphone audio** (capped at 900 KiB / 45 s per turn):

- **Preserves temporal order:** The multimodal LLM (`gemini-4-hydrogen`) sees _how_ a diagram or equation was drawn step by step alongside what the student said (_"this part here"_).
- **Bandwidth & token efficient:** 1 FPS keeps payloads small for students on mobile networks while retaining full visual and spatial context.
- **Long-session sliding window:** Only the newest turns are sent as video; older turns are transcribed in the background and carried forward as persisted text transcripts alongside `Session_Observation` and `Student_Memory`.

### 3. Synchronized Streaming Playback & Tool-Driven Whiteboard

The tutor never draws with brittle raw pixel coordinates. Instead, it streams spoken sentences alongside structured whiteboard tool calls (`write_text`, `write_math`, `draw_svg`, `plot_function`, `mark_landmarks`, `point_at`, `focus_viewport`, and `edit_element` / `remove_element` scoped strictly to AI-owned elements so student strokes are never overwritten):

- **Depth-1 speech prefetch:** While sentence _n_ plays (via local **MediaPipe Phonon TTS** or cloud `gemini-3.8-flash-lite-tts`), sentence _n + 1_ is synthesized in parallel.
- **Ordered timeline:** Camera framing, 300–600 ms drawing animations, and spoken audio execute in lockstep and are logged as immutable `Session_Event` records for deterministic replay.

### 4. Multiplatform Hybrid Inference Bridge

For Companion Tools (Summarize, Translate, Quiz, True/False) and Session Summaries, Dwino AI uses a unified Dart **Hybrid Bridge** that prefers zero-cost on-device models and falls back to `gemini-3.5-flash-lite` in the cloud:

- **Android:** Native Kotlin handlers over `MethodChannel` / `EventChannel` wrapping the Firebase AI Logic Android hybrid SDK (ML Kit Prompt API).
- **iOS & macOS:** Local [`firebase_ai_hybrid_apple`](app/packages/firebase_ai_hybrid_apple) Swift plugin wrapping Apple Foundation Models + cloud fallback.
- **Web:** Dart `js_interop` bindings to the Chrome Prompt API / Gemini Nano (Chrome Desktop 139+) + cloud fallback.

### 5. Local-First Memory & Semantic Search

Student `Session_Observation`, `Session_Summary`, and Companion results are chunked and synced incrementally into a per-user **SQLite** database (`sqlite_async` / WASM OPFS on Web) with **FTS5** keyword indexing and **on-device vector embeddings** (`mediapipe_retrieval` + `embeddinggemma-2-text-vision-440m.litertlm`), giving the tutor and search screen fast, private, offline-capable recall.

---

## Built with Kiro

Dwino AI was engineered end-to-end using **Kiro's spec-driven workflow**, combining formal specifications, property-based verification, steering rules, MCP tooling, and domain skills:

| Kiro Capability                                 | How It Was Used in Dwino AI                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ----------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Spec-Driven Development** (`.kiro/specs/`)    | **6 structured specs** (`requirements.md`, `design.md` / `bugfix.md`, `tasks.md`), anchored by [`01-dwino-ai-platform`](.kiro/specs/01-dwino-ai-platform/requirements.md) (53+ requirements, data models, Firestore security rules, and phased tasks) alongside focused specs like [`spooky-ui-style`](.kiro/specs/spooky-ui-style/requirements.md), [`startup-loading-and-browser-capability-rework`](.kiro/specs/startup-loading-and-browser-capability-rework/bugfix.md), [`mediapipe-web-asset-urls`](.kiro/specs/mediapipe-web-asset-urls/bugfix.md), [`onboarding-age-and-on-device-model-fixes`](.kiro/specs/onboarding-age-and-on-device-model-fixes/bugfix.md), and [`debuggable-error-logs`](.kiro/specs/debuggable-error-logs/bugfix.md). |
| **Property-Based Testing** (`kiri_check`)       | **63 property test files** containing **141+ `property(...)` checks** in `app/test/` validating formal correctness properties from `design.md`—including whiteboard coordinate bounds, eraser stroke-splitting, AI element ownership isolation, Silero VAD framing invariance, browser capability gates, credit math, and self-test fallbacks.                                                                                                                                                                                                                                                                                                                                                                                                       |
| **Steering Documents** (`.kiro/steering/`)      | 4 persistent steering files ([`product.md`](.kiro/steering/product.md), [`structure.md`](.kiro/steering/structure.md), [`tech.md`](.kiro/steering/tech.md), [`rules.md`](.kiro/steering/rules.md)) keeping architecture boundaries, Riverpod/repository layering, i18n rules, and design tokens consistent across every generated change.                                                                                                                                                                                                                                                                                                                                                                                                            |
| **MCP Integration** (`.kiro/settings/mcp.json`) | Configured the **Dart MCP server** (`dart mcp-server`) for live analyzer diagnostics, symbol resolution, and test feedback inside the agent loop.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| **Agent Skills** (`.kiro/skills/`)              | **8 specialized skills** covering Firestore rules creation & security auditing, Firebase Auth, Remote Config, Analytics, Crashlytics, and AI Logic.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |

---

---

## Architecture Diagrams

For full component specs, data schemas, and edge cases, see [design.md](.kiro/specs/01-dwino-ai-platform/design.md) and [requirements.md](.kiro/specs/01-dwino-ai-platform/requirements.md).

### System Overview

```mermaid
flowchart LR
  Student(["Student<br/>Voice · Whiteboard · Study Material"])

  subgraph App["Dwino AI Flutter App (Android · iOS · macOS · Web)"]
    direction TB
    Encoder["1 FPS Turn Video Encoder (MP4)"]
    Search["Local Index & Retrieval<br/>SQLite FTS5 · EmbeddingGemma"]
    Bridge["Inference Router & Hybrid Bridge"]
  end

  end

  subgraph OnDevice["On-Device Hybrid Models"]
    LocalLLM["ML Kit Prompt API (Android)<br/>Apple Foundation Models (iOS/macOS)<br/>Chrome Prompt API / Gemini Nano (Web)"]
  end

    Core["Auth · Firestore · Remote Config · App Check"]
  end

  end

  Student --> UI
  UI --> Voice
  Encoder --> Bridge
  UI --> Search
  Bridge -->|"Prefer on-device"| LocalLLM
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
  S->>A: Draws on whiteboard and speaks

  S->>A: Draws on whiteboard and speaks
  A->>A: Silero VAD + Smart Turn v3.2 detect turn end
  A->>A: Encode turn as 1 FPS MP4 (board + audio)
  A->>G: Send MP4 turn + memory & session context
  loop Streamed response
    G-->>A: Streamed explanation sentence
    A->>A: Animate on board in sync with speech
    G-->>A: Whiteboard tool call (draw, plot, LaTeX, point)
    A->>A: Animate on board in sync with speech
  end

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
