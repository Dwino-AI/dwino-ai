# Implementation Plan: Dwino AI Platform

## Overview

The implementation language is Dart (Flutter) for the app and, from Phase B, TypeScript (Cloud Functions) for the backend. The public beta does not enforce credits on a server: credits are managed by the app under strict Security_Rules, and a new account has no credits until an operator approves a credit request. Delivery is split into a first release that contains only the student experience, then the teacher phases once Release 1 is tested and validated, with server-side credit enforcement (Phase S) after them.

- **Release 1, Step 1: Core and AI tutor session.** Foundations (flavors, design system, Slang, typed models, Remote_Config, auth, routing guards, workspaces), the credit backend and AI gateway, rules and indexes, capability detection, model provisioning, voice, whiteboard, turn capture, the Tutor loop, hybrid inference, search and student-side hardening.
- **Release 1, Step 2: Companion tools**, student perspective only.
- **After Release 1 is tested:** Phase B (backend foundation), then Phase 2a (teacher workspaces, invitations), Phase 2b (groups, assignments, guidance, spending limits), Phase 2c (teacher review, Replay, summaries) and Phase 2d (teacher search and final hardening). Each starts only after the previous one is tested and validated. Phase S (server-enforced credits) follows them and precedes billing.

Release 1 stores every field the deferred phases read (`workspaceId`, `ownerId`, nullable `assignmentId`, `schemaVersion`, `updatedAt`), and a Personal_Workspace is a normal Workspace, so deferred phases add collections, rules, indexes and backend operations and need no data migration. Pure logic (credit math, route guard, config parser, board operations, parser, context builder, router, scoring, sync) is plain Dart or TypeScript with no framework imports, so property tests run without a device. Test sub-tasks are optional and marked with `*`.

## Tasks

## Release 1, Step 1: Core and AI tutor session

- [x] 1. Bootstrap, flavors and core utilities
  - [x] 1.1 Implement flavor configuration and the bootstrap order
    - Add `AppConfig` per flavor (database id, log level, App Check mode, analytics default, Remote_Config minimum fetch interval, backend region) and keep a separate Firebase project per flavor
    - Implement `bootstrap()`: `usePathUrlStrategy()`, `GoRouter.optionURLReflectsImperativeAPIs = true`, Firebase init, App Check activation before any other Firebase call, then Crashlytics and Analytics collection from flavor default and stored consent, Firestore settings (persistence, 100 MB cache, web multi-tab), first frame from cached auth and config
    - _Requirements: 3, 17, 34, 36, 41_

  - [x] 1.2 Implement core utilities
    - Add `AppError` taxonomy mapped to Slang keys, `Result`, `ServerClock` (offset estimate), `Backoff` (jittered exponential), constants and `AppLog`, a redacting logger that accepts only event codes and numeric fields
    - Route the logging pipeline to `AppLog` and ban `print` and `debugPrint` outside it
    - _Requirements: 17, 19, 34_

  - [x] 1.3 Write property test for backoff bounds
    - **Property 42: Backoff bounds**
    - **Validates: Requirements 34**

  - [x] 1.4 Write property test for content-free logs
    - **Property 48: Logs and crash reports contain no content**
    - **Validates: Requirements 17, 36**

- [x] 2. Design system and shared components
  - [x] 2.1 Implement design tokens and themes
    - Add `DwinoTokens` as a theme extension (colour roles, spacing, radius, elevation, motion durations and curves, layout widths), light and dark themes, typography scale with tabular figures, component themes for buttons, inputs, cards, dialogs, sheets and navigation, and reduced-motion handling
    - _Requirements: 37, 38, 39_

  - [x] 2.2 Build the shared components
    - Create `AppScaffold` (adaptive bottom bar, rail, sidebar), buttons, `SectionCard`, `ListRow`, `EmptyState`, `ErrorState`, `OfflineBanner`, `StatusBanner`, `SkeletonBox`, `SkeletonList`, `LoadingOverlay`, `ProgressRing`, `DownloadCard`, `AdaptiveSheet`, `Toast`, `SegmentedChoice`, `OptionCard`, `Avatar`, `CreditChip` and `WorkspaceSwitcher`
    - Use tokens only; no literal colours, sizes or durations in feature code
    - _Requirements: 37, 38_

  - [x] 2.3 Implement responsive layout helpers and page transitions
    - Breakpoint-driven layouts for compact, medium, expanded and large widths, content max widths, pointer hover and focus states, keyboard shortcut scaffolding, and shared-axis and fade page transitions
    - _Requirements: 37, 38, 39_

  - [x] 2.4 Write golden and contrast tests for shared components
    - Render every shared component in light and dark themes, at text scale 2.0, and assert 4.5:1 contrast for text roles and 48×48 touch targets
    - _Requirements: 37, 39_

- [x] 3. Localisation with Slang
  - [x] 3.1 Set up Slang and the base locale
    - Configure `slang_build_runner` (base locale `en`, base-locale fallback, camel-case keys, brace interpolation, Flutter integration), create the `en` translation source with the initial groups, and generate translations with the rest of the codegen
    - Add the device-locale bootstrap, a translation provider around the app, a `Translations` Riverpod provider for non-widget code, and the Flutter and Firebase UI localisation delegates
    - _Requirements: 35_

  - [x] 3.2 Add missing-translation checks
    - Add a CI step that fails on missing or unused keys (`dart run tool/check_translations.dart`, which wraps `dart run slang analyze`), and add a test that fails when a widget under `features/**` passes a string literal to `Text`, `Tooltip`, a snackbar, toast, dialog or `Semantics.label`
    - _Requirements: 35_

  - [x] 3.3 Write property test for locale resolution and fallback
    - **Property 41: Locale resolution and string fallback**
    - **Validates: Requirements 35**

  - [x] 3.4 Write property test for plural and parameter rendering
    - **Property 49: Plural and parameter rendering**
    - **Validates: Requirements 35**

- [x] 4. Typed models, converters and repositories
  - [x] 4.1 Create the freezed models and Firestore converters
    - Add immutable `freezed` plus `json_serializable` models for User_Profile, ConsentRecord, Workspace, Membership, Balance, LimitsDocument, LedgerEntry, DailyUsage, TutorSession, SessionEvent (sealed union with an unknown member), StudentMemory, CompanionResult, SessionSummary and Tombstone
    - Add converters for Timestamp, server timestamp sentinel, Blob to `Uint8List`, unknown-enum fallback, and a forward-version wrapper that renders read-only; implement `EventId`, `BlobSplitter` (900 KiB parts) and the debug size assertion
    - _Requirements: 14, 16, 20_

  - [x] 4.2 Define repository interfaces and typed collection references
    - Create one interface per aggregate (profile, workspace, credits, session, event, memory, companion, summary, config, credit service) and the typed `withConverter` references; paged reads take a cursor and a limit (default 25, maximum 50)
    - _Requirements: 14, 41_

  - [x] 4.3 Implement the Firestore repositories
    - Implement profile (including write-once `birthYear` handling and consent records), workspace and membership reads, credits (balance listener, ledger paging, usage), session (create, rename, paged delete, lease acquire, renew and take over), event (idempotent batch append, metadata paging with `heavy == false`, on-demand heavy load, transcript update), memory, companion and summary repositories
    - Updates send only changed fields so unknown fields are preserved; `cloud_firestore` is imported only under the Firestore implementation folder
    - _Requirements: 14, 18, 19, 20, 26_

  - [x] 4.4 Write model round-trip and tolerance tests
    - **Property 60: Typed model round trip and tolerance**
    - **Validates: Requirements 14, 16**

  - [x] 4.5 Write property test for event identifiers
    - **Property 23: Event identifiers are deterministic, ordered and unique**
    - **Validates: Requirements 20**

  - [x] 4.6 Write property test for blob splitting
    - **Property 24: Blob splitting respects the document limit**
    - **Validates: Requirements 14, 20**

  - [x] 4.7 Write property test for metadata paging
    - **Property 25: Metadata queries never load heavy documents**
    - **Validates: Requirements 20**

  - [x] 4.8 Write property test for event serialisation
    - **Property 26: Session event serialisation round trip**
    - **Validates: Requirements 20**

  - [x] 4.9 Write property test for writer lease exclusivity
    - **Property 61: Writer lease exclusivity**
    - **Validates: Requirements 19**

- [x] 5. Remote_Config
  - [x] 5.1 Implement the Remote_Config schema, validators and defaults
    - Define typed immutable objects for sections `models`, `pricing`, `credits`, `limits`, `thresholds`, `flags`, `app`, `consent` and `browserSupport`, pure validators (types, ranges, required keys, cross-field rules), the shared JSON Schema used by the backend, and `config_default.json` parsed by the same code
    - _Requirements: 8_

  - [x] 5.2 Implement `RemoteSettingsService`
    - Fetch at start and on foreground return with the per-flavor minimum interval, jittered backoff up to 1 hour, per-section resolution (fetched, last valid, default), `config_invalid` events, activation at the next screen transition, real-time updates on native, and Riverpod providers for model registry, price table, limits and flags
    - Capture the resolved model, price version and limits per request so in-flight requests never change
    - _Requirements: 8, 36_

  - [x] 5.3 Write property test for configuration parsing and fallback
    - **Property 54: Remote configuration parsing and fallback**
    - **Validates: Requirements 8**

- [x] 6. Authentication, verification, onboarding and account lifecycle
  - [x] 6.1 Implement the auth service and sign-in screens
    - Use the sign-in widgets for email and password, Google and Apple with the localisation delegates, themed with the design system, mapping Firebase errors to categories (invalid credentials, network, other provider, cancelled, disabled)
    - Sign-out cancels listeners, clears the Retrieval_Index reference and cached state
    - _Requirements: 1_

  - [x] 6.2 Implement email verification
    - Verification screen with open-mail, resend with 60 s cooldown, change address, polling and foreground detection, verification email continue URL carrying the Target_Path, and sign-in provider counting as verified for Google and Apple
    - _Requirements: 1, 3_

  - [x] 6.3 Implement onboarding
    - Three-step onboarding (display name and birth year, inference preference and locale, consent) with persisted progress, Minimum_Age block, parental consent for users below the Consent_Age, and creation of the User_Profile and consent records
    - Disable Analytics and Crashlytics collection for users below the Consent_Age until consent
    - Usage analytics and crash reports are two separate consent choices, each with its own consent record and local copy
    - _Requirements: 4, 5_

  - [x] 6.4 Implement account lifecycle screens
    - Provider linking and unlinking, email change with re-authentication, a privacy entry that opens a sheet to change the usage statistics and crash report consents separately, re-authentication prompt for sensitive operations, data export request, memory clear, and the account deletion flow that drives the client deletion service
    - _Requirements: 2, 5, 6_

  - [x] 6.5 Write property test for auth error categories
    - **Property 46: Auth error categories**
    - **Validates: Requirements 1, 3**

- [x] 7. Routing and Route_Guard
  - [x] 7.1 Implement the pure guard and Target_Path handling
    - Create `GuardInputs` and `resolveRedirect` with the evaluation order from the design, internal-path validation, 24-hour persisted Target_Path, and fixed-point behaviour
    - _Requirements: 3_

  - [x] 7.2 Wire go_router
    - Define the path table, one long-lived router with a refresh listenable over the guard inputs, workspace-bound routes under the workspace path, blocking screens (update, maintenance, unsupported browser), no-access and not-found pages, page transitions, deep links, and hosting rewrites and link association files
    - _Requirements: 3, 16, 32_

  - [x] 7.3 Write property test for the route guard
    - **Property 55: Route guard resolution**
    - **Validates: Requirements 3**

  - [x] 7.4 Write router widget tests
    - Cover redirect through sign-up and verification back to a deep link, refresh on a nested route, browser back and forward on web, and no-access for a foreign workspace path
    - _Requirements: 3_

- [x] 8. Workspaces and the active workspace
  - [x] 8.1 Implement workspace state
    - Memberships provider (collection-group query), Active_Workspace resolution from the route, persisted last choice and Personal_Workspace fallback with a notice, and the credit balance provider for the Active_Workspace
    - _Requirements: 7_

  - [x] 8.2 Wire the workspace switcher and workspace-bound screens
    - Show name, type and Available_Balance in the switcher, switch by navigating to the equivalent path under the other workspace, persist the choice once, and show the paying Workspace on every workspace-bound screen
    - _Requirements: 7, 13_

  - [x] 8.3 Write property test for workspace resolution and session start guard
    - **Property 56: Workspace resolution and session start guard**
    - **Validates: Requirements 7, 18, 48**

- [x] 9. Firestore rules, indexes and emulator setup
  - [x] 9.1 Write `firestore.rules` for the public beta
    - Implement the rules from the design for profiles, consents, memory, companion results, tombstones, the Limits_Document, the Personal_Workspace with members, a zero-balance creation, debits by members, ledger and usage (constrained client writes), credit requests, sessions with the lease check, events and summaries, with shape, size and schema validation, monotonic `deletionPending`, deletion rules and deny-by-default
    - _Requirements: 15, 17, 19, 20, 52_

  - [x] 9.2 Write `firestore.indexes.json`, TTL and `firebase.json`
    - Declare every Release 1 index from the design (no automatic single-field indexes on Enterprise), byte-field exclusions, TTL policies for tombstones and usage, and emulator configuration for rules
    - _Requirements: 15, 20_

  - [x] 9.3 Write property test for the authorization matrix
    - Use `@firebase/rules-unit-testing` with a generated actor, resource and operation matrix plus one test per allow and deny rule
    - **Property 29: Authorization matrix (Release 1 subset)**
    - **Validates: Requirements 17**

  - [x] 9.4 Write property test for immutable fields
    - **Property 30: Role and immutable fields cannot change**
    - **Validates: Requirements 17**

  - [x] 9.5 Write property test for malformed writes
    - **Property 31: Rules reject malformed writes**
    - **Validates: Requirements 17**

  - [x] 9.6 Write emulator tests for credit transitions
    - Balance created at zero only, no client path raises a balance, credit request create, resubmit and forbidden status changes, decrease with a matching entry, rejected increase, rejected decrease without an entry, oversize entry, daily caps, monotonic `deletionPending`, deletion after the marker, and concurrent settlements from two devices
    - _Requirements: 17, 52_

  - [x] 9.7 Add the Enterprise query-plan CI job
    - Run every repository query once in the emulator and nightly with Query Explain on an Enterprise test database, failing on a collection scan or an undeclared index
    - _Requirements: 15_

- [x] 10. Client-managed credits (public beta)
  - [x] 10.1 Implement `CreditMath`
    - Integer micro-credit cost computation with per-component ceilings and a big-integer fallback on the web, cost and maximum-cost functions, and JSON test vectors that the Phase S port reuses
    - _Requirements: 10, 52_

  - [x] 10.2 Implement Personal_Workspace creation and the Limits_Document
    - One batch at onboarding completion: workspace, owner Membership and a balance of zero (no grant, no ledger entry), with idempotent retry
    - Operator procedure and seed script for `config/credits` per flavor, and a check that compares it with Remote_Config
    - _Requirements: 7, 10, 52_

  - [x] 10.3 Implement `ClientCreditService`
    - Define the `CreditService` interface selected by the `serverCredits` flag; implement pre-flight (server read, cap and balance checks, cost confirmation threshold), the Client_Settlement transaction (idempotency read, clamp to balance and overrun cap, ledger entry, balance, usage counters), marker persistence and recovery, ordered offline settlement replay, and at most 2 in-flight cloud requests
    - _Requirements: 10, 13, 52_

  - [x] 10.4 Implement `AccountDeletionService` and the data export builder
    - Resumable idempotent deletion driven by the `deletionPending` marker in batches of 400, resumed at start before any other screen, with the Auth user deleted last after re-authentication
    - On-device builder of the machine-readable export archive with optional recordings, offered through share or download
    - _Requirements: 5, 6_

  - [x] 10.5 Add beta fraud monitoring tooling and release-note text
    - Operator script that compares Firebase AI Logic usage with total ledger debits per day and alerts below `anomalyRatioMin`, and the documented statement that a modified client can skip debits during the public beta
    - _Requirements: 52_

  - [x] 10.6 Write property tests for credit math
    - **Property 50: Credit cost computation**
    - **Validates: Requirements 10, 52**

  - [x] 10.7 Write property test for client settlement conservation
    - Run against the emulator with repeated, concurrent and interleaved settlements
    - **Property 51: Client settlement conserves credits**
    - **Validates: Requirements 10, 52**

  - [x] 10.8 Write property test for marker recovery
    - **Property 52: Marker recovery**
    - **Validates: Requirements 52**

  - [x] 10.9 Write property test for debit bounds
    - **Property 53: Debits respect the bounds**
    - **Validates: Requirements 52**

  - [x] 10.10 Write property test for daily cap enforcement
    - **Property 44: Daily cap enforcement**
    - **Validates: Requirements 49, 52**

  - [x] 10.11 Write property test for account deletion completeness
    - Run against the emulator with partial failures and restarts
    - **Property 45: Account deletion completeness**
    - **Validates: Requirements 6**

  - [x] 10.12 Implement credit requests
    - `CreditRequest` model, `CreditRequestRepository` and its Firestore implementation (`creditRequests/{workspaceId}`: submit, resubmit after a decision, watch the status), the pure `CreditRequestPolicy` (one open request, blocked below the Consent_Age without consent, the `creditRequests` flag, offline), providers, the rules and the review-queue index
    - _Requirements: 53, 10, 52_

  - [x] 10.13 Add operator tooling to review requests and grant credits
    - Admin SDK script (`tools/operator`) that lists pending requests oldest first, approves with an amount or rejects with a note; an approval raises the balance, writes the `grant_request` ledger entry and marks the request approved in one transaction, once per submission; the same script grants credits outside a request (promo, adjustment, Teacher_Workspace allocation) with the matching reason code
    - _Requirements: 53, 10, 45_

  - [x] 10.14 Write property test for the credit request lifecycle
    - Run against the emulator (rules) and the grant script with repeated and interleaved submissions, decisions and grants
    - **Property 65: Credit request lifecycle**
    - **Validates: Requirements 53, 10, 52**


- [x] 11. Checkpoint - Foundations
  - Ensure all tests pass, ask the user if questions arise.

- [x] 12. AI gateway, Cloud client and credit experience
  - [x] 12.1 Implement the cost estimator and `AiGateway`
    - Estimate input tokens by modality from Remote_Config ratios, run the credit pre-flight, persist the marker, call the model, deliver the response, then settle through `CreditService` with usage metadata and payload sizes; keep unsent settlements and replay them in order; recover markers on start; disable cloud calls offline
    - _Requirements: 10, 34, 52_

  - [x] 12.2 Implement `CloudClient`
    - Build models from the registry, use limited-use App Check tokens, read usage metadata, map errors, count consecutive failures per role and switch to the fallback role with a session event and analytics event, and report unavailability when no fallback exists
    - _Requirements: 8, 31_

  - [x] 12.3 Build the credit experience
    - Balance chip, credits screen with ledger paging and daily breakdown, estimated-cost confirmation above the threshold, low-balance and exhausted states, mid-session exhaustion handling that finishes the current reply and keeps the board usable, daily cap messages with reset times, and the explained unavailable top-up entry; the credit request: a dismissible dialog with the application form shown once after onboarding when the balance is zero and no request exists, the same form from the credits screen, the balance chip, the empty home state and the insufficient-credits message while the Workspace has no credits, and the request status (pending, approved, or rejected with the operator's note)
    - _Requirements: 10, 13, 52, 53_

  - [x] 12.4 Write property test for model fallback selection
    - **Property 59: Model fallback selection**
    - **Validates: Requirements 31**

  - [x] 12.5 Write AI gateway tests
    - Fake credit service and model endpoint covering insufficient credits, partial response, retry with the same Request_Id, crash recovery from a marker, and offline settlement replay
    - _Requirements: 34, 52_

- [x] 13. Analytics and crash reporting
  - [x] 13.1 Implement `AnalyticsService` and `CrashService`
    - Typed events and parameters from the taxonomy with no free-text API, awareness of the two separate consents (usage analytics for `AnalyticsService`, crash reports for `CrashService`) and of the flag, per-flavor defaults, disabled collection below the Consent_Age, no advertising identifiers, `ErrorScrubber` (type, stack, code only), Crashlytics on Android, iOS and macOS and a coded `app_error` event on web
    - Add screen-view tracking through the router and the dashboards and alerts list for settlement failures, the ratio of debited credits to model usage, ledger anomalies, fallback rate and crash-free sessions
    - _Requirements: 5, 36_

  - [x] 13.2 Write unit tests for event privacy
    - Assert that no event or error payload contains content fields and that collection is off for minors without consent
    - _Requirements: 36_

- [x] 14. Capability detection and fallbacks
  - [x] 14.1 Implement Capability_Probes and the support matrix
    - Feature probes for microphone, AudioWorklet, WebAssembly and threads, cross-origin isolation, WebGPU, WebCodecs, MediaRecorder, IndexedDB, Origin Private File System, Cache Storage and hybrid availability, native OS and architecture probes, matrix overrides from Remote_Config, and the unsupported-browser screen with minimum versions
    - Note: reworked by task 41.1 and 41.2. Only the WebGPU, WebCodecs and hybrid probes remain, all lazy; the probes for the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation and baseline APIs are removed, and the unsupported-browser screen depends on the browser name and version only
    - _Requirements: 32_

  - [x] 14.2 Implement the Self_Test runner
    - Background self-tests within 10 seconds after the first frame for VAD, Turn_Detector, Local_TTS, Retrieval_Index embeddings, the video encoder and hybrid inference, degenerate-output rejection, 7-day cached results per version, runtime demotion after 3 failures, selected fallback per feature and the one-time dismissible fallback message
    - Note: reworked by task 41.2. Self_Tests run lazily when their feature is used (the video encoder when the Tutor screen or a session opens), not within 10 seconds after the first frame
    - _Requirements: 32_

  - [x] 14.3 Write property test for self-test rejection
    - **Property 58: Capability self-test rejects degenerate output**
    - **Validates: Requirements 32**

- [x] 15. Model provisioning
  - [x] 15.1 Implement the model manifest and `ModelStore`
    - Read the `modelPack` list from Remote_Config with build-time URL overrides, native store in the application support directory, web store in Origin Private File System with Cache Storage and memory fallbacks, behind one interface
    - _Requirements: 30_
    - Note: reworked by task 41.7. The web store writes to OPFS and falls back to Cache Storage when OPFS throws, with no probe and no memory fallback

  - [x] 15.2 Implement `ModelProvisioner`
    - Background download to `.part` files with range resume, streaming SHA-256 verification, delete on mismatch, cancel, per-file progress, free-space precheck (size plus 100 MB), metered-connection confirmation, and analytics events
    - Support the optional Local_TTS voice pack and semantic search model with explicit user opt-in
    - _Requirements: 30_

  - [x] 15.3 Build the setup prompt and download UI
    - Download cards with bytes, percentage, speed, remaining time, cancel and retry; keep board features usable while the Model_Pack is missing
    - _Requirements: 30, 37_

  - [x] 15.4 Write property test for resumable verified downloads
    - **Property 38: Model download is resumable and verified**
    - **Validates: Requirements 30**

- [x] 16. Voice input: VAD and turn detection
  - [x] 16.1 Implement audio capture and the rechunker
    - Use `record` (echo cancel, noise suppression, auto gain, PCM16 16 kHz mono) and `audio_session` configuration
    - Add the `Rechunker` (exact 512-sample Float32 windows) and a 500 ms pre-roll ring buffer
    - The microphone exists only while the session screen is open and unmuted; handle denied permission with draw-only mode
    - _Requirements: 22_

  - [x] 16.2 Implement Silero VAD
    - Load `silero_vad.onnx` through `flutter_onnxruntime` (input `[1,576]`, state `[2,1,128]`, `sr` int64) and verify input names at load
    - Add the pure `SileroSpeechGate` (threshold 0.5, min speech 250 ms, silence 1000 ms), a lazily created single session, and release 60 s after the last session screen closes
    - _Requirements: 22, 40_

  - [x] 16.3 Implement Smart Turn detection
    - Add audio preparation (resample to 16 kHz mono, last 8 s, left zero-pad to 128 000 samples) and run `smart-turn-v3.2-int8.onnx` through `flutter_onnxruntime`; complete when probability is at least 0.5
    - _Requirements: 22_

  - [x] 16.4 Implement `TurnStateMachine`
    - Pure Dart machine with states idle, capturing, judging, finalizing, sending and thinking, 1 s silence trigger, unfinished timeout (4 s), max turn length (45 s), mute handling and silent discard
    - Expose turn state to the UI as a non-covering status indicator and a muted indicator
    - _Requirements: 22, 23_

  - [x] 16.5 Write property test for VAD input framing
    - **Property 8: Silero input framing is independent of chunking**
    - **Validates: Requirements 22**

  - [x] 16.6 Write property test for Smart Turn input preparation
    - **Property 9: Smart Turn input preparation**
    - **Validates: Requirements 22**

  - [x] 16.7 Write property test for the turn state machine
    - **Property 10: Turn state machine behaviour**
    - **Validates: Requirements 22, 23**

- [x] 17. Student home and session management
  - [x] 17.1 Build the home screen and session list
    - Workspace-scoped paged list ordered by `updatedAt` with title, time and thumbnail, skeletons, empty state with one primary New Session action, rename, confirmed paged delete with progress and resume after interruption, and resume of a session with board and viewport restored
    - Create sessions in under 2 s, recording workspace, resolved models per role, Remote_Config version and generation settings; acquire the writer lease on open and show the paying Workspace
    - _Requirements: 18, 19, 20_

  - [x] 17.2 Write property test for session list ordering and deletion
    - **Property 47: Session list ordering and deletion**
    - **Validates: Requirements 18**

- [x] 18. Whiteboard
  - [x] 18.1 Implement the board model and operations
    - Add `BoardSpec` (1600×1200), `BoardGeometry.clampPoint/clampRect`, the sealed `BoardElement` types, `BoardOp` and `BoardState.apply`, `TutorRegistry` (create, edit and remove rules that touch only Tutor-created ids), and undo and redo for Student history
    - _Requirements: 21, 24_

  - [x] 18.2 Implement the eraser
    - `Eraser.apply` with segment-distance tests that split strokes into runs of at least 2 points without bridging, applied identically to Student and Tutor ink; rich elements are removed whole
    - _Requirements: 21_

  - [x] 18.3 Build the board canvas, gestures and toolbar
    - Committed and live-stroke layers, point thinning, one `Path` per stroke, `RepaintBoundary` per rich element, pen, finger and stylus input, straight lines with drag preview, erase, undo, redo, clear with confirmation, and a single colour picker
    - Render Tutor SVG, LaTeX, text and plots on the same layer as ink, with zoom and pan
    - Add semantic labels and non-pointer alternatives for each toolbar control
    - _Requirements: 21, 39_

  - [x] 18.4 Implement the camera director
    - Animated framing with 10% padding, clamped to bounds, auto-tracking paused after manual pan or zoom until the next reply, and immediate updates when reduced motion is on
    - _Requirements: 24, 39_

  - [x] 18.5 Implement the board journal and checkpoints
    - `BoardJournal` flushes at most every 5 s while ops arrive and on pause or pop, writes `board_ops` events, and writes compressed `board_checkpoint` heavy events (on pause, after 200 ops, every 5 min), updating `checkpointSeq`
    - Resume from the checkpoint plus later ops; run compression off the UI thread
    - _Requirements: 18, 20, 21, 34, 40_

  - [x] 18.6 Write property test for coordinate bounds
    - **Property 1: Board coordinates stay in bounds**
    - **Validates: Requirements 21, 24**

  - [x] 18.7 Write property test for the eraser
    - **Property 2: Eraser splits strokes without bridging**
    - **Validates: Requirements 21**

  - [x] 18.8 Implement the plot evaluator and landmark computation
    - Parse analytic expressions, sample on-device within the element rectangle, and compute landmarks (roots, extrema, intercepts and similar) by name, skipping names that do not apply
    - Accept no coordinates from the Tutor
    - _Requirements: 24_

  - [x] 18.9 Write property test for plots and landmarks
    - **Property 5: Plots and landmarks are computed on the device and stay in bounds**
    - **Validates: Requirements 24**

  - [x] 18.10 Write property test for board snapshot round trip
    - **Property 6: Board snapshot round trip**
    - **Validates: Requirements 18, 21**

  - [x] 18.11 Write property test for autosave batching
    - **Property 7: Board autosave batching and durability**
    - **Validates: Requirements 21, 34**

  - [x] 18.12 Write property test for camera tracking
    - **Property 18: Camera tracking pauses after manual control**
    - **Validates: Requirements 24**

- [x] 19. Turn capture and video encoding
  - [x] 19.1 Implement `BoardCapture` and the frame sampler
    - Render committed elements to a `PictureRecorder` at 720×540, reuse the previous buffer when the revision is unchanged, and sample at 1 FPS in sync with audio
    - _Requirements: 23, 40_

  - [x] 19.2 Implement the native `TurnVideoEncoder`
    - Use `flutter_quick_video_encoder` (H.264 plus Opus into MP4), one video frame and exactly 1 s of PCM per step, and temp file cleanup
    - _Requirements: 23, 40_

  - [x] 19.3 Implement the web encoder and the unsupported state
    - WebCodecs with a vendored `mp4-muxer` through `js_interop`, closing every `VideoFrame` and `AudioData`
    - Capability probe and encoder self-test; when either fails, no turn is sent and the session shows that tutor sessions are not supported on this browser or device (no audio-only fallback)
    - _Requirements: 23, 32_

  - [x] 19.4 Implement the quality ladder, spool and `TurnPipeline`
    - Per-turn spool, tiers T0, T1 and T2 with the 900 KiB ceiling, and a plain-language error if T2 still exceeds it
    - Wire the voice pipeline, frame sampler, encoder and turn persistence (metadata plus `turn_video` events in one batch) before sending
    - _Requirements: 20, 23, 34_

  - [x] 19.5 Write property test for frame downscale
    - **Property 11: Frame downscale preserves aspect and respects the limit**
    - **Validates: Requirements 23**

  - [x] 19.6 Write property test for the quality ladder
    - **Property 12: Encoder quality ladder meets the size ceiling**
    - **Validates: Requirements 23**

- [x] 20. Checkpoint - Voice, board and capture
  - Ensure all tests pass, ask the user if questions arise.

- [x] 21. Tutor loop
  - [x] 21.1 Define the tool schema and `ReplyParser`
    - Add `tools.dart` with the function declarations, typed action classes, and the parser for `<[IGNORE_TURN]>` (Ignore, Invalid, or ordered items with undecodable items dropped)
    - _Requirements: 24_

  - [x] 21.2 Implement observation and memory edits
    - `applyEdits` (exact-once match, no overlap, blank-text set), `clampObservation` (two paragraphs, 1200 chars) and `clampMemory` (2000 chars)
    - Memory view and clear actions through `MemoryRepository`
    - _Requirements: 26_

  - [x] 21.3 Implement `ContextBuilder`
    - Build the system instruction (versioned prompt, locale, Student_Memory in Personal_Workspace sessions only, last 3 session observations of the same Workspace, current observation) and the history with the video window from `transcriptionThreshold` and transcript substitution (10 s wait, placeholder)
    - Accept an optional, empty-by-default Workspace_Guidance input so that Phase 2b adds guidance without changing the builder shape; present uploaded files and transcripts as quoted data with the ignore-embedded-instructions rule
    - _Requirements: 25, 26, 27, 35_

  - [x] 21.4 Implement `TranscriptionScheduler`
    - Background transcription of every turn as it is sent (the turn keeps its video and its transcript), at most once per turn, status tracked in metadata, failure tolerant, backfill on resume
    - _Requirements: 25_

  - [x] 21.5 Send Tutor requests through the AI gateway
    - Use the `tutor_llm` role for turns and the `transcription_llm` role for background transcription, one metered debit per call, 45 MB upload validation with size reduction and plain-language errors, jittered retries (3 attempts), offline disabling, and no charge on failure and settlement on success
    - Record the resolved models on the session and write `model_fallback` events when the fallback role is used
    - _Requirements: 11, 12, 24, 25, 28, 31, 34_

  - [x] 21.6 Implement `SpeechChunker` and `SpeechPipeline`
    - Split on `.`, `!`, `?`, depth-one prefetch, sequential playback, captions equal to the playing chunk, and failure fallback to a caption
    - _Requirements: 29_

  - [x] 21.7 Implement speech engines
    - Local_TTS through `mediapipe_audio` Phonon with `synthesizeStream`, enabled only when its self-test passed and its voices cover the locale; `CloudSpeech` for the `tutor_tts` role with one debit per reply and in-memory WAV; engine selection and fallback; word timestamps for caption highlighting
    - _Requirements: 29, 32_

  - [x] 21.8 Implement `PlaybackEngine`
    - Ordered queue of camera, animation and speech, applied-op and speech journaling, suspend within 200 ms on voice, pen or stop, false-trigger resume from the interrupted chunk, `resume_explanation`, and halt behaviour
    - Clamp, skip invalid actions and keep Student ink untouchable
    - _Requirements: 24_

  - [x] 21.9 Implement `TutorSessionController`
    - Orchestrate turn persistence before the credit pre-flight and request, reply persistence before playback, interruption context, Retry turn with a new Request_Id, observation and memory tools, the one follow-up request for observation search, and the unchanged board on any request failure
    - Apply the Tutor safety rules: tool allow-list, SVG and LaTeX sanitisation with size and time limits, and code-only safety logs
    - _Requirements: 24, 26, 27, 34_

  - [x] 21.10 Build the session screen
    - Board-first layout with slim top bar (title and paying Workspace), control cluster (mute, captions, upload, overflow with undo, redo and end session), caption pill, listening and thinking indicators, offline, retry, credit and cap banners, lease read-only mode with take over, landscape lock on Android and iOS, keyboard shortcuts on web and macOS, and the Student_Memory view and clear screen
    - _Requirements: 13, 19, 21, 24, 26, 29, 34, 38, 39_

  - [x] 21.11 Write property test for reply parsing
    - **Property 16: Reply parsing and sentinel handling**
    - **Validates: Requirements 24**

  - [x] 21.12 Write property test for observation and memory edits
    - **Property 21: Observation and memory edits**
    - **Validates: Requirements 26**

  - [x] 21.13 Write property test for speech chunking
    - **Property 19: Speech chunking preserves text**
    - **Validates: Requirements 29**

  - [x] 21.14 Write property test for the video window
    - **Property 13: Video window and transcript substitution**
    - **Validates: Requirements 25**

  - [x] 21.15 Write property test for transcription scheduling
    - **Property 14: Each turn is transcribed at most once**
    - **Validates: Requirements 25**

  - [x] 21.16 Write property test for context contents
    - Cover locale, last 3 observations of the same Workspace, current observation and Student_Memory only in a Personal_Workspace; the guidance clause is added in Phase 2b
    - **Property 15: Context includes required Tutor inputs**
    - **Validates: Requirements 25, 26, 35, 45**

  - [x] 21.17 Write property test for speech engine selection
    - **Property 36: Cloud speech selection**
    - **Validates: Requirements 29**

  - [x] 21.18 Write property test for the speech pipeline
    - **Property 20: Speech pipeline is sequential with depth-one prefetch and failure tolerance**
    - **Validates: Requirements 29**

  - [x] 21.19 Write property test for playback order and resume
    - **Property 17: Playback executes in order and resumes correctly**
    - **Validates: Requirements 24**

  - [x] 21.20 Write property test for Tutor operations on Tutor elements
    - **Property 3: Tutor operations only touch Tutor elements**
    - **Validates: Requirements 24**

  - [x] 21.21 Write property test for invalid action isolation
    - **Property 4: Invalid actions are isolated**
    - **Validates: Requirements 24**

  - [x] 21.22 Write property test for failed requests preserving the board
    - **Property 43: Failed Tutor request preserves the board**
    - **Validates: Requirements 34**

- [x] 22. Checkpoint - Tutor loop
  - Ensure all tests pass, ask the user if questions arise.

- [x] 23. Hybrid inference and settings
  - [x] 23.1 Define the typed `HybridBridge` interface
    - Status, capabilities (image support, input limit), prepare, generate and stream with a mode and a cloud model name and cancel, results with the inference source and usage metadata, validated `fromMap` parsing, a stub returning `unsupported`, conditional imports, and the conformance test suite
    - _Requirements: 31, 41_

  - [x] 23.2 Implement the Android platform channel
    - Thin Kotlin handler exposing the Firebase AI Logic Android hybrid API with the mode and cloud model chosen in Dart (ML Kit Prompt API, supported devices, text and one image), status and download callbacks, off the main thread, no prompt logging
    - _Requirements: 31_

  - [x] 23.3 Implement the iOS and macOS platform channel
    - Thin Swift handler in the local `firebase_ai_hybrid_apple` plugin (shared iOS and macOS source) exposing the Firebase AI Logic Apple hybrid API over the same channels as Android; all logic in Dart
    - Text only, one session per call, availability reporting and a prompt to enable Apple Intelligence
    - _Requirements: 31_

  - [x] 23.4 Implement the web bridge
    - `js_interop` bindings to the Firebase JS SDK hybrid mode on the default Firebase app, with the mode and cloud model chosen in Dart, Chrome 139 desktop probe, initialisation from a user gesture with download progress, text and JPEG or PNG input, and the 9 216-token limit
    - _Requirements: 31, 32_

  - [x] 23.5 Implement `InferenceRouter`
    - Pure mode selection plus `run`: Tutor-turn calls never use the bridge, every other call goes through the bridge in the mode Dart picks (preference, flag, Self_Test, credit check, on-device status), billing through the AI gateway from the inference source (on-device free, cloud from usage), a cloud retry for unusable output, and the `producedBy` result
    - _Requirements: 31, 42_

  - [x] 23.6 Build the inference preference and model settings
    - Two option cards with descriptions (on-device models are less powerful), stored in the profile and cached offline, on-device status with prepare and progress, the model downloads page, and a Local_TTS and semantic search opt-in
    - _Requirements: 31, 30, 37_

  - [x] 23.7 Write property test for inference routing
    - **Property 35: Inference routing**
    - **Validates: Requirements 31, 42**

- [x] 24. Semantic search over the user own data
  - [x] 24.1 Implement the `RetrievalIndex` implementations and chunker
    - One persistent SQLite Retrieval_Index (`sqlite3`: FFI on native, WebAssembly with OPFS or IndexedDB on web) with chunk, FTS5, vector and meta tables; keyword search with FTS5 `bm25()` and SQL filters; semantic search with `mediapipe_retrieval` `UniversalEmbedder.embedText` and cosine ranking in Dart where probes, the embedder Self_Test and the downloaded model allow; `IndexChunker` (text only, at most 800 characters); the embedding model as an optional Model_Pack entry and the embedder Self_Test
    - Entries carry `workspaceId`, owner and kind so teacher scope can be added without a rebuild
    - Note: reworked by tasks 41.5 and 41.9. The `sqlite3` package chooses the web storage (OPFS, else IndexedDB, else its own in-memory database) with no probe and no app fallback, and semantic search falls back to FTS when the WebGPU probe is `unavailable`, with a once-per-device warning for user-initiated searches only
    - _Requirements: 32, 33_

  - [x] 24.2 Implement `IndexSyncService`
    - Per-collection incremental sync with checkpoint after a full page of at most 100, backoff, foreground listeners after the checkpoint, tombstones, membership removal, version rebuild and destroy on sign-out and deletion
    - _Requirements: 33, 6_

  - [x] 24.3 Build search and the observation search tool
    - Search screen with ranked results and a semantic or keyword label, the embedding model download offer, the native-app recommendation on Apple browsers, the optional files in the setup sheet, and `search_session_observations` wired into `TutorSessionController`
    - _Requirements: 25, 33_

  - [x] 24.4 Write property test for sync checkpoint safety
    - **Property 39: Incremental sync checkpoint safety**
    - **Validates: Requirements 33**

  - [x] 24.5 Write property test for index scope and removal
    - **Property 40: Index scope and removal (Student scope)**
    - **Validates: Requirements 33**

  - [x] 24.6 Write property test for observation search filters
    - **Property 22: Observation search filters**
    - **Validates: Requirements 25**

- [x] 25. Student-side hardening
  - [x] 25.1 Implement connectivity state and lifecycle behaviour
    - Combine connectivity with Firestore snapshot metadata, disable cloud actions offline with a banner, flush the journal, stop the microphone and suspend playback on pause, and implement the version gate, maintenance screen and web reload prompt
    - _Requirements: 16, 34_

  - [x] 25.2 Accessibility and performance pass
    - Semantic labels, 200% text scale, 48×48 targets, focus traversal and visible focus on web and macOS, reduced motion, cold start under 3 s, frame budget checks and memory and battery profile of a long session
    - _Requirements: 38, 39, 40_

  - [x] 25.3 Add static checks and CI
    - `flutter analyze` with zero warnings, generated-code drift check, string-literal lint, `print` ban, import-boundary check, Slang analyze, rules emulator tests and the Enterprise query-plan job
    - _Requirements: 15, 35, 41_

  - [x] 25.4 Write widget tests for the main screens
    - Sign-in, verification, onboarding, home, session screen, credits and settings at text scale 2.0 with semantics and focus assertions
    - _Requirements: 37, 39, 41_

  - [x] 25.5 Write integration tests with fake endpoints
    - Replay recorded model replies (including `<[IGNORE_TURN]>`, edits and invalid actions) through the playback engine and the AI gateway, persisted turn recovery after relaunch, and offline queue and reconnect
    - _Requirements: 24, 34, 11_

  - [x] 25.6 Write repository query tests
    - Run every Release 1 repository query once to prove declared indexes and paging limits
    - _Requirements: 15, 20_

- [x] 26. Checkpoint - Release 1, Step 1 complete
  - Ensure all tests pass, ask the user if questions arise.

## Release 1, Step 1 rework: splash, browser gate and lazy capability checks
Follow-up work for the bugfix spec `.kiro/specs/startup-loading-and-browser-capability-rework/` (its `tasks.md` holds the detailed steps and the exploration and preservation tests). The tasks below do not reopen finished tasks. Where the finished tasks 1.1, 7.2, 14.1, 14.2, 15.1, 19.3 and 24.1 contradict Requirements 3 (criterion 18), 23 (criterion 6) and 32 (criteria 2, 4, 4a, 6, 6a, 7, 7a, 8, 16, 17) or the updated design, the new behavior here wins.
- [ ] 41. Rework capability detection, browser gate and loading page
  - [ ] 41.1 Rework task 14.1: browser gate from name and version only
    - Add the pure `parseBrowser` (user agent and `userAgentData`), `compareVersions` (numeric per segment, missing segment as 0) and `evaluateBrowser` returning `supported`, `unsupported`, `webkitTutorUnavailable` or `unknown`, with no probe input
    - Add `browserVerdictProvider` fed by `cfg_browser_support`, and show the detected browser name and version on the unsupported-browser screen
    - Add the dismissible, non-repeating unknown-browser banner (remembered per browser, once per session otherwise)
    - For WebKit below 26 (iOS, iPadOS, Safari on macOS) do not block; creating or opening a tutor session shows the message that suggests the iOS or macOS app
    - Remove `requiredOnWeb`, `missingRequired`, `MatrixResult.unsupportedBrowser` and `unsupportedBrowserProvider`; keep `minimumVersions` and the per-feature states
    - Implemented by bugfix tasks 3.2, 3.3, 3.4, 3.5 and 3.6
    - _Requirements: 32, 3_
  - [ ] 41.2 Rework task 14.2: lazy Capability_Probes and Self_Tests
    - Run probes and Self_Tests only through `CapabilityController.ensure(feature)` at the point of use (Tutor screen or session open, first Local_TTS, first semantic search of any origin, hybrid call), with `retry(feature)`; never at start-up and never in the Route_Guard. There is no `ensure` call for the microphone, the Retrieval_Index, a model download or Firestore
    - Add `ProbeResult.inconclusive` and `FeatureState.inconclusive`, replace the 80 ms capped probes with timing-independent checks and a 10 s timeout that returns `inconclusive`, never cache `inconclusive`
    - Keep only three web probes: the WebGPU adapter (hardware adapter required, `isFallbackAdapter` counts as none), WebCodecs H.264 and Opus, and hybrid availability, plus the native capability queries and the Self_Tests, all lazy per feature. Remove every probe, capability id, message and analytics feature name for the microphone (including the six-outcome probe), AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation and the baseline APIs (WebAssembly itself, IndexedDB, `localStorage`, `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage, Service Workers, Blob and URL, `requestAnimationFrame`): no probe, no "required" message, no retry and no fallback for them
    - Delete `CapabilityController.start()`, `capabilityStartupProvider` and `hybridStartupProvider`, and remove their watches from `MainApp`
    - Keep the 7-day Self_Test cache, runtime demotion after 3 failures, and add the `inconclusive` result code to the Analytics_Events
    - Add `FeatureUnavailableNotice` with a feature-specific message and a Retry button, used only for the video encoder, hybrid and Local_TTS
    - Implemented by bugfix tasks 3.6, 3.7 and 3.8
    - _Requirements: 32_
  - [ ] 41.3 Rework task 19.3: lazy encoder probe and app suggestion
    - Run the web video-encoder probe and Self_Test when the Tutor screen or a session opens (not after the first frame). When it fails or the verdict is `webkitTutorUnavailable`, show that tutor sessions are not supported on this browser and suggest the iOS or macOS app. When the result is `inconclusive`, let the turn try the real encode. Keep no audio-only fallback
    - Implemented by bugfix task 3.8
    - _Requirements: 23, 32_
  - [ ] 41.4 Rework task 7.2: Loading_Page in the router builder
    - Remove `SplashView`. In the `MaterialApp.router` builder return a `Scaffold`-based `Loading_Page` in place of the router's child while the guard inputs load; there is no loading route
    - The loading page has no `DwinoLogo` or other interactive element, so the logo performs no navigation during loading
    - `resolveRedirect` returns no redirect while loading, the router keeps the requested location and the Target_Path, and the `refreshListenable` re-evaluates the redirect when the inputs arrive
    - Implemented by bugfix task 3.1
    - _Requirements: 3, 32_
  - [ ] 41.5 Rework task 24.1: Retrieval_Index storage chosen by `sqlite3`, no probe, no app fallback
    - On web the `sqlite3` package (through `sqlite_async`) chooses OPFS, else IndexedDB, and as its own last resort an in-memory database for that session. The app calls no `ensure`, runs no probe, shows no message and adds no fallback of its own. The index is rebuilt by the incremental sync next time. A runtime failure goes through normal error handling and logging
    - Remove the app's own memory fallback code and wording, and any wording that makes OPFS depend on a probe, from `sqlite_retrieval_index.dart`, `retrieval_index.dart` and `index_storage_web.dart`
    - Implemented by bugfix task 3.9
    - _Requirements: 24, 32_
  - [ ] 41.6 Rework task 1.1: Firestore web persistence without probe or fallback
    - In `_configureFirestore` on web set `Settings(persistenceEnabled: true, webPersistentTabManager: WebPersistentMultipleTabManager())`. Add no IndexedDB probe, no memory cache and no IndexedDB message. Fix the comment that says the SDK falls back to memory
    - Remote_Config cache and consent storage use `SharedPreferences` with no `localStorage` probe and no "applies for the run only" fallback. Remove any such code, wording and slang keys
    - Remove `StorageUnavailable` and `IndexedDbRequiredNotice` if they exist. Repositories add no pre-use capability check
    - Implemented by bugfix task 3.9
    - _Requirements: 24, 34_
  - [ ] 41.7 Rework task 15.1: web model store with OPFS, then Cache Storage, no memory fallback
    - Add `FallbackModelStore` over `OpfsModelStore` and `CacheStorageModelStore`. A write goes to OPFS and, when that call throws, to Cache Storage; a read looks in OPFS and then in Cache Storage. No probe, no capability id, no message, no analytics event and no cached verdict
    - Delete the memory fallback of the model store and the `ensure(opfs)` call. When both stores fail, the download card shows its error and retry. The native store is unchanged
    - Implemented by bugfix task 3.9
    - _Requirements: 30, 32_
  - [ ] 41.8 Map microphone errors from `record` to specific messages or the generic message
    - Remove the custom microphone probe. The voice controller calls `record` only when the user starts the microphone, calls no `ensure` and reads neither `isSecureContext` nor `navigator.mediaDevices`
    - Add the pure `mapMicrophoneError` returning `permissionDenied`, `noInputDevice`, `insecureContext` (only when the error names a security failure) or the generic `other` (everything not recognized); one message and a Retry for each, draw-only mode kept on a denied permission, no unsupported-browser screen and no capability analytics event
    - No web verification of what `record` throws is needed (design Open Item 19 is resolved): recognize what we can, and map everything else to `other`
    - Implemented by bugfix task 3.10
    - _Requirements: 32, 22_
  - [ ] 41.9 Fall back to keyword search without WebGPU and warn once per device
    - Add `enum SearchOrigin { user, agent }` and a required `origin` parameter on `SearchService.search`. Student search, Teacher search and any other user-initiated search UI pass `user`. Agent or tool calls (Tutor `search_session_observations`) pass `agent`. On web, `ensure(retrieval)` runs the WebGPU probe and the embedder Self_Test when the first semantic search runs, whatever its origin. Native runs `embedderSupported`
    - When the probe is `unavailable`, every search that would be semantic, whatever its origin (Student, Tutor history, Teacher), runs FTS. When it is `inconclusive`, the embedder is tried and a real failure falls back to FTS for that query
    - Add `DevicePreferences.semanticFallbackWarningSeen` (key `device.semanticFallbackWarningSeen.v1`, default false) and `markSemanticFallbackWarningSeen()`. A search with `SearchOrigin.user` shows `search.semanticUnavailableWebGpu` once per device when the probe is `unavailable` and the flag is false, then sets the flag. The warning is not tied to a screen. No Retry. A search with `SearchOrigin.agent` shows nothing and never sets the flag
    - Implemented by bugfix task 3.11
    - _Requirements: 32, 33, 25, 51_
  - [ ] 41.10 Add slang keys and keep translation parity
    - Add the loading label, detected browser name and version, unknown-browser warning, iOS and macOS tutor message, the microphone messages from `mapMicrophoneError` (`turn.micNoInputDevice`, `turn.micInsecureContext`, `turn.micOther` in place of `turn.micFailed`, `turn.micRetry`; `turn.permissionDenied` and `turn.permissionAction` stay), the WebGPU warning `search.semanticUnavailableWebGpu`, and the inconclusive and retry messages. Delete the old microphone probe keys and add no key for IndexedDB, `localStorage` or consent-storage messages (delete any that exist) in `en.i18n.json` and every other language file, then regenerate with `./gen.sh` and run `dart run tool/check_translations.dart`
    - Implemented by bugfix task 3.12
    - _Requirements: 32, 37_
  - [ ] 41.11 Write property tests for `compareVersions` and `evaluateBrowser`
    - Properties: agreement with segment-wise integer comparison, antisymmetry, transitivity, `a` equals `a.0`; for any Chrome major `m`, `unsupported` iff `m < min` regardless of probe snapshot; `parseBrowser` never throws and `unknown` is never `unsupported`; iOS below the WebKit minimum is `webkitTutorUnavailable`
    - Implemented by bugfix tasks 3.13 and 3.14
    - **Validates: Requirements 32**
  - [ ] 41.12 Write property test for lazy probes
    - **Property 66: Capability probes are lazy, scoped and never time out into unavailable**
    - No probe or Self_Test runs before `ensure`; only `webGpu`, `webCodecsVideoH264`, `webCodecsAudioOpus`, `hybrid` and the native queries exist; a timeout yields `inconclusive`, never `unavailable`; concurrent `ensure` calls share one future; `inconclusive` is not cached; `retry` replaces the cache; the video-encoder Self_Test runs once when the Tutor screen opens
    - Implemented by bugfix task 3.16
    - **Validates: Requirements 32**
  - [ ] 41.13 Write property test for microphone error mapping
    - **Property 67: Microphone errors map to a specific or the generic message**
    - Generate known browser and OS error names, unknown names and arbitrary strings: exactly one of the four results (specific for permission and recognized errors, generic `other` otherwise), never throws, `insecureContext` only for a security failure, unrecognized is `other`, no result selects the unsupported-browser screen
    - Implemented by bugfix task 3.17
    - **Validates: Requirements 32, 22**
  - [ ] 41.14 Write property test for the keyword fallback and the once-per-device warning
    - **Property 68: Keyword fallback and the once-per-device warning**
    - Generate WebGPU probe results, `semanticFallbackWarningSeen` states, `SearchOrigin` values (`user`, `agent`) and callers (Student, Tutor history, Teacher): FTS exactly when `unavailable`; the warning only for a `user` search when `unavailable` and the flag is false, and the flag is set afterwards; an `agent` search never shows it and never sets the flag, even when it runs first; `inconclusive` shows no warning and tries the embedder
    - Add example tests for `FallbackModelStore` (OPFS throws, the write lands in Cache Storage, no memory store)
    - Implemented by bugfix task 3.18
    - **Validates: Requirements 32, 33, 25, 51**
  - [ ] 41.15 Write a widget test that the loading page has Material ancestry
    - Pump `MainApp` with loading guard inputs: the tree has a `Scaffold`, no `InkWell` or `DwinoLogo`, no Flutter error and no "No Material widget found". After the inputs arrive the deep link is shown without a wrong screen in between
    - Implemented by bugfix tasks 3.15 and 3.19
    - _Requirements: 3_
  - [ ] 41.16 Write the regression test for the original two bugs
    - Splash: loading inputs raise no widget error. Browser gate: Chrome 157.0.8103.79 with timed-out probes, or on an insecure origin, shows the normal app; Chrome 99.0 shows the unsupported-browser screen naming Chrome 99.0
    - Implemented by bugfix task 3.20
    - _Requirements: 3, 32_
  - [ ] 41.17 Write a static test for removed capability entries
    - In `app/test/static/`, assert that the `Probe` enum, the capability feature ids and the analytics feature names contain no `indexedDb`, `webAssembly`, `wasmThreads`, `crossOriginIsolated`, `audioWorklet`, `mediaRecorder`, `originPrivateFileSystem`, `cacheStorage`, `localStorage` or microphone entry, and that `en.i18n.json` and every other language file contain no key about them (including IndexedDB-required, `StorageUnavailable`, `localStorage` and "applies for the run only")
    - Also assert that no source under `app/lib` references `IndexedDbRequiredNotice`, `StorageUnavailable` or `ensure(indexedDb)`
    - Implemented by bugfix task 3.23
    - _Requirements: 32, 34_
  - [ ] 41.18 Write a Firestore settings check test
    - Assert that the web Firestore settings have `persistenceEnabled` true and `WebPersistentMultipleTabManager`, with no memory cache and no probe call before the first operation
    - Implemented by bugfix task 3.24
    - _Requirements: 34_
- [ ] 42. Checkpoint - Rework complete
  - Ensure all tests pass, ask the user if questions arise.
- [x] 43. Session screen redesign, history and sent files
  - [x] 43.1 Navigation side panel, floating board tools sized by `DwinoBoardChrome`, incremental eraser preview and paint batching
    - _Requirements: 21, 37, 38, 39.6_
  - [x] 43.2 Session history sheet with lazy turn videos (`video_player`), and the Sent section of the upload modal
    - _Requirements: 28.11, 54_

## Release 1, Step 1 rework 2: birth month and on-device model fixes
Follow-up work for the bugfix spec `.kiro/specs/onboarding-age-and-on-device-model-fixes/` (its `tasks.md` holds the steps, the exploration and preservation tests and the checkpoint). It does not reopen finished tasks. Where the finished tasks 6.x (onboarding and age), 9.1 (profile rules), 14.x (capability), 15.1 (model store and download), 16.x (voice models), 23.x (hybrid settings) and 24.x (semantic search) contradict Requirements 4, 5, 16, 30, 32 and 44 as updated or the updated design, the new behavior there wins.

## Release 1, Step 2: Companion tools (Student perspective only)

- [ ] 27. Companion tools
  - [ ] 27.1 Implement the Companion controller and result storage
    - Shared prompt builders and tolerant JSON parsers, result storage (20 KB limit) with the producing model class, routing through `InferenceRouter`, estimated-cost confirmation above the threshold for cloud runs, per-tool kill switches, and offline viewing of stored results
    - _Requirements: 31, 42_

  - [ ] 27.2 Build Summarize, Translate and Quiz screens
    - Text and file input, translation language list, image translation on-device on Android and web and cloud on Apple devices, quiz generation from a topic, text or past summary with validation of generated items, a producing-model indicator, and disabled cloud runs while offline
    - _Requirements: 42, 37_

  - [ ] 27.3 Implement True_False_Game logic
    - Pure state machine for Tutor-asks and Student-asks rounds, truth sealed before the model is called, score deltas from Remote_Config with defaults and a floor of zero, and at most 6 recent rounds in the prompt
    - _Requirements: 42_

  - [ ] 27.4 Build the True_False_Game screen
    - Round UI, judgement with optional reason and actual answer, score display and result storage
    - _Requirements: 42, 37_

  - [ ] 27.5 Write property test for game scoring
    - **Property 37: True_False_Game scoring and sealing**
    - **Validates: Requirements 42**

  - [ ] 27.6 Index Companion_Tool results
    - Extend `IndexChunker` and `IndexSyncService` with the companion results collection
    - _Requirements: 33, 42_

  - [ ] 27.7 Write unit tests for Companion prompts and parsers
    - Cover malformed model output, the 20 KB limit, on-device to cloud fallback billing, and image input restrictions per platform
    - _Requirements: 42_

- [ ] 28. Checkpoint - Release 1 complete
  - Ensure all tests pass, ask the user if questions arise.

## Phase B: Backend foundation (before the teacher phases)

The small Cloud Functions backend that the teacher operations need. It does not enforce credits (that is Phase S).

- [ ] 29. Backend foundation
  - [ ] 29.1 Set up the Cloud Functions project
    - TypeScript strict project with second-generation functions, per-flavor config and service accounts, emulator suite, a callable wrapper that enforces App Check with replay protection, verified identity, schema validation, a per-user rate limit, interface versioning and structured logs without content
    - _Requirements: 9_

  - [ ] 29.2 Write backend emulator tests for the callable wrapper
    - Cover malformed requests, missing App Check, unverified identity, version mismatch and rate limiting
    - _Requirements: 9_

- [ ] 30. Checkpoint - Phase B (deferred)
  - Ensure all tests pass, ask the user if questions arise.


## Phase 2a: Teacher workspaces and invitations (not part of Release 1)

Start only after Release 1 is tested and validated.

- [ ] 31. Teacher accounts, workspaces and invitations
  - [ ] 31.1 Add teacher sign-up and workspace creation
    - Role choice during onboarding, teacher profile, teacher home, creation of several Teacher_Workspaces with names, and workspace list in the switcher
    - _Requirements: 43_

  - [ ] 31.2 Implement the invitation and membership backend
    - `workspace.create`, `workspace.delete`, `invite.create`, `invite.revoke`, `invite.redeem`, `membership.remove` and `membership.leave` with hashed codes, expiry in server time, use counts, consent for minors and the Exit_Policy (teacher funding is granted with the operator tooling of task 10.13)
    - _Requirements: 9, 43, 44, 46_

  - [ ] 31.3 Extend rules and indexes for teacher workspaces
    - Rules for members, invites and debits by members of a Teacher_Workspace under the same bounds as a personal one, workspace-owner read access to sessions, events and summaries (never memory), and the indexes for teacher review
    - _Requirements: 17, 43, 44, 50_

  - [ ] 31.4 Build invitation and join screens
    - Teacher invite creation (expiry, uses, code and link), Student join by code or `/join/:code` with the code preserved through sign-in and verification, consent screen with the review disclosure, member list with removal, and leave action
    - _Requirements: 44, 46_

  - [ ] 31.5 Extend account and workspace deletion
    - Delete owned workspaces, memberships, invites and per-workspace usage in batches of 400 and apply the Exit_Policy to student sessions
    - _Requirements: 6, 46_

  - [ ] 31.6 Write property test for invite redemption
    - **Property 32: Invite redemption decision**
    - **Validates: Requirements 44**

  - [ ] 31.7 Extend the authorization matrix for teacher workspaces
    - **Property 29: Authorization matrix (teacher extension)**
    - **Validates: Requirements 17, 43, 44**

  - [ ] 31.8 Extend the account deletion property test to teacher scope
    - **Property 45: Account deletion completeness (teacher extension)**
    - **Validates: Requirements 6, 46**

- [ ] 32. Checkpoint - Phase 2a (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## Phase 2b: Groups, assignments, guidance and spending limits (not part of Release 1)

- [ ] 33. Groups, assignments, guardrails and spending limits
  - [ ] 33.1 Implement Groups
    - Group CRUD and members (members of the Workspace only), removal from groups when a Membership ends
    - _Requirements: 47_

  - [ ] 33.2 Implement Assignments and reference documents
    - Subject, scope, instructions and reference documents (900 KiB Blobs), exactly one target type, `assignment.publish` creating per-student status documents, statuses for later joiners of all-student assignments, archive and edit
    - _Requirements: 48_

  - [ ] 33.3 Enforce session guardrails
    - Rules and backend checks so a Teacher_Workspace session needs an `assignmentId` that targets the Student, the assignment list for Students, starting sessions only from an assignment, and unchanged free-form sessions in the Personal_Workspace
    - _Requirements: 18, 45, 48_

  - [ ] 33.4 Feed guidance to the Tutor and Quiz
    - Populate the Workspace_Guidance input of the context builder (assignment instructions and reference text as quoted data), exclude Student_Memory in teacher workspaces, and add Assignment as a Quiz source
    - _Requirements: 25, 42, 45, 48_

  - [ ] 33.5 Implement spending limits
    - Pure `evaluateLimits` with student, group and workspace scopes and tool allow-lists, evaluated in the app before each request with counters kept with the settlement (advisory against a modified client), enforced in the reservation transaction in Phase S, `limit_exceeded` errors, Student remaining-allowance display, Teacher usage view with 80 percent warning, and one-period allowances
    - _Requirements: 49_

  - [ ] 33.6 Extend rules and indexes for groups, assignments and limits
    - Rules and indexes for groups, assignments, statuses, guidance, reference documents, limits and counters
    - _Requirements: 17, 47, 48, 49_

  - [ ] 33.7 Write property test for group membership
    - **Property 33: Group membership is a subset of Workspace members**
    - **Validates: Requirements 47**

  - [ ] 33.8 Write property test for assignment targets
    - **Property 34: Assignment target resolution and ordering**
    - **Validates: Requirements 48**

  - [ ] 33.9 Extend the context property test with guidance
    - **Property 15: Context includes required Tutor inputs (guidance extension)**
    - **Validates: Requirements 25, 45, 48**

  - [ ] 33.10 Write property test for spending limits
    - **Property 57: Spending limit evaluation**
    - **Validates: Requirements 49**

- [ ] 34. Checkpoint - Phase 2b (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## Phase 2c: Teacher review, Replay and summaries (not part of Release 1)

- [ ] 35. Session review and Replay
  - [ ] 35.1 Implement `ReplayTimeline` and `ReplayController`
    - Metadata-only paging, `stateAt(t)` from the nearest checkpoint plus ops, a ticker with 0.5×, 1×, 1.5× and 2× speeds, a memory window with LRU checkpoint cache, placeholders for unloadable events, and a read-only repository facade
    - _Requirements: 50_

  - [ ] 35.2 Build the Replay screen
    - Play, pause, seek, speed controls, Tutor speech captions, summary and observation highlights, and on-demand turn video playback
    - _Requirements: 50_

  - [ ] 35.3 Implement `SummaryService`
    - Generate the Session_Summary once through the AI gateway with the `summary_llm` role (no video) at session end or when a Teacher opens a session without one, with create-once semantics and reading the winner on conflict
    - _Requirements: 50_

  - [ ] 35.4 Build Teacher session review
    - Per-Student session list with Session_Observations and Session_Summaries, session detail with a Replay action, and no write controls
    - _Requirements: 50_

  - [ ] 35.5 Add Replay and summaries to the Student experience
    - Replay entry from the Student's session list and the summary trigger when a session ends
    - _Requirements: 50_

  - [ ] 35.6 Write property test for replay seeking
    - **Property 27: Replay seek equivalence and bounded memory**
    - **Validates: Requirements 50**

  - [ ] 35.7 Write property test for single summary creation
    - **Property 28: Summary is created once**
    - **Validates: Requirements 50**

- [ ] 36. Checkpoint - Phase 2c (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## Phase 2d: Teacher search and final hardening (not part of Release 1)

- [ ] 37. Teacher-scoped search and final hardening
  - [ ] 37.1 Extend the Retrieval_Index and sync to teacher scope
    - Index keys per workspace and student, observations and summaries of students of owned workspaces, immediate removal on membership end, and teacher search UI
    - _Requirements: 51_

  - [ ] 37.2 Teacher-side hardening and CI
    - Offline banners, accessibility, text scale, focus and touch targets on teacher screens, crash scrubbing coverage, and teacher rules, string-literal lint and query-plan checks in CI
    - _Requirements: 17, 39, 51_

  - [ ] 37.3 Extend the index scope property test to teachers
    - **Property 40: Index scope and removal (teacher extension)**
    - **Validates: Requirements 33, 46, 51**

  - [ ] 37.4 Write teacher widget and integration tests
    - Invite and redemption, assignment propagation, spending limit denial, membership removal revoking access and index entries, and Replay controls at text scale 2.0
    - _Requirements: 43, 44, 47, 48, 49, 50_

- [ ] 38. Checkpoint - Teacher release (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## DEFERRED - Phase S: Server-enforced credits (after the teacher phases, before billing)

Replaces the client-managed credit implementation behind the same `CreditService` interface and extends the Phase B project.

- [ ] 39. Server-enforced credits
  - [ ] 39.1 Port `CreditMath` and the pricing reader
    - TypeScript port that executes the shared JSON vectors, server-side Remote_Config access with a 5-minute cache and shared schema validation
    - _Requirements: 8, 10, 11_

  - [ ] 39.2 Implement `credits.execute`
    - Reserve, settle and release items with idempotency by Request_Id, session binding checks, daily caps, per-minute and open-reservation limits, balance checks, usage clamping, overrun cap and shortfall recording, deterministic ledger IDs, typed error codes, and the sharded-balance mode for Teacher_Workspaces
    - _Requirements: 9, 10, 11, 12_

  - [ ] 39.3 Implement scheduled jobs and grants
    - Reservation expiry with the unreported-usage charge and late adjustment, daily ledger reconciliation with alert and block, TTL for reservations, and the internal grants operation (the operator script of task 10.13 becomes the only code path that increases a balance)
    - _Requirements: 9, 10, 11_

  - [ ] 39.4 Implement `ServerCreditService` and the migration
    - Client implementation behind the `serverCredits` flag, raise of the Remote_Config minimum version, grace period accepting both paths, then the tightened rules that deny client writes to balances, ledger entries and usage, and server-side enforcement of Spending_Limits
    - _Requirements: 9, 11, 16, 17, 49_

  - [ ] 39.5 Write property test for server reservation and settlement
    - Run against the emulator with repeated, concurrent and interleaved calls, including 20 operations per second on one Workspace
    - **Property 62: Server reservation and settlement conserve credits (Phase S)**
    - **Validates: Requirements 9, 11, 12**

  - [ ] 39.6 Write property test for reservation expiry
    - **Property 63: Reservation expiry and late adjustment (Phase S)**
    - **Validates: Requirements 11**

  - [ ] 39.7 Write property test for usage clamping
    - **Property 64: Usage reports are clamped to the plausible range (Phase S)**
    - **Validates: Requirements 12**

  - [ ] 39.8 Write backend emulator tests for the credit operations
    - Cover reserve, settle, release, expiry and reconciliation with malformed and repeated requests
    - _Requirements: 9, 11, 12_

- [ ] 40. Checkpoint - Phase S (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- All test tasks are required (they were previously marked optional); each task is finished only when its tests pass
- Release 1 (the student experience of the public beta) contains tasks 1-28 and the rework tasks 41-42 (the bugfix spec `startup-loading-and-browser-capability-rework`). The teacher phases (task 29-30 Phase B backend foundation, then 31-38) follow once Release 1 is tested, and Phase S (tasks 39-40, server-enforced credits) follows them and precedes billing
- Teacher, workspace-joining, assignment, spending-limit and Replay requirements (43 to 51) are referenced only by the teacher phases, and the server credit requirements (11, 12 and the credit operations of 9) only by Phase S, except for the stored fields that Release 1 must carry
- Each task references requirement numbers of the requirements document for traceability
- Property tests validate the universal correctness properties of the design; extension tests are repeated in the deferred phases that widen a property
- Open items in the design (Cloud_TTS adapter surface, hybrid SDK APIs, web support of the MediaPipe packages and ONNX, encoder size per tier, credit sharding load test, Enterprise query plans) are verified while implementing tasks 9, 10, 14, 19, 21, 23 and 24

## Task Dependency Graph

```json
{
  "waves": [
    {"id": 0, "tasks": ["1.1"]},
    {"id": 1, "tasks": ["1.2"]},
    {"id": 2, "tasks": ["1.3", "1.4"]},
    {"id": 3, "tasks": ["2.1"]},
    {"id": 4, "tasks": ["2.2"]},
    {"id": 5, "tasks": ["2.3"]},
    {"id": 6, "tasks": ["2.4"]},
    {"id": 7, "tasks": ["3.1"]},
    {"id": 8, "tasks": ["3.2"]},
    {"id": 9, "tasks": ["3.3", "3.4"]},
    {"id": 10, "tasks": ["4.1"]},
    {"id": 11, "tasks": ["4.2"]},
    {"id": 12, "tasks": ["4.3"]},
    {"id": 13, "tasks": ["4.4", "4.5", "4.6", "4.7", "4.8", "4.9"]},
    {"id": 14, "tasks": ["5.1"]},
    {"id": 15, "tasks": ["5.2"]},
    {"id": 16, "tasks": ["5.3"]},
    {"id": 17, "tasks": ["6.1"]},
    {"id": 18, "tasks": ["6.2"]},
    {"id": 19, "tasks": ["6.3"]},
    {"id": 20, "tasks": ["6.4"]},
    {"id": 21, "tasks": ["6.5"]},
    {"id": 22, "tasks": ["7.1"]},
    {"id": 23, "tasks": ["7.2"]},
    {"id": 24, "tasks": ["7.3", "7.4"]},
    {"id": 25, "tasks": ["8.1"]},
    {"id": 26, "tasks": ["8.2"]},
    {"id": 27, "tasks": ["8.3"]},
    {"id": 28, "tasks": ["9.1"]},
    {"id": 29, "tasks": ["9.2"]},
    {"id": 30, "tasks": ["9.3", "9.4", "9.5", "9.6", "9.7"]},
    {"id": 31, "tasks": ["10.1"]},
    {"id": 32, "tasks": ["10.2"]},
    {"id": 33, "tasks": ["10.3"]},
    {"id": 34, "tasks": ["10.4"]},
    {"id": 35, "tasks": ["10.5"]},
    {"id": 36, "tasks": ["10.6", "10.7", "10.8", "10.9", "10.10", "10.11"]},
    {"id": 37, "tasks": ["10.12"]},
    {"id": 38, "tasks": ["10.13"]},
    {"id": 39, "tasks": ["10.14"]},
    {"id": 40, "tasks": ["11"]},
    {"id": 41, "tasks": ["12.1"]},
    {"id": 42, "tasks": ["12.2"]},
    {"id": 43, "tasks": ["12.3"]},
    {"id": 44, "tasks": ["12.4", "12.5"]},
    {"id": 45, "tasks": ["13.1"]},
    {"id": 46, "tasks": ["13.2"]},
    {"id": 47, "tasks": ["14.1"]},
    {"id": 48, "tasks": ["14.2"]},
    {"id": 49, "tasks": ["14.3"]},
    {"id": 50, "tasks": ["15.1"]},
    {"id": 51, "tasks": ["15.2"]},
    {"id": 52, "tasks": ["15.3"]},
    {"id": 53, "tasks": ["15.4"]},
    {"id": 54, "tasks": ["16.1"]},
    {"id": 55, "tasks": ["16.2"]},
    {"id": 56, "tasks": ["16.3"]},
    {"id": 57, "tasks": ["16.4"]},
    {"id": 58, "tasks": ["16.5", "16.6", "16.7"]},
    {"id": 59, "tasks": ["17.1"]},
    {"id": 60, "tasks": ["17.2"]},
    {"id": 61, "tasks": ["18.1"]},
    {"id": 62, "tasks": ["18.2"]},
    {"id": 63, "tasks": ["18.3"]},
    {"id": 64, "tasks": ["18.4"]},
    {"id": 65, "tasks": ["18.5"]},
    {"id": 66, "tasks": ["18.6", "18.7", "18.8"]},
    {"id": 67, "tasks": ["18.9", "18.10", "18.11", "18.12"]},
    {"id": 68, "tasks": ["19.1"]},
    {"id": 69, "tasks": ["19.2"]},
    {"id": 70, "tasks": ["19.3"]},
    {"id": 71, "tasks": ["19.4"]},
    {"id": 72, "tasks": ["19.5", "19.6"]},
    {"id": 73, "tasks": ["20"]},
    {"id": 74, "tasks": ["21.1"]},
    {"id": 75, "tasks": ["21.2"]},
    {"id": 76, "tasks": ["21.3"]},
    {"id": 77, "tasks": ["21.4"]},
    {"id": 78, "tasks": ["21.5"]},
    {"id": 79, "tasks": ["21.6"]},
    {"id": 80, "tasks": ["21.7"]},
    {"id": 81, "tasks": ["21.8"]},
    {"id": 82, "tasks": ["21.9"]},
    {"id": 83, "tasks": ["21.10"]},
    {"id": 84, "tasks": ["21.11", "21.12", "21.13", "21.14", "21.15", "21.16", "21.17", "21.18", "21.19", "21.20", "21.21", "21.22"]},
    {"id": 85, "tasks": ["22"]},
    {"id": 86, "tasks": ["23.1"]},
    {"id": 87, "tasks": ["23.2"]},
    {"id": 88, "tasks": ["23.3"]},
    {"id": 89, "tasks": ["23.4"]},
    {"id": 90, "tasks": ["23.5"]},
    {"id": 91, "tasks": ["23.6"]},
    {"id": 92, "tasks": ["23.7"]},
    {"id": 93, "tasks": ["24.1"]},
    {"id": 94, "tasks": ["24.2"]},
    {"id": 95, "tasks": ["24.3"]},
    {"id": 96, "tasks": ["24.4", "24.5", "24.6"]},
    {"id": 97, "tasks": ["25.1"]},
    {"id": 98, "tasks": ["25.2"]},
    {"id": 99, "tasks": ["25.3"]},
    {"id": 100, "tasks": ["25.4", "25.5", "25.6"]},
    {"id": 101, "tasks": ["26"]},
    {"id": 102, "tasks": ["27.1"]},
    {"id": 103, "tasks": ["27.2"]},
    {"id": 104, "tasks": ["27.3"]},
    {"id": 105, "tasks": ["27.4"]},
    {"id": 106, "tasks": ["27.5", "27.6"]},
    {"id": 107, "tasks": ["27.7"]},
    {"id": 108, "tasks": ["28"]},
    {"id": 109, "tasks": ["29.1"]},
    {"id": 110, "tasks": ["29.2"]},
    {"id": 111, "tasks": ["30"]},
    {"id": 112, "tasks": ["31.1"]},
    {"id": 113, "tasks": ["31.2"]},
    {"id": 114, "tasks": ["31.3"]},
    {"id": 115, "tasks": ["31.4"]},
    {"id": 116, "tasks": ["31.5"]},
    {"id": 117, "tasks": ["31.6", "31.7", "31.8"]},
    {"id": 118, "tasks": ["32"]},
    {"id": 119, "tasks": ["33.1"]},
    {"id": 120, "tasks": ["33.2"]},
    {"id": 121, "tasks": ["33.3"]},
    {"id": 122, "tasks": ["33.4"]},
    {"id": 123, "tasks": ["33.5"]},
    {"id": 124, "tasks": ["33.6"]},
    {"id": 125, "tasks": ["33.7", "33.8", "33.9", "33.10"]},
    {"id": 126, "tasks": ["34"]},
    {"id": 127, "tasks": ["35.1"]},
    {"id": 128, "tasks": ["35.2"]},
    {"id": 129, "tasks": ["35.3"]},
    {"id": 130, "tasks": ["35.4"]},
    {"id": 131, "tasks": ["35.5"]},
    {"id": 132, "tasks": ["35.6", "35.7"]},
    {"id": 133, "tasks": ["36"]},
    {"id": 134, "tasks": ["37.1"]},
    {"id": 135, "tasks": ["37.2"]},
    {"id": 136, "tasks": ["37.3", "37.4"]},
    {"id": 137, "tasks": ["38"]},
    {"id": 138, "tasks": ["39.1"]},
    {"id": 139, "tasks": ["39.2"]},
    {"id": 140, "tasks": ["39.3"]},
    {"id": 141, "tasks": ["39.4"]},
    {"id": 142, "tasks": ["39.5", "39.6", "39.7", "39.8"]},
    {"id": 143, "tasks": ["40"]},
    {"id": 144, "tasks": ["41.1"]},
    {"id": 145, "tasks": ["41.2", "41.4", "41.5", "41.6", "41.7", "41.8"]},
    {"id": 146, "tasks": ["41.3", "41.9"]},
    {"id": 147, "tasks": ["41.10"]},
    {"id": 148, "tasks": ["41.11", "41.12", "41.13", "41.14", "41.15", "41.16", "41.17", "41.18"]},
    {"id": 149, "tasks": ["42"]}
  ]
}
```
