# Implementation Plan: Dwino AI Platform

## Overview

The implementation language is Dart (Flutter, in `app/`). Delivery is split into a first release that contains only the Student experience, and later phases that add Teacher features after Release 1 is tested and validated.

- **Release 1, Step 1 (tasks 1-18): Core and AI tutor session.** Flavors and Firebase, core utilities, Slang i18n, repositories, Student authentication, student-scoped Firestore rules and indexes, model provisioning, VAD and turn detection, Student home and sessions, Whiteboard, turn capture and encoding, the Tutor loop, local and cloud speech, hybrid inference with the inference preference setting, semantic search over the Student's own data, and Student-side hardening.
- **Release 1, Step 2 (tasks 19-20): Companion tools, Student perspective only.** Summarize, Translate, Quiz, True_False_Game, routing, stored results.
- **Deferred, not part of Release 1 (tasks 21-28):** Phase 2a (Teacher accounts, linking), Phase 2b (groups, guidance, assignments), Phase 2c (Teacher review, Replay, summaries), Phase 2d (Teacher search and final hardening). These start only after Release 1 is tested and validated.

Data model and rules rule for forward compatibility: Release 1 documents already carry the fields that Teacher features read later (`ownerId` on every session and event, nullable `teacherId` and `assignmentId` on sessions, `role` on users, `updatedAt` on every indexed document, tombstones). Release 1 rules are scoped to the owner only. Phase 2 adds rules and indexes for new collections and one extra read path through `links`. No data migration is needed.

Pure logic (chunker, plotter, board ops, parser, context builder, router, scoring, sync) is plain Dart with no Flutter or Firebase imports, so property tests run without a device. Test sub-tasks are optional and marked with `*`.

## Tasks

## Release 1, Step 1: Core and AI tutor session

- [ ] 1. Flavors, Firebase and core utilities
  - [ ] 1.1 Configure flavors, Firebase options and App Check
    - Add `AppConfig` per flavor (dev, staging, production) with `minAgeForLinking`, log verbosity, App Check mode and the missing-translation switch
    - Add `firebase/options.dart` that selects `FirebaseOptions` from the flavor, App Check activation before any Firebase call, and Firestore settings (persistence, 100 MB cache, web multi-tab)
    - Wire `main_dev.dart`, `main_staging.dart` and `main_production.dart` to the shared bootstrap and keep a separate Firebase project per flavor
    - _Requirements: 20.8, 20.9, 21.1, 24.4, 24.5_

  - [ ] 1.2 Implement core utilities
    - Create `core/constants.dart` (board size, FPS, limits, model URLs with `--dart-define` overrides), `errors.dart` (`AppError` taxonomy mapped to message keys), `result.dart`, `clock.dart`, `backoff.dart` (full jitter, max 3 attempts)
    - Create `core/log.dart`, a redacting logger that accepts only event codes and numeric fields
    - _Requirements: 16.6, 20.11, 21.6, 24.1_

  - [ ]* 1.3 Write property test for backoff bounds
    - **Property 42: Backoff bounds**
    - **Validates: Requirements 21.6**

  - [ ]* 1.4 Write property test for content-free logs
    - **Property 48: Logs and crash reports contain no content**
    - **Validates: Requirements 20.11, 21.8**

- [ ] 2. Localisation with Slang
  - [ ] 2.1 Set up Slang and the base locale
    - Add `slang`, `slang_flutter` and `slang_build_runner` dependencies, `slang.yaml` (base locale `en`, `fallback_strategy: base_locale`, braces interpolation, cardinal plurals)
    - Create `lib/i18n/en.i18n.json` with the initial keys and generate `strings.g.dart`
    - Add `core/i18n/locale_bootstrap.dart` (`LocaleSettings.useDeviceLocale()`), `locale_providers.dart` (Riverpod `currentLocale` and `translations` providers) and wrap the app in `TranslationProvider`, with `MaterialApp` locale and delegates
    - _Requirements: 19.1, 19.2, 19.3, 19.4, 19.5, 19.6, 19.7_

  - [ ] 2.2 Add missing-translation reporting and checks
    - Implement `missing_translations.dart` that logs `i18n_missing_key` (key path only) in dev and staging when a key resolves through the English fallback
    - Add a CI script for `dart run slang analyze`
    - Add a test that fails when a widget under `features/**` passes a string literal to `Text`, `Tooltip`, `SnackBar`, `Semantics.label` or a dialog
    - _Requirements: 19.1, 19.8, 19.9_

  - [ ]* 2.3 Write property test for locale resolution and fallback
    - **Property 41: Locale resolution and string fallback**
    - **Validates: Requirements 19.5, 19.6, 19.8, 19.9**

  - [ ]* 2.4 Write property test for plural and parameter rendering
    - **Property 49: Plural and parameter rendering**
    - **Validates: Requirements 19.7**

- [ ] 3. Architecture, data models and Student repositories
  - [ ] 3.1 Create data models and storage helpers
    - Add immutable models and serialisers for users (with `role`, optional `birthYear`, `linkEligible`, `parentalConsentAt`), settings, sessions (with nullable `teacherId` and `assignmentId`), Session_Events (metadata and heavy kinds), summaries, usage, companion results and tombstones
    - Implement `EventId` (`{seq:010d}` and `-{part:02d}`) and `BlobSplitter.split/join` (900 KiB parts)
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5_

  - [ ] 3.2 Define Student-side repository interfaces
    - Create the abstract interfaces for Auth, User, Session, Event, Memory, Usage, Summary and Tombstone with `Page` and `PageCursor` types (default 25, max 50). Teacher-side interfaces are added in the deferred phases
    - _Requirements: 22.1, 24.3_

  - [ ] 3.3 Implement Firestore repositories for users, sessions and events
    - Implement `UserRepository`, `SessionRepository` (list by `updatedAt` descending, rename, progress update, paged delete of events) and `EventRepository` (idempotent `appendBatch`, `pageMeta` with `heavy == false`, `loadHeavy`, `setTranscript`) under `data/firestore/`
    - Implement `MemoryRepository`, `UsageRepository` and `TombstoneRepository`
    - Keep `cloud_firestore` imports only in this folder
    - _Requirements: 2.3, 2.5, 2.6, 11.3, 12.1, 12.2, 12.5, 12.6, 12.7, 22.1, 24.3_

  - [ ]* 3.4 Write property test for event identifiers
    - **Property 23: Event identifiers are deterministic, ordered and unique**
    - **Validates: Requirements 12.2, 12.5**

  - [ ] 3.5 Build the app shell
    - Add Riverpod code-generated providers for repositories, `go_router` routing with an auth redirect to the Student home, theme (4.5:1 text contrast), and the feature-first folder structure
    - Add an import-boundary test that allows `cloud_firestore` only in `data/firestore`
    - _Requirements: 23.3, 24.1, 24.2, 24.3, 24.6_

  - [ ]* 3.6 Write property test for blob splitting
    - **Property 24: Blob splitting respects the document limit**
    - **Validates: Requirements 10.8, 12.4**

  - [ ]* 3.7 Write property test for metadata paging
    - **Property 25: Metadata queries never load heavy documents**
    - **Validates: Requirements 12.6, 22.1**

  - [ ]* 3.8 Write property test for event serialisation
    - **Property 26: Session event serialisation round trip**
    - **Validates: Requirements 12.2, 12.3**

- [ ] 4. Student authentication
  - [ ] 4.1 Implement `AuthRepository` and the auth error mapper
    - Support email and password, Google, and Apple (iOS and macOS only) sign-in through Firebase Auth
    - Map Firebase error codes to the categories invalid credentials, network unavailable, account exists with another provider, and cancelled
    - _Requirements: 1.1, 1.4, 1.7_

  - [ ] 4.2 Build Student auth screens
    - Sign-in and sign-up screens that create every new user with `role: student` (no role choice and no Teacher sign-up in this release), routing to the Student home, and sign-out that cancels listeners and clears in-memory state
    - Localised error messages with retry
    - _Requirements: 1.1, 1.3, 1.4, 1.6, 20.6_

  - [ ] 4.3 Implement `AccountDeletionService` (Student scope)
    - Resumable and idempotent: set `deletionPending`, re-authenticate, delete the Student's sessions and events, memory, usage, companion results and tombstones in batches of 400, then delete the Auth user last
    - Add the confirmation UI
    - _Requirements: 1.5_

  - [ ]* 4.4 Write property test for auth routing and error categories
    - **Property 46: Auth routing and error categories**
    - **Validates: Requirements 1.3, 1.4**

  - [ ]* 4.5 Write property test for account deletion completeness
    - **Property 45: Account deletion completeness**
    - **Validates: Requirements 1.5**

- [ ] 5. Firestore rules and indexes (Student-scoped)
  - [ ] 5.1 Write `firestore.rules` for Student data
    - Implement the owner-only rules from the design for users, private memory, usage, companion results, tombstones, config, sessions, events and sessionSummaries, including shape and size validation and immutable fields (role, ownerId, createdAt, model)
    - Leave out links, invites, groups, guidance, assignments and the linked-Teacher read path (added in Phase 2); the denied-by-default behaviour already blocks them
    - _Requirements: 9.16, 20.1, 20.2, 20.5, 20.6_

  - [ ] 5.2 Write `firestore.indexes.json` and `firebase.json`
    - Declare the composite indexes needed by Release 1 (sessions, events, sessionSummaries, companionResults, tombstones), TTL on `purgeAt` and byte-field exclusions, and configure the emulators
    - _Requirements: 12.8_

  - [ ]* 5.3 Write property test for the Student authorization matrix
    - Use `@firebase/rules-unit-testing` in `rules_test/` with a generated actor (unauthenticated, owner, other Student), resource and operation matrix, plus one explicit test per allow and deny rule
    - **Property 29: Authorization matrix (Student-scoped subset)**
    - **Validates: Requirements 20.1, 20.2, 20.7**

  - [ ]* 5.4 Write property test for immutable fields
    - **Property 30: Role and immutable fields cannot change**
    - **Validates: Requirements 9.16, 20.6**

  - [ ]* 5.5 Write property test for malformed writes
    - **Property 31: Rules reject malformed writes**
    - **Validates: Requirements 20.5**

- [ ] 6. Checkpoint - Foundations
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 7. Model provisioning
  - [ ] 7.1 Implement the model manifest and `ModelStore`
    - Add `core/model_manifest.dart` (two URLs, SHA-256 constants, `--dart-define` overrides)
    - Native store in the application support directory, web store in OPFS with Cache Storage fallback, behind one interface with conditional imports
    - _Requirements: 16.1, 16.6, 16.8_

  - [ ] 7.2 Implement `ModelProvisioner`
    - Download to `.part` files with range resume, streaming SHA-256 verification, delete on mismatch, cancel, per-file progress, and a metered-connection confirm hook through `connectivity_plus`
    - _Requirements: 16.1, 16.2, 16.3, 16.4, 16.5, 16.9_

  - [ ] 7.3 Build the setup prompt and progress UI
    - Show downloaded and total bytes, a cancel action and retry, and keep board features usable while the Model_Pack is missing
    - _Requirements: 16.2, 16.7, 16.9_

  - [ ]* 7.4 Write property test for resumable verified downloads
    - **Property 38: Model download is resumable and verified**
    - **Validates: Requirements 16.3, 16.4, 16.5**

- [ ] 8. Voice input: VAD and turn detection
  - [ ] 8.1 Implement audio capture and the rechunker
    - Use `record` (echo cancel, noise suppression, auto gain, PCM16 16 kHz mono) and `audio_session` configuration
    - Add the `Rechunker` (exact 512-sample Float32 windows) and a 500 ms pre-roll ring buffer
    - The microphone exists only while the session screen is open and unmuted; handle denied permission with draw-only mode
    - _Requirements: 8.1, 8.7, 8.9_

  - [ ] 8.2 Implement Silero VAD
    - Load `silero_vad.onnx` through `flutter_onnxruntime` (input `[1,576]`, state `[2,1,128]`, `sr` int64) and verify input names at load
    - Add the pure `SileroSpeechGate` (threshold 0.5, min speech 250 ms, silence 1000 ms), a lazily created single session, and release 60 s after the last session screen closes
    - _Requirements: 8.1, 8.10, 8.12, 22.6, 22.8_

  - [ ] 8.3 Implement Smart Turn detection
    - Add audio preparation (resample to 16 kHz mono, last 8 s, left zero-pad to 128 000 samples) and run `smart-turn-v3.2-int8.onnx` through `flutter_onnxruntime`; complete when probability is at least 0.5
    - _Requirements: 8.3, 8.10, 8.11_

  - [ ] 8.4 Implement `TurnStateMachine`
    - Pure Dart machine with states idle, capturing, judging, finalizing, sending and thinking, 1 s silence trigger, unfinished timeout (4 s), max turn length (45 s), mute handling and silent discard
    - Expose turn state to the UI as a non-covering status indicator and a muted indicator
    - _Requirements: 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8_

  - [ ]* 8.5 Write property test for VAD input framing
    - **Property 8: Silero input framing is independent of chunking**
    - **Validates: Requirements 8.1, 8.12**

  - [ ]* 8.6 Write property test for Smart Turn input preparation
    - **Property 9: Smart Turn input preparation**
    - **Validates: Requirements 8.11**

  - [ ]* 8.7 Write property test for the turn state machine
    - **Property 10: Turn state machine behaviour**
    - **Validates: Requirements 8.2, 8.3, 8.4, 8.5, 8.6**

- [ ] 9. Student home and session management
  - [ ] 9.1 Build the Student home and session list
    - Paged list ordered by `updatedAt` with title, time and thumbnail, a primary New Session action when empty, session creation that opens the board within 2 s, rename, confirmed delete (session plus events), and resume
    - Fix the Cloud_Model name and settings in the session document at creation
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 9.16_

  - [ ]* 9.2 Write property test for session list ordering and deletion
    - **Property 47: Session list ordering**
    - **Validates: Requirements 2.3, 2.6**

- [ ] 10. Whiteboard
  - [ ] 10.1 Implement the board model and operations
    - Add `BoardSpec` (1600×1200), `BoardGeometry.clampPoint/clampRect`, the sealed `BoardElement` types, `BoardOp` and `BoardState.apply`, `TutorRegistry` (create, edit and remove rules that touch only Tutor-created ids), and undo and redo for Student history
    - _Requirements: 7.1, 9.3, 9.6, 9.7, 9.8_

  - [ ] 10.2 Implement the eraser
    - `Eraser.apply` with segment-distance tests that split strokes into runs of at least 2 points without bridging, applied identically to Student and Tutor ink; rich elements are removed whole
    - _Requirements: 7.3_

  - [ ] 10.3 Build the board canvas, gestures and toolbar
    - Committed and live-stroke layers, point thinning, one `Path` per stroke, `RepaintBoundary` per rich element, pen, finger and stylus input, straight lines with drag preview, erase, undo, redo, clear with confirmation, and a single colour picker
    - Render Tutor SVG, LaTeX, text and plots on the same layer as ink, with zoom and pan
    - Add semantic labels and non-pointer alternatives for each toolbar control
    - _Requirements: 7.2, 7.4, 7.5, 7.6, 7.9, 7.10, 23.1_

  - [ ] 10.4 Implement the camera director
    - Animated framing with 10% padding, clamped to bounds, auto-tracking paused after manual pan or zoom until the next reply, and immediate updates when reduced motion is on
    - _Requirements: 9.9, 23.5_

  - [ ] 10.5 Implement the board journal and checkpoints
    - `BoardJournal` flushes at most every 5 s while ops arrive and on pause or pop, writes `board_ops` events, and writes compressed `board_checkpoint` heavy events (on pause, after 200 ops, every 5 min), updating `checkpointSeq`
    - Resume from the checkpoint plus later ops; run compression off the UI thread
    - _Requirements: 2.4, 7.7, 12.4, 21.7, 22.8_

  - [ ]* 10.6 Write property test for coordinate bounds
    - **Property 1: Board coordinates stay in bounds**
    - **Validates: Requirements 7.1, 9.8**

  - [ ]* 10.7 Write property test for the eraser
    - **Property 2: Eraser splits strokes without bridging**
    - **Validates: Requirements 7.3**

  - [ ] 10.8 Implement the plot evaluator and landmark computation
    - Parse analytic expressions, sample on-device within the element rectangle, and compute landmarks (roots, extrema, intercepts and similar) by name, skipping names that do not apply
    - Accept no coordinates from the Tutor
    - _Requirements: 9.4, 9.5_

  - [ ]* 10.9 Write property test for plots and landmarks
    - **Property 5: Plots and landmarks are computed on the device and stay in bounds**
    - **Validates: Requirements 9.4, 9.5**

  - [ ]* 10.10 Write property test for board snapshot round trip
    - **Property 6: Board snapshot round trip**
    - **Validates: Requirements 2.4, 7.7**

  - [ ]* 10.11 Write property test for autosave batching
    - **Property 7: Board autosave batching and durability**
    - **Validates: Requirements 7.7, 21.7**

  - [ ]* 10.12 Write property test for camera tracking
    - **Property 18: Camera tracking pauses after manual control**
    - **Validates: Requirements 9.9**

- [ ] 11. Turn capture and video encoding
  - [ ] 11.1 Implement `BoardCapture` and the frame sampler
    - Render committed elements to a `PictureRecorder` at 720×540, reuse the previous buffer when the revision is unchanged, and sample at 1 FPS in sync with audio
    - _Requirements: 8.2, 22.5, 22.8_

  - [ ] 11.2 Implement the native `TurnVideoEncoder`
    - Use `flutter_quick_video_encoder` (H.264 plus Opus into MP4), one video frame and exactly 1 s of PCM per step, and temp file cleanup
    - _Requirements: 8.5, 10.8, 22.8_

  - [ ] 11.3 Implement the web encoder and the audio-only fallback
    - WebCodecs with a vendored `mp4-muxer` through `js_interop`, closing every `VideoFrame` and `AudioData`
    - Capability probe with a fallback that sends audio-only transcript turns
    - _Requirements: 8.5, 24.6_

  - [ ] 11.4 Implement the quality ladder, spool and `TurnPipeline`
    - Per-turn spool, tiers T0, T1 and T2 with the 900 KiB ceiling, and a plain-language error if T2 still exceeds it
    - Wire the voice pipeline, frame sampler, encoder and turn persistence (metadata plus `turn_video` events in one batch) before sending
    - _Requirements: 8.5, 10.8, 12.3, 21.5, 21.7_

  - [ ]* 11.5 Write property test for frame downscale
    - **Property 11: Frame downscale preserves aspect and respects the limit**
    - **Validates: Requirements 22.5**

  - [ ]* 11.6 Write property test for the quality ladder
    - **Property 12: Encoder quality ladder meets the size ceiling**
    - **Validates: Requirements 10.8, 21.5**

- [ ] 12. Checkpoint - Voice, board and capture
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 13. Tutor loop
  - [ ] 13.1 Define the tool schema and `ReplyParser`
    - Add `tools.dart` with the function declarations, typed action classes, and the parser for `<[IGNORE_TURN]>` (Ignore, Invalid, or ordered items with undecodable items dropped)
    - _Requirements: 9.1, 9.3, 9.7, 9.12_

  - [ ] 13.2 Implement observation and memory edits
    - `applyEdits` (exact-once match, no overlap, blank-text set), `clampObservation` (two paragraphs, 1200 chars) and `clampMemory` (2000 chars)
    - Memory view and clear actions through `MemoryRepository`
    - _Requirements: 11.1, 11.2, 11.3, 11.5_

  - [ ] 13.3 Implement `ContextBuilder`
    - Build the system instruction (versioned prompt, locale, Student_Memory, last 3 session observations, current observation) and the history with the 7-video window and transcript substitution (10 s wait, placeholder)
    - Accept an optional, empty-by-default Teacher_Guidance input so that Phase 2b adds guidance without changing the builder's shape
    - _Requirements: 9.16, 10.1, 10.3, 10.4, 10.5, 11.4, 19.10_

  - [ ] 13.4 Implement `TranscriptionScheduler`
    - Background transcription of the turn leaving the 7-video window, at most once per turn, status tracked in metadata, failure tolerant, backfill on resume
    - _Requirements: 10.2_

  - [ ] 13.5 Implement `CloudClient` and `QuotaGuard`
    - `firebase_ai` calls with the Cloud_Model, retry with backoff and jitter (3 attempts), offline checks, and daily quota counting with near-limit status and reset time
    - File upload limit of 45 MB with plain-language errors and size reduction
    - _Requirements: 10.7, 14.3, 14.9, 21.3, 21.4, 21.6, 22.3, 22.4_

  - [ ] 13.6 Implement `SpeechChunker` and `SpeechPipeline`
    - Split on `.`, `!`, `?`, depth-one prefetch, sequential playback, captions equal to the playing chunk, and failure fallback to a caption
    - _Requirements: 17.1, 17.2, 17.3, 17.5, 17.7_

  - [ ] 13.7 Implement speech engines
    - Local_TTS through `mediapipe_audio` (Phonon), `CloudSpeech` for the Cloud_TTS_Model with in-memory WAV, and selection logic (Local when available and enabled, otherwise cloud)
    - _Requirements: 14.10, 17.4, 24.6_

  - [ ] 13.8 Implement `PlaybackEngine`
    - Ordered queue of camera, animation and speech, applied-op and speech journaling, suspend within 200 ms on voice, pen or stop, false-trigger resume from the interrupted chunk, `resume_explanation`, and halt behaviour
    - Clamp, skip invalid actions and keep Student ink untouchable
    - _Requirements: 9.2, 9.6, 9.7, 9.8, 9.10, 9.11, 9.13_

  - [ ] 13.9 Implement `TutorSessionController`
    - Orchestrate turn persistence before send, reply persistence before playback, interruption context, Retry turn on failure, and observation and memory tool handling
    - Keep the board unchanged on request failure
    - _Requirements: 9.1, 9.12, 9.13, 9.14, 9.15, 21.4, 21.7_

  - [ ] 13.10 Build the session screen
    - Landscape lock on Android and iOS, mic mute, captions and fullscreen controls collapsed under More on compact layouts, offline banner, retry and quota banners, keyboard shortcuts on web and macOS, and a Student memory view and clear screen
    - _Requirements: 7.8, 11.5, 17.5, 17.6, 21.3, 21.4, 22.4, 23.7_

  - [ ] 13.11 Add the locale and settings wiring for the Tutor
    - Pass the selected locale to context and speech; add settings for default captions and Local_TTS
    - _Requirements: 17.6, 19.10_

  - [ ]* 13.12 Write property test for reply parsing
    - **Property 16: Reply parsing and sentinel handling**
    - **Validates: Requirements 9.1, 9.7, 9.12**

  - [ ]* 13.13 Write property test for observation and memory edits
    - **Property 21: Observation and memory edits**
    - **Validates: Requirements 11.1, 11.2, 11.3**

  - [ ]* 13.14 Write property test for quota enforcement
    - **Property 44: Quota enforcement**
    - **Validates: Requirements 22.3, 22.4**

  - [ ]* 13.15 Write property test for speech chunking
    - **Property 19: Speech chunking preserves text**
    - **Validates: Requirements 17.1**

  - [ ]* 13.16 Write property test for the video window
    - **Property 13: Video window and transcript substitution**
    - **Validates: Requirements 10.1, 10.3, 10.4**

  - [ ]* 13.17 Write property test for transcription scheduling
    - **Property 14: Each older turn is transcribed at most once**
    - **Validates: Requirements 10.2**

  - [ ]* 13.18 Write property test for context contents
    - Cover Student_Memory, last 3 observations, current observation and locale; the Teacher_Guidance clause is added in Phase 2b
    - **Property 15: Context includes required Tutor inputs (Student-scoped subset)**
    - **Validates: Requirements 10.5, 11.4, 19.10**

  - [ ]* 13.19 Write property test for speech engine selection
    - **Property 36: Cloud speech selection**
    - **Validates: Requirements 14.10, 17.4**

  - [ ]* 13.20 Write property test for the speech pipeline
    - **Property 20: Speech pipeline is sequential with depth-one prefetch and failure tolerance**
    - **Validates: Requirements 17.2, 17.3, 17.5, 17.7**

  - [ ]* 13.21 Write property test for playback order and resume
    - **Property 17: Playback executes in order and resumes correctly**
    - **Validates: Requirements 9.2, 9.10, 9.11, 9.13**

  - [ ]* 13.22 Write property test for Tutor operations on Tutor elements
    - **Property 3: Tutor operations only touch Tutor elements**
    - **Validates: Requirements 9.3, 9.6**

  - [ ]* 13.23 Write property test for invalid action isolation
    - **Property 4: Invalid actions are isolated**
    - **Validates: Requirements 9.7**

  - [ ]* 13.24 Write property test for failed requests preserving the board
    - **Property 43: Failed Tutor request preserves the board**
    - **Validates: Requirements 21.4**

- [ ] 14. Checkpoint - Tutor loop
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 15. Hybrid inference and settings
  - [ ] 15.1 Define the typed `HybridBridge` interface
    - `OnDeviceStatus`, `OnDevicePrompt`, `HybridError`, validated `fromMap` parsing, and `HybridBridgeStub` returning `unsupported`, with conditional imports
    - _Requirements: 14.7, 14.8, 24.6_

  - [ ] 15.2 Implement the Android platform channel
    - Kotlin handler for `MethodChannel('dev.berete.dwino/hybrid')` and `EventChannel('dev.berete.dwino/hybrid/status')` wrapping Firebase AI Logic hybrid mode, with status, download progress, max input tokens and generate, off the main thread and without logging prompts
    - _Requirements: 14.7, 14.8_

  - [ ] 15.3 Implement the iOS and macOS platform channel
    - Swift handler with the same channel names and contract on top of the Apple SDK hybrid mode, shared between iOS and macOS
    - _Requirements: 14.7, 14.8_

  - [ ] 15.4 Implement the web bridge
    - `hybrid_web.dart` with `js_interop` bindings for the Firebase JS SDK hybrid mode and a one-time on-device availability probe
    - _Requirements: 14.7, 14.8_

  - [ ] 15.5 Implement `InferenceRouter`
    - Pure `route` function and `run` with cloud-only tasks (tutor turns, transcription, summaries), on-device first for Companion tools when allowed, input size limit, and cloud fallback on error, timeout or unavailable status; return `producedBy`
    - _Requirements: 14.3, 14.4, 14.5, 14.6, 14.9, 15.11, 15.12_

  - [ ] 15.6 Build the Inference_Preference setting
    - Settings screen with the two options and descriptions (on-device is less powerful), stored in Firestore and cached for offline use, plus on-device model status and download progress
    - _Requirements: 14.1, 14.2, 14.8_

  - [ ]* 15.7 Write property test for inference routing
    - **Property 35: Inference routing**
    - **Validates: Requirements 14.3, 14.4, 14.5, 14.6, 14.9, 15.11, 15.12**

- [ ] 16. Semantic search over the Student's own data
  - [ ] 16.1 Implement `RetrievalIndex` and the chunker
    - `MediaPipeRetrievalIndex` over `mediapipe_retrieval` with checkpoints and version metadata, `LexicalIndex` fallback, and `IndexChunker` (text only, at most 800 chars)
    - Make the index entry carry `ownerId` and `kind` so Teacher-scoped entries can be added later without a rebuild
    - _Requirements: 12.7, 18.1, 18.10, 18.12_

  - [ ] 16.2 Implement `IndexSyncService` for the Student scope
    - Per-collection incremental sync of the Student's own sessions and observations (page at most 100, checkpoint after a full page), exponential backoff, foreground snapshot listeners after the checkpoint, tombstone handling, version rebuild, and destroy on sign-out
    - _Requirements: 18.1, 18.3, 18.4, 18.5, 18.6, 18.7, 18.8, 18.9, 18.10, 18.11_

  - [ ] 16.3 Build search UI and the observation search tool
    - Ranked search results for the Student, and wire `search_session_observations` (date range, content or both) into `TutorSessionController` as the one follow-up request per turn
    - _Requirements: 10.6_

  - [ ]* 16.4 Write property test for sync checkpoint safety
    - **Property 39: Incremental sync checkpoint safety**
    - **Validates: Requirements 18.3, 18.4, 18.6, 18.7, 18.8**

  - [ ]* 16.5 Write property test for index scope and removal
    - **Property 40: Index scope and removal (Student scope)**
    - **Validates: Requirements 18.1, 18.5, 18.12**

  - [ ]* 16.6 Write property test for observation search filters
    - **Property 22: Observation search filters**
    - **Validates: Requirements 10.6**

- [ ] 17. Student-side hardening
  - [ ] 17.1 Add crash reporting with scrubbing
    - Crashlytics on Android and iOS through `ErrorScrubber` (type and stack only), log-only on web and macOS
    - _Requirements: 20.11, 21.8_

  - [ ] 17.2 Implement connectivity state and offline behaviour
    - Combine `connectivity_plus` with Firestore snapshot metadata, disable Tutor actions offline with a banner and retry, and handle lifecycle flush, microphone stop and playback suspend
    - _Requirements: 21.2, 21.3, 21.7_

  - [ ] 17.3 Accessibility pass
    - Semantic labels on all controls, 200% text scale support, 48×48 touch targets, focus traversal and visible focus on web and macOS, and reduced-motion handling
    - _Requirements: 23.1, 23.2, 23.4, 23.5, 23.6, 23.7_

  - [ ] 17.4 Add static checks and CI
    - `flutter analyze` with zero warnings, `print` and `debugPrint` ban outside `core/log.dart`, Slang regeneration and analyze, rules emulator tests and Dart tests in CI
    - _Requirements: 19.9, 20.11, 24.8_

  - [ ]* 17.5 Write widget tests for the Student screens
    - Auth, Student home, session screen (More cluster, captions, muted indicator) and settings at text scale 2.0
    - _Requirements: 23.1, 23.2, 24.7_

  - [ ]* 17.6 Write integration tests with fake endpoints
    - Replay recorded model replies (including `<[IGNORE_TURN]>`, edits and invalid actions) through the playback engine, persisted turn recovery after relaunch, and offline queue and reconnect
    - _Requirements: 9.7, 21.2, 21.7, 24.7_

  - [ ]* 17.7 Write repository query tests against the emulator
    - Run every Release 1 repository query once to prove declared indexes and paging limits
    - _Requirements: 12.8, 22.1, 24.7_

- [ ] 18. Checkpoint - Release 1, Step 1 complete
  - Ensure all tests pass, ask the user if questions arise.

## Release 1, Step 2: Companion tools (Student perspective only)

- [ ] 19. Companion tools
  - [ ] 19.1 Implement the Companion controller and result storage
    - Shared prompt builders and JSON parsers, `CompanionResultRepository` (20 KB limit) with Firestore implementation, and routing through `InferenceRouter` with the producing model class stored on each result
    - _Requirements: 15.1, 15.2, 15.3, 15.10, 15.11, 15.12_

  - [ ] 19.2 Build Summarize, Translate and Quiz screens
    - Text and file input, target language, quiz generation from a topic or text, scoring, a producing model indicator, and an offline state that disables cloud runs
    - _Requirements: 15.1, 15.2, 15.3, 15.11, 21.3_

  - [ ] 19.3 Implement True_False_Game logic
    - Pure state machine for Tutor-asks and Student-asks rounds, truth choice sealed before the answer is requested, score constants and a floor at zero
    - _Requirements: 15.4, 15.5, 15.6, 15.7, 15.8, 15.9_

  - [ ] 19.4 Build the True_False_Game screen
    - Round UI, judgement with optional reason and actual answer, and score display with result storage
    - _Requirements: 15.4, 15.5, 15.6, 15.7, 15.10_

  - [ ]* 19.5 Write property test for game scoring
    - **Property 37: True_False_Game scoring and sealing**
    - **Validates: Requirements 15.5, 15.6, 15.7, 15.8, 15.9**

  - [ ] 19.6 Index Companion_Tool results
    - Extend `IndexChunker` and `IndexSyncService` with the `companionResults` collection and add results to the Student's search
    - _Requirements: 18.1, 18.3, 18.4_

  - [ ]* 19.7 Write unit tests for Companion prompt builders and parsers
    - Cover malformed model output, the 20 KB limit and routing hand-off
    - _Requirements: 15.1, 15.2, 15.3, 15.10, 15.12_

- [ ] 20. Checkpoint - Release 1 complete
  - Ensure all tests pass, ask the user if questions arise.

## DEFERRED - Phase 2a: Teacher accounts and linking (not part of Release 1)

Start only after Release 1 is tested and validated.

- [ ] 21. Teacher accounts, invitations and linking
  - [ ] 21.1 Add Teacher sign-up, role choice and age gate
    - Role selection before any other screen for new users, Teacher sign-up, role-based home routing, birth year entry with `linkEligible` and parental consent confirmation, and a Teacher home shell
    - _Requirements: 1.2, 1.3, 20.6, 20.10_

  - [ ] 21.2 Implement Invite and Link repositories and redemption logic
    - Add `InviteRepository` and `LinkRepository` interfaces and Firestore implementations, `RedemptionDecision.evaluate`, transactional `redeem` (counter increment and Link in one transaction), 10-character secure codes, revoke, and link removal by either party
    - _Requirements: 3.1, 3.2, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9_

  - [ ] 21.3 Extend rules and indexes for Teacher access
    - Add rules for `invites` and `links`, the linked-Teacher read path on sessions, events, summaries and tombstones, no Teacher write access, and no Teacher access to private memory; add indexes for links and invites
    - _Requirements: 3.4, 3.7, 3.8, 6.2, 6.3, 11.6, 20.3, 20.4, 20.5_

  - [ ] 21.4 Build invite and redemption screens
    - Teacher invite creation (expiry, max uses, code and link), Student code entry and deep link `/join/<code>`, consent screen with the Teacher name and the review disclosure, pending code preserved through sign-in, and link removal for both roles
    - _Requirements: 3.1, 3.2, 3.3, 3.7, 3.8, 3.10, 6.6_

  - [ ] 21.5 Build the Teacher linked-Student list
    - List of linked Students with link removal, using paged queries and listeners only on the visible screen
    - _Requirements: 3.8, 3.9, 22.1, 22.2_

  - [ ] 21.6 Extend account deletion to Teacher scope
    - Delete invites, links, and Teacher-owned data in batches of 400 before deleting the Auth user, and delete the Student's Link and cross-owner records
    - _Requirements: 1.5_

  - [ ]* 21.7 Write property test for invite redemption
    - **Property 32: Invite redemption decision**
    - **Validates: Requirements 3.1, 3.4, 3.5, 3.6**

  - [ ]* 21.8 Extend the authorization matrix for Teachers
    - Add Teacher with Link, Teacher without Link, invites and links to the generated matrix
    - **Property 29: Authorization matrix (Teacher extension)**
    - **Validates: Requirements 3.7, 3.8, 6.2, 6.3, 11.6, 20.3, 20.4**

  - [ ]* 21.9 Extend the account deletion property test to Teacher scope
    - **Property 45: Account deletion completeness (Teacher extension)**
    - **Validates: Requirements 1.5**

- [ ] 22. Checkpoint - Phase 2a (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## DEFERRED - Phase 2b: Groups, guidance and assignments (not part of Release 1)

- [ ] 23. Groups, Teacher_Guidance and Assignments
  - [ ] 23.1 Implement Groups
    - `GroupRepository` and UI for create, rename, delete, add and remove members (Link required), removal of the Student from all groups when a Link is removed, and multiple groups per Student
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5_

  - [ ] 23.2 Implement Teacher_Guidance
    - `GuidanceRepository` and UI for instruction, exercises, programs and attachments (900 KiB each)
    - _Requirements: 5.1_

  - [ ] 23.3 Implement Assignments
    - Creation with exactly one target type, optional due date, instruction, exercises and guidance reference, target resolution into per-Student status records in batches, edit with revision bump, and the Teacher view of per-Student completion
    - _Requirements: 5.2, 5.3, 5.4, 5.7, 5.8_

  - [ ] 23.4 Extend rules and indexes for groups, guidance and assignments
    - Add rules for `groups`, `members`, `guidance`, `attachments`, `assignments` and `statuses`, including the collection-group read for Students, and the matching composite indexes
    - _Requirements: 4.2, 5.2, 20.4, 20.5_

  - [ ] 23.5 Build the Student assignment list
    - Open Assignments ordered by due date, changed-assignment indicator, and starting a Tutor_Session linked to an Assignment
    - _Requirements: 5.5, 5.7, 5.8_

  - [ ] 23.6 Feed Teacher_Guidance to the Tutor and Quiz
    - Populate the `ContextBuilder` guidance input for sessions linked to an Assignment or an active Link, and add Assignment as a Quiz source
    - _Requirements: 5.6, 15.3_

  - [ ]* 23.7 Write property test for group membership
    - **Property 33: Group membership is a subset of Links**
    - **Validates: Requirements 4.2, 4.3, 4.4**

  - [ ]* 23.8 Write property test for assignment targets
    - **Property 34: Assignment target resolution and ordering**
    - **Validates: Requirements 5.2, 5.4, 5.7**

  - [ ]* 23.9 Extend the context property test with guidance
    - **Property 15: Context includes required Tutor inputs (guidance extension)**
    - **Validates: Requirements 5.6, 10.5**

- [ ] 24. Checkpoint - Phase 2b (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## DEFERRED - Phase 2c: Teacher review, Replay and summaries (not part of Release 1)

- [ ] 25. Session review and Replay
  - [ ] 25.1 Implement `ReplayTimeline` and `ReplayController`
    - Metadata-only paging, `stateAt(t)` from the nearest checkpoint plus ops, a ticker with 0.5×, 1×, 1.5× and 2× speeds, a memory window with LRU checkpoint cache, placeholders for unloadable events, and a read-only repository facade
    - _Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.8_

  - [ ] 25.2 Build the Replay screen
    - Play, pause, seek, speed controls, Tutor speech captions, summary and observation highlights, and on-demand turn video playback
    - _Requirements: 13.2, 13.4, 13.6, 13.9_

  - [ ] 25.3 Implement `SummaryService`
    - Generate the Session_Summary once with the Cloud_Model (no video) at session end or when a Teacher opens a session without one, using create-once semantics and reading the winner on conflict
    - _Requirements: 13.7_

  - [ ] 25.4 Build Teacher session review
    - Per-Student session list with Session_Observations and Session_Summaries, session detail with a Replay action, and no write controls
    - _Requirements: 6.1, 6.2, 6.3, 6.4_

  - [ ] 25.5 Add Replay and summaries to the Student experience
    - Replay entry from the Student's session list and the summary trigger when a session ends
    - _Requirements: 13.1, 13.6, 13.7_

  - [ ]* 25.6 Write property test for replay seeking
    - **Property 27: Replay seek equivalence and bounded memory**
    - **Validates: Requirements 13.1, 13.3, 13.5, 13.8**

  - [ ]* 25.7 Write property test for single summary creation
    - **Property 28: Summary is created once**
    - **Validates: Requirements 13.7**

- [ ] 26. Checkpoint - Phase 2c (deferred)
  - Ensure all tests pass, ask the user if questions arise.

## DEFERRED - Phase 2d: Teacher search and final hardening (not part of Release 1)

- [ ] 27. Teacher-scoped search and final hardening
  - [ ] 27.1 Extend the Retrieval_Index and sync to Teacher scope
    - Index Teacher_Guidance and Assignments, add per-Student sync keys for linked Students' observations and summaries, purge by owner when a Link is removed, and index Session_Summaries for Students
    - _Requirements: 6.5, 18.1, 18.2, 18.5_

  - [ ] 27.2 Build Teacher search UI
    - Ranked search over linked Students' sessions and observations
    - _Requirements: 6.5_

  - [ ] 27.3 Teacher-side hardening
    - Offline banners, accessibility labels, text scale, focus and touch targets on Teacher screens, and crash scrubbing coverage
    - _Requirements: 21.3, 23.1, 23.2, 23.6, 23.7_

  - [ ] 27.4 Extend CI for Teacher features
    - Add Teacher rules tests, string-literal lint coverage and emulator query tests for the new collections to CI
    - _Requirements: 12.8, 20.7, 24.7, 24.8_

  - [ ]* 27.5 Extend the index scope property test to Teachers
    - **Property 40: Index scope and removal (Teacher extension)**
    - **Validates: Requirements 6.5, 18.2, 18.5**

  - [ ]* 27.6 Write widget tests for Teacher screens
    - Invite, linked Students, groups, assignments, review and Replay controls at text scale 2.0
    - _Requirements: 23.1, 23.2, 24.7_

  - [ ]* 27.7 Write Teacher integration tests
    - Invite redemption, assignment propagation, link removal revoking access and index entries
    - _Requirements: 3.7, 5.4, 18.5, 24.7_

- [ ] 28. Final checkpoint - Teacher release
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster delivery
- Release 1 contains tasks 1-20 only. Tasks 21-28 are deferred until Release 1 is tested and validated
- Teacher requirements (3, 4, 5, 6, and the Teacher clauses of 1.2, 11.6, 13.7, 18.2, 20.3, 20.4, 20.10) are referenced only by deferred tasks
- Student-scoped data and rules are forward compatible: Phase 2 only adds rules, indexes and collections
- Each task references specific requirements for traceability
- Property tests validate the universal correctness properties of the design
- Open items in the design (Cloud_TTS adapter surface, hybrid SDK APIs, web support of `mediapipe_*` packages, encoder size per tier) are verified while implementing tasks 11, 13, 15 and 16

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "2.1"] },
    { "id": 2, "tasks": ["1.3", "1.4", "2.2", "3.1"] },
    { "id": 3, "tasks": ["2.3", "2.4", "3.2"] },
    { "id": 4, "tasks": ["3.3", "3.5"] },
    { "id": 5, "tasks": ["3.4", "3.6", "3.7", "3.8", "4.1"] },
    { "id": 6, "tasks": ["4.2", "4.3", "5.1", "5.2"] },
    { "id": 7, "tasks": ["4.4", "4.5", "5.3", "5.4", "5.5"] },
    { "id": 8, "tasks": ["6"] },
    { "id": 9, "tasks": ["7.1", "8.1"] },
    { "id": 10, "tasks": ["7.2", "8.2", "8.3"] },
    { "id": 11, "tasks": ["7.3", "7.4", "8.4", "8.5", "8.6"] },
    { "id": 12, "tasks": ["8.7", "9.1", "10.1"] },
    { "id": 13, "tasks": ["9.2", "10.2", "10.4", "10.6", "10.8"] },
    { "id": 14, "tasks": ["10.3", "10.5", "10.7", "10.9", "10.12"] },
    { "id": 15, "tasks": ["10.10", "10.11", "11.1", "11.2", "11.3"] },
    { "id": 16, "tasks": ["11.4", "11.5"] },
    { "id": 17, "tasks": ["11.6"] },
    { "id": 18, "tasks": ["12"] },
    { "id": 19, "tasks": ["13.1", "13.2", "13.5", "13.6"] },
    { "id": 20, "tasks": ["13.3", "13.4", "13.7", "13.12", "13.13", "13.14", "13.15"] },
    { "id": 21, "tasks": ["13.8", "13.16", "13.17", "13.18", "13.19", "13.20"] },
    { "id": 22, "tasks": ["13.9", "13.21", "13.22", "13.23"] },
    { "id": 23, "tasks": ["13.10", "13.11", "13.24"] },
    { "id": 24, "tasks": ["14"] },
    { "id": 25, "tasks": ["15.1"] },
    { "id": 26, "tasks": ["15.2", "15.3", "15.4", "15.5"] },
    { "id": 27, "tasks": ["15.6", "15.7"] },
    { "id": 28, "tasks": ["16.1"] },
    { "id": 29, "tasks": ["16.2"] },
    { "id": 30, "tasks": ["16.3", "16.4", "16.5", "16.6"] },
    { "id": 31, "tasks": ["17.1", "17.2"] },
    { "id": 32, "tasks": ["17.3", "17.4"] },
    { "id": 33, "tasks": ["17.5", "17.6", "17.7"] },
    { "id": 34, "tasks": ["18"] },
    { "id": 35, "tasks": ["19.1", "19.3"] },
    { "id": 36, "tasks": ["19.2", "19.4", "19.5", "19.6", "19.7"] },
    { "id": 37, "tasks": ["20"] },
    { "id": 38, "tasks": ["21.1", "21.2", "21.3"] },
    { "id": 39, "tasks": ["21.4", "21.5", "21.6"] },
    { "id": 40, "tasks": ["21.7", "21.8", "21.9"] },
    { "id": 41, "tasks": ["22"] },
    { "id": 42, "tasks": ["23.1", "23.2", "23.4"] },
    { "id": 43, "tasks": ["23.3"] },
    { "id": 44, "tasks": ["23.5", "23.6"] },
    { "id": 45, "tasks": ["23.7", "23.8", "23.9"] },
    { "id": 46, "tasks": ["24"] },
    { "id": 47, "tasks": ["25.1", "25.3"] },
    { "id": 48, "tasks": ["25.2", "25.4", "25.6", "25.7"] },
    { "id": 49, "tasks": ["25.5"] },
    { "id": 50, "tasks": ["26"] },
    { "id": 51, "tasks": ["27.1", "27.3"] },
    { "id": 52, "tasks": ["27.2", "27.4", "27.5"] },
    { "id": 53, "tasks": ["27.6", "27.7"] },
    { "id": 54, "tasks": ["28"] }
  ]
}
```
