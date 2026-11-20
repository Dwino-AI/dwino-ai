# Design Document

## Overview

Dwino AI is a Flutter application (Android, iOS, macOS, web) with no custom backend. Firebase Auth identifies users. Cloud Firestore is the only data store. Firebase AI Logic hosts the Cloud_Model (`gemini-4-hydrogen`) and the Cloud_TTS_Model (`gemini-3.8-flash-lite-tts`). Everything else runs on the device: voice activity detection, end-of-turn detection, video encoding, whiteboard rendering, function plotting, local text-to-speech and the semantic Retrieval_Index.

The central design decisions:

1. **One logical board, one ordered timeline.** Student ink, Tutor elements, captured frames and Tutor coordinates all use a fixed 1600×1200 space. A Tutor reply is executed as a strictly sequential queue of camera, animation and speech steps.
2. **The Tutor never supplies geometry it can get wrong.** Plots are evaluated and landmarks computed on the device from expressions and names. The Tutor can only address elements it created.
3. **Events are the unit of storage.** A session is one small document. Everything that happens (turns, replies, board operations, checkpoints) is an immutable event document with an idempotent ID. Replay, resume, sync and teacher review all read events.
4. **Cost and size are bounded by construction.** At most 7 videos per request, 900 KiB per heavy document, 50-document pages, listeners only on visible screens, a daily request quota, and a streaming encoder with a quality ladder.
5. **Platform differences hide behind interfaces with defined fallbacks.** Hybrid inference, Local_TTS, retrieval, video encoding and model storage each have a native, a web and a fallback implementation.

### Key assumptions and deliberate interpretations

These resolve places where two requirements pull in different directions or where a package capability must be verified. Each is listed in "Open Items" with its verification step.

| # | Topic | Decision |
|---|-------|----------|
| A1 | Teacher cannot write sessions (6.3, 20.3) but must generate a missing Session_Summary (13.7) | The summary is stored in `sessionSummaries/{sessionId}`, a create-once document that the owner or a linked Teacher may create. The session document carries only `hasSummary`, set by the owning Student. |
| A2 | Client SDKs cannot project fields, but metadata screens must not load Turn_Video bytes (12.6) | A Student_Turn is two Session_Event documents with the same sequence number: a metadata event and a heavy event holding the bytes. Metadata queries filter `heavy == false`. |
| A3 | Board state autosave "to the session" (7.7) and 1 MiB limit (12.4) | Board state is a journal of `board_ops` events plus periodic `board_checkpoint` heavy events. The session document stores only the pointer `checkpointSeq`. |
| A4 | Daily quota (22.3) with no backend | Enforced by the client and bounded by Security_Rules (a counter that can only grow by one per write and never above the configured cap). Firebase AI Logic quotas and App Check remain the hard backstop. |
| A5 | 45 MB file limit (10.7) versus the Firebase AI Logic inline request ceiling | Files are validated at 45 MB, then reduced (image downscale, text extraction) to fit the request budget. If the reduced payload still exceeds the budget, the Student sees a plain-language error. |
| A7 | VAD model layout | The reference JavaScript implementation uses the sherpa-style Silero layout: `input [1,576]`, `state [2,1,128]`, `sr int64`. The same contract is implemented in Dart and checked against the model's input names at load. |

## Architecture

```mermaid
flowchart LR
  subgraph UI["Presentation (Flutter widgets)"]
    Screens["Auth · Student · Teacher · Session · Replay · Companion"]
  end
  subgraph Feat["Feature controllers (Riverpod, code generated)"]
    TutorCtl["TutorSessionController"]
    TurnCtl["TurnPipeline"]
    PlayCtl["PlaybackEngine"]
    ReplayCtl["ReplayController"]
    CompCtl["CompanionController"]
    SyncCtl["IndexSyncService"]
  end
  subgraph Core["Core services (interfaces)"]
    Board["BoardEngine"]
    Infer["InferenceRouter"]
    Speech["SpeechOutput"]
    Voice["VoiceInput (VAD + TurnDetector)"]
    Enc["TurnVideoEncoder"]
    Models["ModelProvisioner"]
    Ret["RetrievalIndex"]
    Repos["Repositories (Firestore)"]
  end
  subgraph Plat["Platform adapters"]
    Hybrid["HybridBridge: MethodChannel / js_interop"]
    FAI["firebase_ai (cloud)"]
    Onnx["flutter_onnxruntime"]
    Phonon["mediapipe_audio Phonon"]
    MPR["mediapipe_retrieval"]
    FS[("Cloud Firestore + offline cache")]
  end
  Screens --> Feat
  Feat --> Core
  Infer --> Hybrid
  Infer --> FAI
  Voice --> Onnx
  Speech --> Phonon
  Speech --> FAI
  Ret --> MPR
  Repos --> FS
```

### Layering rules

- Widgets hold no business logic. Controllers expose immutable state and intents.
- Feature code depends on repository **interfaces** (24.3). Only `data/firestore/*` imports `cloud_firestore`.
- Pure logic (chunker, plotter, landmarks, board operations, context builder, scoring, router, redemption decision) lives in plain Dart with no Flutter or Firebase imports so it is unit and property testable.
- Platform differences use conditional imports (`*_io.dart`, `*_web.dart`, `*_stub.dart`), each paired with a fallback.

### Module layout

```
app/lib/
  main_{dev,staging,production}.dart, app.dart      # existing flavor entry points
  core/
    constants.dart            # board size, FPS, timeouts, limits, model URLs (dart-define overrides)
    errors.dart               # AppError taxonomy -> localized message keys
    log.dart                  # redacting logger
    result.dart, clock.dart, backoff.dart
    i18n/                     # slang config glue: locale bootstrap, Riverpod providers (see Localisation)
    platform/                 # capability probes + fallbacks
  data/
    models/                   # immutable models + (de)serialisers
    repositories/             # abstract interfaces
    firestore/                # implementations, converters, paging, index of collection names
  features/
    auth/  student/  teacher/  tutor/  replay/  companion/  settings/  models_setup/
    tutor/
      board/ (elements, ops, painter, eraser, camera, capture)
      voice/ (vad, turn_detector, audio_prep, turn_state_machine)
      capture/ (frame source, encoder, spool, tiers)
      ai/ (context_builder, tools, parser, prompts, transcription, quota)
      playback/ (queue, suspend, tts_pipeline, captions)
  inference/                  # InferenceRouter, CloudClient, HybridBridge (typed), CloudSpeech
  search/                     # RetrievalIndex, IndexSyncService, lexical fallback
  firebase/                   # options per flavor, App Check, Firestore settings
firestore.rules, firestore.indexes.json, firebase.json, rules_test/   # repo root of app/
```

### Flavors and Firebase projects

The existing dev, staging and production flavors each bind to one Firebase project (20.9). `firebase/options.dart` selects `FirebaseOptions` from the flavor. `AppConfig` per flavor carries `minAgeForLinking`, log verbosity, App Check provider mode (debug token only in dev) and the missing-translation reporting switch (19.9).

### Startup path (22.7)

1. `runApp` immediately with a splash that reads only `FirebaseAuth.currentUser` (synchronous restore).
2. The role comes from the Firestore cache (`Source.cache` first, then server) so the home screen renders from cache within 3 seconds.
3. Model files, the Retrieval_Index and the Hybrid_Bridge probe initialise lazily after first frame. Nothing on the startup path waits on a network call or an ONNX load.

## Components and Interfaces

### Repository interfaces

One repository per aggregate. Each returns typed models and paged streams. All paged reads take a `PageCursor` and a `limit` (default 25, hard max 50, 22.1; sync max 100, 18.8).

```dart
abstract interface class AuthRepository {
  Stream<AuthUser?> authState();
  Future<AuthUser> signInEmail(String email, String password);
  Future<AuthUser> signUpEmail(String email, String password);
  Future<AuthUser> signInGoogle();
  Future<AuthUser> signInApple();          // iOS, macOS only
  Future<void> signOut();
  Future<void> reauthenticate(AuthCredentialInput input);
  Future<void> deleteAuthUser();
}

abstract interface class UserRepository {
  Future<UserProfile?> get(String uid, {bool cacheFirst = true});
  Future<void> createProfile(UserProfile p);              // role chosen once
  Future<void> updateSettings(String uid, UserSettings s);
  Future<void> markDeletionPending(String uid);
}

abstract interface class SessionRepository {
  Future<Page<SessionSummaryCard>> list(String ownerId, {PageCursor? after, int limit = 25});
  Stream<TutorSession> watch(String sessionId);            // visible screen only
  Future<TutorSession> create(NewSession s);
  Future<void> rename(String sessionId, String title);
  Future<void> updateProgress(String sessionId, SessionProgress p); // observation, thumbnail, checkpointSeq, lastSeq
  Future<void> deleteWithEvents(String sessionId);         // paged batch delete
}

abstract interface class EventRepository {
  Future<void> appendBatch(String sessionId, List<SessionEvent> events);  // idempotent
  Future<Page<SessionEventMeta>> pageMeta(String sessionId, {int afterSeq, int limit = 50});
  Future<Uint8List?> loadHeavy(String sessionId, int seq, String part);
  Future<void> setTranscript(String sessionId, int seq, Transcript t);
}

abstract interface class LinkRepository   { /* watchForTeacher, watchForStudent, remove */ }
abstract interface class InviteRepository { /* create, revoke, get(code), redeem(code, studentId) as one transaction */ }
abstract interface class GroupRepository  { /* CRUD, addMember, removeMember, watchMembers */ }
abstract interface class GuidanceRepository { /* CRUD + attachments */ }
abstract interface class AssignmentRepository { /* create (resolve targets), update, listForStudent, statusesFor */ }
abstract interface class MemoryRepository { Future<String> read(String uid); Future<void> write(String uid, String text); Future<void> clear(String uid); }
abstract interface class CompanionResultRepository { /* save, page */ }
abstract interface class SummaryRepository { Future<SessionSummary?> get(String sid); Future<bool> createOnce(SessionSummary s); }
abstract interface class UsageRepository { Future<DailyUsage> today(String uid); Future<void> increment(String uid); Future<QuotaConfig> config(); }
abstract interface class TombstoneRepository { Future<void> write(Tombstone t); Stream<List<Tombstone>> after(String ownerId, Timestamp checkpoint); }
```

### Board engine (7, 9)

The board is first-party code built on `CustomPainter`, `InteractiveViewer`-style transform control and a pure-Dart operation model.

**Coordinates.** `BoardSpec.width = 1600`, `height = 1200`. `BoardGeometry.clampPoint/clampRect` is the only way an external coordinate (Tutor action, camera target) enters the board (9.8). The board is letterboxed at any window size. The widget-to-board transform is a single `Matrix4` that the camera director animates.

**Element model.** Elements are immutable value objects in a single ordered list (z-order = list order).

```dart
sealed class BoardElement { String get id; Origin get origin; }   // origin: student | tutor
final class InkStroke extends BoardElement { List<Pt> points; int argb; double width; }  // student or tutor-straight
final class TextElement extends BoardElement { Rect rect; String text; double size; int argb; }
final class MathElement extends BoardElement { Rect rect; String latex; double size; int argb; }
final class SvgElement extends BoardElement { Rect rect; String svg; }
final class PlotElement extends BoardElement { Rect rect; String expression; double xMin, xMax; double? yMin, yMax; int argb; }
final class LandmarkElement extends BoardElement { String targetId; String name; List<Marker> markers; int argb; }
```

Tutor elements store **source** (text, LaTeX, SVG, expression), never rasters. Rasters are a bounded in-memory LRU cache keyed by `(id, contentHash, scaleBucket)`. This keeps Firestore documents small, keeps zoomed rendering crisp, and lets Replay rebuild the board from events without large assets.

**Operations.** All changes go through `BoardOp` values applied by `BoardState.apply(op) -> BoardState`:

`AddStroke`, `ReplaceStrokes(removedIds, addedStrokes)` (eraser), `AddElement`, `EditElement`, `RemoveElement`, `Clear`, `Undo`, `Redo` (student history only). Ops are serialisable and are the payload of `board_ops` events, which makes autosave, resume and Replay the same code path.

**Registry.** `TutorRegistry` maps `elementId -> {type, rect, createdInTurn}` and is part of the snapshot. Rules:
- Create with an existing ID: skip and log (9.7).
- `edit/remove/point_at/focus_viewport/mark_landmarks` with an unknown ID or with an ID of a student element: skip and log. Student strokes are never in the registry, so no tool call can address them (9.6).

**Eraser (7.3).** `Eraser.apply(stroke, eraserPath, radius)` walks the stroke polyline, removes every point within the radius of the eraser path (segment-distance test, so fast swipes do not skip points), and returns the remaining runs as separate strokes, each with at least 2 points. No segment joins two runs. Rich elements touched by the eraser are removed whole. The same function handles Student and Tutor ink.

**Rendering performance (7.9).**
- Two layers: committed layer (repaints only when `BoardState.revision` changes) and live-stroke layer (repaints per accepted point).
- Points closer than 1.5 units to the previous point are dropped. Strokes paint as one `Path` per stroke with no `saveLayer`.
- Each rich element sits in its own `RepaintBoundary` and is keyed by id. Plot samples are cached by `(expression, range, rect)`.
- Only the toolbar undo/redo buttons subscribe to the board; the session screen itself does not rebuild while drawing.
- The pen path reads pointer events at the platform sampling rate and uses `PointerEvent.getCoalescedEvents` where available.

**Camera director.** `CameraDirector.frame(rect)` animates the transform to centre `rect` with 10% padding over 300–500 ms (ease-in-out), clamped to board bounds. `focus_viewport` uses the same call. If the Student pans or zooms during a Tutor reply, `autoTracking = false` until the next reply (9.9). With reduced motion enabled (23.5), animation durations become 0.

**Capture renderer.** `BoardCapture.frame()` paints the committed elements directly onto a `ui.PictureRecorder` canvas at scale `720/1600` (720×540) and calls `Picture.toImage`, then `toByteData(rawRgba)`. No widget screenshot is taken. If `revision` has not changed since the previous frame, the previous RGBA buffer is reused (no re-render). The long side is 720 px, below the 800 px cap (22.5).

**Autosave (7.7, A3).** `BoardJournal` collects ops, flushes at most once every 5 seconds while ops arrive (and on lifecycle `paused`/`inactive` and screen pop), and writes one `board_ops` event per flush through `EventRepository.appendBatch`. A `board_checkpoint` heavy event (zlib-compressed JSON of the full snapshot with registry and viewport) is written on pause, on leave, after 200 ops, or every 5 minutes of continuous change, whichever comes first. `sessions/{id}.checkpointSeq` points at the newest checkpoint. Resume loads the checkpoint and applies later `board_ops` events (2.4). Compression and JSON encoding run on `Isolate.run` on native; on web (no isolates) they run in chunks yielding to the event loop.

### Voice input pipeline (8)

```mermaid
flowchart LR
  Mic["record stream<br/>PCM16 16 kHz mono<br/>AEC + NS + AGC"] --> Rechunk["Rechunker<br/>512-sample windows"]
  Rechunk --> Pre["Pre-roll ring buffer<br/>500 ms"]
  Rechunk --> VAD["Silero VAD (ONNX)"]
  VAD --> SM["TurnStateMachine"]
  SM -->|"1 s silence"| TD["Smart Turn v3.2 int8 (ONNX)"]
  TD --> SM
  SM --> Cap["Frame sampler 1 FPS + PCM spool"]
  Cap --> Enc["TurnVideoEncoder"]
```

**Audio capture.** `record` is configured with `echoCancel`, `noiseSuppress`, `autoGain`, PCM16, 16 kHz, mono. `audio_session` is configured once after all audio plugins load (iOS `playAndRecord` + `voiceChat`; Android `voiceCommunication`/`speech`). The microphone stream exists only while the Session screen is open and the microphone is unmuted (8.7). Muting stops the stream and releases the recorder; the muted indicator is part of the control cluster.

**Rechunker.** Converts arbitrary PCM chunk sizes into exact 512-sample Float32 windows using a preallocated buffer (no per-window allocation). It also feeds the pre-roll ring buffer (500 ms) so the first syllable before the VAD trigger is included in the turn.

**Silero VAD (8.1, 8.12).** Loaded through `flutter_onnxruntime` on all four platforms. The Dart port mirrors the reference implementation exactly:

- Inputs: `input` float32 `[1,576]` (the last 64 context samples followed by 512 new samples), `state` float32 `[2,1,128]`, `sr` int64 scalar `16000`. Outputs: `output` (probability) and `stateN` (next state).
- After each run: `state = stateN`, `context = last 64 samples of input`.
- Speech decision state machine with `threshold = 0.5`, negative threshold `max(threshold − 0.15, 0.01)`, `minSpeechMs = 250`, `minSilenceMs = vadSilenceMs = 1000`. The decision logic is a pure class `SileroSpeechGate` with the same branches as the reference `isSpeech`, tested independently of the model.
- One `OrtSession` per app run, created lazily when the first voice session starts and released 60 s after the last session screen closes (22.6). Tensors for `sr` are created once and reused. Window processing is serialised so ordering is preserved.
- Cost: about 31 runs per second only while the microphone is unmuted.

**Smart Turn (8.3–8.5, 8.11).** The model contains the Whisper feature extraction, so Dart does only: resample to 16 kHz mono (a no-op when `record` already delivers 16 kHz), keep the last 8 s (128 000 samples), left-pad with zeros to exactly 128 000, and feed `[1,128000]` float32 to `session.inputNames[0]`. The single output value is the end-of-turn probability; `complete = probability >= 0.5`. The detector runs only when the VAD reports 1 s of trailing silence, so it costs a few runs per turn.

**TurnStateMachine** (pure Dart, deterministic, driven by events):

```
states: idle → capturing → judging → (capturing | finalizing) → sending → thinking → idle
idle        --speechStart-->                  capturing   (begin spool with pre-roll; start frame sampler)
capturing   --silence(1000ms)-->              judging
judging     --detector.complete-->            finalizing
judging     --detector.incomplete-->          capturing   (same turn stays open)
capturing   --speechStart-->                  capturing   (cancel pending unfinished timeout)
capturing   --unfinishedTimeout(4000ms)-->    finalizing  (safeguard)
capturing   --maxTurnMs(45000)-->             finalizing  (payload budget safeguard)
finalizing  --noSpeech && boardRevisionUnchanged--> idle (discard silently, 8.6)
finalizing  --else-->                         sending
muted       --> any capturing turn finalizes if speech was captured, else discards
```

The two safeguards (`unfinishedTimeout`, `maxTurnMs`) are additions to the requirements so a hesitant Student does not stall forever and so a turn always fits the 900 KiB budget.

**Barge-in during Tutor playback.** The microphone and VAD stay live during playback. See Playback Engine.

### Turn video capture and encoding (8.2, 8.5, 10.8, 21.5, 22.5)

`TurnVideoEncoder` is one interface with two implementations, selected by conditional import.

```dart
abstract interface class TurnVideoEncoder {
  Future<void> setup(EncoderTier tier);
  Future<void> appendVideoFrame(Uint8List rgba720x540);   // exactly 720*540*4 bytes
  Future<void> appendAudioFrame(Uint8List pcm16Mono16k);  // exactly 32000 bytes (1 s)
  Future<Uint8List> finish();                             // MP4 bytes
  Future<void> abort();
}
```

- **Native:** `flutter_quick_video_encoder` (H.264 + Opus muxed to MP4 through AVFoundation/MediaCodec). Output goes to a temp file, read at `finish`, then deleted.
- **Web:** WebCodecs `VideoEncoder` (H.264, hardware preferred) and `AudioEncoder` (Opus), muxed to MP4 with a vendored `mp4-muxer`, via `js_interop`. Every `VideoFrame`/`AudioData` is closed immediately after submission.
- **Fallback:** if neither is available, the capture feature reports `unsupported`. The Student keeps drawing and typing and the Tutor receives the turn as a transcript request (audio only, no video) through the same send path.

**Streaming.** Frames are encoded as they are produced: one video frame per second, interleaved with exactly one second of PCM. The last partial second is zero-padded to 32 000 bytes. At turn end one final frame is captured. No full-turn raw buffer exists.

**Spool for quality-ladder re-encode.** Each appended frame and PCM second is also written to a per-turn spool: PNG-compressed frames and raw PCM in the temp directory on native, and in an in-memory list of compressed frames on web (bounded by `maxTurnMs`). The spool is deleted when the turn completes or is abandoned.

**Quality ladder (10.8, 21.5).** The payload ceiling is 900 KiB (921 600 bytes), which leaves about 124 KiB of the 1 MiB document limit for field overhead.

| Tier | Frame size | Video bitrate | Audio bitrate |
|------|-----------|---------------|---------------|
| T0 | 720×540 | 200 kbps | 24 kbps |
| T1 | 720×540 | 80 kbps | 16 kbps |
| T2 | 480×360 | 40 kbps | 12 kbps |

The nominal ceiling for a 45 s turn at T2 is about 290 KB. If `finish()` at T0 produces more than 900 KiB, the turn is re-encoded from the spool at T1, then T2. If T2 still exceeds the ceiling, the turn is not sent and the Student sees a plain-language error and can speak again. The tier that succeeded is stored in the event metadata for diagnostics. Real size per tier must be measured on devices (see Open Items).

### Inference routing (14)

```mermaid
flowchart TD
  Req["Inference request (task, input size, user preference)"] --> Cloudonly{"task in<br/>{TutorTurn, Transcription, Summary}?"}
  Cloudonly -- yes --> Cloud["Cloud_Model via firebase_ai"]
  Cloudonly -- no --> Pref{"preference ==<br/>on_device_with_cloud_fallback?"}
  Pref -- no --> Cloud
  Pref -- yes --> Cap{"bridge.availability == ready<br/>and input <= bridge.maxInput?"}
  Cap -- no --> Cloud
  Cap -- yes --> Dev["On_Device_Model via HybridBridge"]
  Dev -- "error or timeout" --> Cloud
```

`InferenceRouter.route(task, inputEstimate, preference, bridgeStatus) -> Route` is a pure function. `InferenceRouter.run(...)` executes the route and returns `InferenceResult { text, producedBy: onDevice | cloud }`, which the Companion tools display (15.11). Cloud calls pass the daily quota check and the offline check first.

**HybridBridge (14.7, 14.8).** The `firebase_ai` Dart package has no hybrid inference, so the bridge exposes the native and web SDK capability through one typed Dart interface.

```dart
abstract interface class HybridBridge {
  Future<OnDeviceStatus> status();                         // unsupported | downloadable | downloading(progress) | ready | failed(reason)
  Stream<OnDeviceStatus> statusStream();
  Future<void> requestDownload();
  Future<int> maxInputTokens();
  Future<String> generate(OnDevicePrompt prompt, {Duration timeout});   // text in, text out
  Stream<String> generateStream(OnDevicePrompt prompt);
}
```

- **Android / iOS / macOS:** `MethodChannel('dev.berete.dwino/hybrid')` plus `EventChannel('dev.berete.dwino/hybrid/status')`. The Kotlin and Swift handlers wrap the Firebase AI Logic native SDK hybrid mode (prefer on-device, with the on-device model status and download callbacks), run work off the platform main thread, and map every native error to a typed `HybridError { code, retryable }`. No prompt text is logged.
- **Web:** `js_interop` bindings in `hybrid_web.dart` call the Firebase JS SDK hybrid mode. Browser on-device availability is probed once.
- **Fallback:** `HybridBridgeStub` returns `unsupported`. The router then selects the cloud route with no user action (14.5).
- Messages crossing the channel are plain maps validated by `OnDeviceStatus.fromMap`. Unknown shapes become `failed`.

The prompt contract for Companion tools is plain text and a JSON response schema string, so both routes share the same prompt builders and parsers.

### Tutor request assembly (5.6, 9, 10, 11)

`ContextBuilder` is a pure function from stored data to a `TutorRequest`. Firebase AI Logic is called statelessly with the full content list on every turn; no server-side conversation chain exists.

```
system instruction = versioned prompt (pedagogy, board contract, turn judgement, interruption rules, safety)
                   + locale instruction (19.10)
                   + Student_Memory
                   + Session_Observations of the last 3 sessions (newest first, dated)
                   + this session's Session_Observation
                   + applicable Teacher_Guidance (assignment-linked and active Link guidance)
history            = ordered prior turns:
                       student turn -> video part (if among newest 7) else transcript text or placeholder
                       tutor reply  -> text + function call parts, each paired with its function response
current            = newest Turn_Video + uploaded files + optional interruptionContext
tools              = function declarations (below)
```

**Video window (10.1–10.4).** Let `V` be the Student_Turns in order. The newest 7 are sent as `inlineData` video/mp4. Every older turn is sent as its persisted transcript. If a transcript is not ready, the builder waits up to 10 s (injectable clock) and then sends the placeholder `[Earlier student turn — transcript unavailable]`. The 7-video cap stays under the 10-video request limit.

**Transcribe-ahead (10.2).** When a turn is sent and the count exceeds 7, the turn about to fall out of the window (the oldest of the 7) is transcribed in the background by a separate, tool-less, single-video Cloud_Model request, in parallel with the Tutor reply. `TranscriptionScheduler` guarantees each turn is requested at most once: the status (`none|pending|done|failed`) is written to the metadata event before the request and the transcript after. A failure marks `failed`, logs a code only, never fails the Tutor turn, and is retried on the next send. On resume the scheduler backfills missing transcripts oldest-first, one at a time. The prompt requests a verbatim, self-contained record (speech, resolved references with board coordinates, board changes, intent) inside one fenced block, and the parser extracts that block.

**Caching note.** The history prefix is stable between turns except where a video becomes a transcript. Implicit prompt caching applies to the stable prefix; the design does not rely on it for correctness.

**Tool schema (one file, `tools.dart`).**

| Tool | Parameters | Effect |
|------|-----------|--------|
| `write_text` | `element_id, x, y, text, size?, color?, accompanying_speech?` | text element |
| `write_math` | `element_id, x, y, latex, size?, accompanying_speech?` | LaTeX element |
| `draw_svg` | `element_id, x, y, width, height, svg, accompanying_speech?` | SVG element |
| `plot_function` | `element_id, x, y, width, height, expression, x_min, x_max, y_min?, y_max?, color?, accompanying_speech?` | on-device plot |
| `mark_landmarks` | `element_id, landmarks[] (names), color?, accompanying_speech?` | computed markers |
| `edit_element` | `element_id` + geometry and/or replacement content | in-place edit of own element |
| `remove_element` | `element_id` | removal of own element |
| `point_at` | `x,y` or `element_id`, `label?`, `accompanying_speech?` | transient pointer |
| `focus_viewport` | `center` or `rect`, `zoom?`, `element_id?` | camera only |
| `update_session_observation` | `edits[{old_text,new_text}]` | `applyEdits` on observation |
| `update_memory` | `edits[{old_text,new_text}]` | `applyEdits` on Student_Memory |
| `search_session_observations` | `query?, from?, to?` | local search; one follow-up request per turn |
| `resume_explanation` | none | re-enter suspended queue |

There is no erase/clear tool. Ignoring a turn is the exact reply text `<[IGNORE_TURN]>`, which costs only those characters.

**Reply parsing (`ReplyParser`).** (1) Text equal to the sentinel after trimming and no calls → `Ignore`. (2) Sentinel inside a larger reply, or sentinel plus calls → `Invalid` (nothing spoken or drawn, error code logged). (3) Otherwise an ordered `List<ReplyItem>` of text and calls. Arguments decode into typed action classes at this boundary; a decode failure drops only that item (9.7).

**Observation and memory edits (11).** `applyEdits(text, edits)` requires each `old_text` to match exactly once (exact first, then whitespace-normalised), rejects overlapping edits, and treats empty `old_text` on blank text as "set". After applying, `clampObservation` limits to two paragraphs and 1 200 characters. `clampMemory` limits to 2 000 characters; an update that would exceed it is rejected back to the model as a function response asking for a shorter revision. Both are pure.

**Observation search (10.6).** `search_session_observations` queries the Retrieval_Index with the text query, then filters by date range from entry metadata (over-fetching top-K if the index lacks metadata filters). Date-only queries scan the sessions list by `updatedAt` range. Results are sent in one follow-up request with text only.

### Playback engine (9, 17)

Input is an ordered `List<ReplyItem>`. Execution is a strict queue.

```
for each item:
  if suspended: stop
  text item:    speak(chunks)
  action item:  camera.frame(rect) unless student took camera
                start animation (300–600 ms)
                speak(accompanying_speech) concurrently with animation
                await speechDone && animationDone
```

- **Applied-op logging.** Each action that is applied emits its `BoardOp` and a `speech` record `{text, startMs, durationMs}` into the session journal, so Replay shows the same timeline.
- **Suspend (9.10).** Triggers: VAD speech start during playback, student pen input, stop control. Within 200 ms: stop audio output, freeze animation and camera, remove transient pointers. Completed actions remain. A `SuspendedPlayback {remaining, interruptedIndex, interruptedChunk, completedActions}` snapshot is stored (one at a time).
- **False trigger (9.11).** If the trigger was voice, the captured segment is under 300 ms of sustained speech and no drawing occurred, playback resumes from the start of the interrupted chunk. Nothing is sent to the model.
- **Real interruption.** The captured audio and board become a normal Student_Turn with `interruptionContext {interruptedActionIndex, interruptedSpeechChunk, completedActions[], suspendedStepsRemaining}`. A reply that contains `resume_explanation` re-enters the queue after the reply's own items; an `<[IGNORE_TURN]>` reply resumes from the interrupted chunk; any other reply discards the suspended queue. Stop with no speech discards it and clears captions.
- **Echo control.** Three layers: OS audio session mode, `record` echo cancellation, and the 300 ms sustained-speech threshold.

**Speech output (17).**

- `SpeechChunker.split(text)`: split after `.`, `!`, `?` that are followed by whitespace or end of text; trim; drop empties; no terminator → one chunk.
- `SpeechPipeline` has depth-1 prefetch: chunk n+1 is synthesised while chunk n plays; chunks never overlap; the caption shows exactly the chunk now playing (set at playback start, cleared at completion or interrupt).
- If synthesis of a chunk fails, the chunk is shown as a caption for a duration proportional to its length (about 60 ms per character, minimum 1.2 s) and the pipeline continues (17.7).
- Engine order: Local_TTS (Phonon via `mediapipe_audio`) when available and enabled, otherwise Cloud_TTS_Model through `CloudSpeech` (14.10). `CloudSpeech` requests audio output, wraps returned PCM in an in-memory WAV header and plays it with the same player. The Cloud_TTS adapter is isolated in one file because its Dart SDK surface must be verified.
- Playback uses a single output player instance; WAV bytes are built in memory.

### Model provisioning (16)

`ModelProvisioner` downloads the Model_Pack from the two Hugging Face URLs (build-time `--dart-define` overrides, 16.6): `smart-turn-v3.2-int8.onnx` and `silero_vad.onnx`, plus any Local_TTS assets the `mediapipe_audio` package needs.

- State per file: `missing → downloading(bytes,total) → verifying → ready | corrupt`.
- **Resume (16.3).** Downloads write to `<name>.part` with `Range: bytes=N-` when a partial file exists and the server answers `206`. A `200` response restarts from zero.
- **Verify (16.4, 16.5).** SHA-256 is computed over the finished file in a streaming loop (no whole-file buffer) and compared with the constant in `core/model_manifest.dart`. Mismatch deletes the file and offers retry.
- **Metered networks (16.9).** On mobile with a metered connection (`connectivity_plus`), a confirmation dialog precedes the download. Web has no metered signal and proceeds after the Student taps the setup prompt.
- **Storage (16.8).** Native: `<applicationSupport>/models/` with a manifest written last. Web: Origin Private File System, with Cache Storage as fallback. The `ModelStore` interface hides both.
- **Degraded mode (16.7).** Without the Model_Pack the board is fully usable and the voice controls show the setup prompt.

### Retrieval_Index and sync (6.5, 10.6, 18)

```dart
abstract interface class RetrievalIndex {
  Future<void> upsert(IndexEntry e);             // id, ownerId, kind, text chunks, date, updatedAt
  Future<void> remove(String id);
  Future<void> removeByOwner(String ownerId);
  Future<List<SearchHit>> query(String text, {int k = 10, DateRange? range, Set<String>? ownerIds});
  Future<int?> checkpoint(String key);
  Future<void> setCheckpoint(String key, int updatedAtMicros);
  Future<void> destroy();                         // on sign-out
}
```

- **Implementation.** `MediaPipeRetrievalIndex` wraps `mediapipe_retrieval`. Checkpoints and the schema/embedding-model version are stored as reserved metadata entries inside the same index, which satisfies "no local database other than the Retrieval_Index" (12.7). Embedding calls run off the UI thread through the plugin and are batched at most 16 chunks at a time.
- **Fallback.** Where `mediapipe_retrieval` is unavailable (for example some web builds), `LexicalIndex` provides an in-memory BM25-style index built from the same sync. It is not persisted, so the sync rebuilds it each run. Search quality is lexical rather than semantic and the UI shows the same result list.
- **Chunking (18.12).** `IndexChunker` takes only text fields (observation, summary text, guidance text, assignment text, companion results) and splits them into chunks of at most 800 characters on paragraph then sentence boundaries. Turn_Video bytes never enter the index.
- **Scope (18.1, 18.2).** Student: own observations, summaries, guidance (when linked), assignments, companion results. Teacher: own guidance and assignments plus linked Students' observations and summaries.
- **Incremental sync (18.3–18.9).** Per `(collection, ownerId)` key:

```
loop:
  cp   = index.checkpoint(key) ?? 0
  page = query(collection).where(updatedAt > cp).orderBy(updatedAt).limit(<=100)
  for doc in page: index.upsert(doc)      // re-embed only this doc
  index.setCheckpoint(key, max(updatedAt in page))   // only after the whole page is upserted
  stop when page.size < limit
on failure: keep checkpoint, serve existing index, retry with backoff (1s·2^k, jittered, cap 5 min)
```

  After the first sync completes, snapshot listeners attach with `updatedAt > checkpoint` and only while the app is in the foreground. The Teacher's per-Student keys are created from the active Link list.
- **Deletes and revocation (18.5).** Deletions write a `tombstones` document (`users/{owner}/tombstones/{id}`: `{collection, docId, updatedAt, purgeAt}` with a Firestore TTL on `purgeAt` of 30 days). Sync reads tombstones after their own checkpoint and calls `remove`. When a Link disappears from the link listener, `removeByOwner(studentId)` runs immediately.
- **Version change (18.10).** A stored `schemaVersion + embeddingModelVersion` that differs from the build constants destroys and rebuilds the index from Firestore.
- **Sign-out (18.11).** `destroy()` deletes the index and checkpoints.

### Companion tools (15)

`CompanionController` builds prompts, calls `InferenceRouter.run`, parses a JSON result and stores a `companionResults` document. All four tools share the router, so on-device-first and cloud fallback apply uniformly.

**True_False_Game state machine (pure Dart):**

```
Round kinds: TutorAsks | StudentAsks
TutorAsks:    question shown → student answers → model scores {correct: bool} → delta
StudentAsks:  student question → app picks truth = Random.nextBool() → writes round {truth} BEFORE calling the model
              → model answers consistent with `truth` → answer shown → student judges {true|false, reason?, actualAnswer?}
              → model validates reason/answer {reasonValid: bool}
```

Scoring constants (`core/constants.dart`): `flagFalseCorrect = +10`, `flagFalseWithValidReasonAndAnswer = +15`, `confirmTrueCorrect = +5`, `wrongJudgement = −5`, `tutorAsksWrong = −5`, `tutorAsksCorrect = +5`. `score = max(0, score + delta)`.

The result document stores the producing model class and Companion results are limited to 20 KB text.

### Localisation (19)

All user-visible text is managed with the `slang` package (Slang) and its generator. Feature code never contains a user-visible string literal; it reads type-safe accessors such as `t.auth.signIn` or `t.session.turnCount(n: count)`.

**Folder layout and files**

```
app/
  slang.yaml                      # generator configuration
  lib/i18n/
    en.i18n.json                  # base locale (the Locale_Catalog contains only this file at release 1)
    strings.g.dart                # generated: Translations, AppLocale, LocaleSettings, TranslationProvider
  lib/core/i18n/
    locale_bootstrap.dart         # startup: LocaleSettings.useDeviceLocale()
    locale_providers.dart         # Riverpod providers around the generated API
    missing_translations.dart     # dev/staging reporting hook
```

The Locale_Catalog is the set of `lib/i18n/<locale>.i18n.json` files. Each locale is exactly one file, with `en` as the base locale (19.2, 19.3).

**Configuration (`slang.yaml`)**

```yaml
base_locale: en
fallback_strategy: base_locale      # a key missing in a non-base locale resolves to the English string (19.8)
input_directory: lib/i18n
input_file_pattern: .i18n.json
output_directory: lib/i18n
output_file_name: strings.g.dart
translate_var: t
flutter_integration: true           # generates TranslationProvider and context extension
string_interpolation: braces        # {name} parameters
pluralization:
  auto: cardinal                    # plural keys with one/other (and locale-specific) forms
```

`build_runner` is used with `slang_build_runner` so a single `dart run build_runner build` generates both the Riverpod code (24.2) and `strings.g.dart`. `dart run slang` remains available for fast regeneration. `strings.g.dart` is committed or generated in CI; CI regenerates and fails if the committed file differs.

**Translation file shape**

```json
{
  "auth": { "signIn": "Sign in" },
  "session": {
    "turnCount": { "one": "{n} turn", "other": "{n} turns" },
    "greeting": "Hello {name}"
  }
}
```

Plural groups use Slang plural keys and parameters use `{name}` placeholders, so plural and parameter rules come from the generator and not from feature code (19.7). Plural rules for a new language are Slang plural resolvers registered in the locale bootstrap when a language needs a non-default rule set.

**Runtime wiring**

```dart
Future<void> bootstrapLocale() async {
  LocaleSettings.useDeviceLocale();            // detects the device locale, picks the best match, else base locale `en` (19.5, 19.6)
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrapLocale();
  runApp(ProviderScope(child: TranslationProvider(child: const DwinoApp())));
}
```

- `TranslationProvider` wraps the app so widgets rebuild when the locale changes. `MaterialApp` receives `locale: TranslationProvider.of(context).flutterLocale`, `supportedLocales: AppLocaleUtils.supportedLocales` and `localizationsDelegates: GlobalMaterialLocalizations.delegates`.
- Widgets read `t.<path>` (from `Translations.of(context)` or the global `t`), never raw strings.
- Riverpod integration in `locale_providers.dart`:

```dart
@riverpod
Stream<AppLocale> currentLocale(Ref ref) => LocaleSettings.getLocaleStream();

@riverpod
Translations translations(Ref ref) {            // for controllers that have no BuildContext
  final locale = ref.watch(currentLocaleProvider).valueOrNull ?? LocaleSettings.currentLocale;
  return locale.translationsSync;
}
```

  Controllers that need localized messages (for example `AppError` to text) receive `Translations` from this provider instead of reading a global, so tests can override it with `AppLocale.en.build()`.
- `AppLocaleUtils.findDeviceLocale()` returns the best match by language and script and falls back to the base locale. No setting overrides it in release 1; the Student's device language decides the locale.

**Tutor locale (19.10).** `ContextBuilder` receives `LocaleSettings.currentLocale.languageTag` (for example `en`, `fr`) from `currentLocaleProvider` and writes it into the system instruction as "Speak and write in the language <tag>". Local_TTS and Cloud_TTS_Model requests carry the same tag.

**Adding a locale (19.4).** (1) Copy `en.i18n.json` to `lib/i18n/<locale>.i18n.json` and translate it, (2) run `dart run slang` or `build_runner`. The generator adds the locale to `AppLocale`, `AppLocaleUtils.supportedLocales` and `strings.g.dart`, which is the single registration entry. Platform locale declarations are updated once per platform (Android `resConfigs`, iOS and macOS `CFBundleLocalizations`, web `lang`). No feature code changes.

**Missing translations (19.8, 19.9).** Slang is run in two modes:

- `dart run slang analyze` (the Slang missing-translation check) lists keys that a non-base locale lacks and keys that it has but the base locale does not. CI runs it for the dev and staging flavors and fails on unused or missing keys in any locale that is marked as complete. Missing keys are written to `translations.missing.json` for translators.
- At runtime, `fallback_strategy: base_locale` shows the English string for the key. In dev and staging, `missing_translations.dart` also writes a log entry (event code `i18n_missing_key`, key path only, no user content) for every key that resolved through the fallback, found by comparing the key set of the selected locale with the base locale at startup. In production the fallback is silent.

The Slang tooling also supports `dart run slang normalize` so translator files keep the base-locale key order.

**Static check.** A CI test fails when a widget under `features/**` contains a string literal passed to `Text`, `Semantics.label`, `Tooltip`, `SnackBar` or a dialog (an allow-list covers non-visible strings such as asset paths).

### Quota and cost control (22)

- `QuotaGuard.beforeCloudRequest()` reads `config/quota` (cached, refreshed hourly) and `users/{uid}/usage/{yyyyMMdd UTC}`. It denies when `count >= dailyCap` and returns the next UTC midnight as the reset time (22.4). It reports `nearLimit` when remaining ≤ 10% of the cap (22.3). Increments use `FieldValue.increment(1)` and succeed offline (queued).
- Counted requests: Tutor turns, transcription, summaries, cloud Companion runs, follow-up search requests. Cloud TTS is counted at one per 10 chunks.
- Whiteboard, Replay, review and Local_TTS never consult the guard.
- Listeners attach only while a screen is visible (`ref.onDispose` cancels them, 22.2). Lists page at 25 (hard max 50).
- Heavy event documents are fetched only on demand: Replay near the playhead, turn history playback, or building a request.

### Resilience and error handling (21)

`AppError` taxonomy: `AuthError(category)`, `NetworkUnavailable`, `RateLimited`, `Timeout`, `ServerError`, `QuotaExceeded(resetAt)`, `PayloadTooLarge`, `UnsupportedPlatformFeature(name)`, `ModelUnavailable`, `ValidationError`, `Unknown`. Each maps to a catalog key; messages never include user content.

- **Retry (21.6).** `Backoff.fullJitter(attempt) = random(0, min(cap, base · 2^attempt))` with `base = 1 s`, `cap = 8 s`, at most 3 attempts for rate-limit responses.
- **Tutor request failure (21.4).** Timeout, rate limit after retries, or server error leaves the board unchanged, shows a non-destructive banner and a one-tap Retry turn. Retry re-sends the stored turn without re-recording; the turn's events are already written.
- **Offline (21.2, 21.3).** `ConnectivityState` combines `connectivity_plus` with Firestore snapshot metadata (`isFromCache`, `hasPendingWrites`). Offline: the Student views cached sessions, draws, and writes queue; Tutor and cloud Companion controls are disabled with an offline banner and retry.
- **Ordering rule.** A student turn is persisted (metadata + heavy event) when it is finalised and before the request is sent. A Tutor reply is persisted before playback begins. Killing the app at any moment loses nothing that was already persisted (21.7). On relaunch, a persisted turn without a reply shows a Retry turn action.
- **Crash reporting (21.8).** Crashlytics on Android and iOS receives errors through `ErrorScrubber`, which keeps error type and stack and drops messages and custom keys that could contain content.
- **Lifecycle.** On `paused`/`inactive`, the board journal flushes, the microphone stops, and playback suspends.

### Security and privacy (20)

- **Rules and App Check.** `firestore.rules` below. App Check is activated before any Firebase call: Play Integrity on Android, App Attest with DeviceCheck fallback on iOS and macOS, reCAPTCHA Enterprise on web, debug provider in dev only. Firebase AI Logic uses limited-use App Check tokens.
- **No secrets in source.** Firebase options per flavor are non-secret client identifiers. Anything secret stays out of the repo.
- **Redacting logger (20.11).** `AppLog` accepts a fixed set of event codes and numeric fields. There is no API that takes free text from user content. A test greps the codebase for `print(` and `debugPrint(` outside `core/log.dart`.
- **Age gate (20.10).** Sign-up asks for birth year. If the Student is younger than `AppConfig.minAgeForLinking`, `linkEligible` stays false until a parental consent confirmation sets `parentalConsentAt` and `linkEligible = true`. Link creation rules require `linkEligible == true`. Because this is client-attested, it is a policy control, not a verified identity control.
- **Link visibility disclosure (6.6).** The consent screen states that the Teacher can review the Student's sessions.
- **Teacher file access.** Teachers can read session metadata, observations, summaries and events (including heavy events for Replay) of linked Students only.
- **Account deletion (1.5).** `AccountDeletionService` is resumable and idempotent: sets `users/{uid}.deletionPending`, re-authenticates, deletes owned data in paged batches of 400, then deletes the Auth user. Student scope: sessions + events, summaries, memory, usage, companion results, tombstones, links, assignment statuses. Teacher scope: invites, groups + members, guidance + attachments, assignments + statuses, links. Cross-owner data (a Teacher's assignment status docs for that Student) is deleted by the Student under the status delete rule.

## Data Models

### Firestore collections

| Path | Owner | Key fields |
|------|-------|-----------|
| `users/{uid}` | self | `role` (`student`\|`teacher`, immutable), `displayName`, `birthYear`, `linkEligible`, `parentalConsentAt?`, `settings{inferencePreference, captionsDefault, localTtsEnabled, reducedMotion?}`, `deletionPending?`, `createdAt`, `updatedAt` |
| `users/{uid}/private/memory` | Student | `text` (≤2000 chars), `updatedAt` |
| `users/{uid}/usage/{yyyyMMdd}` | self | `count`, `updatedAt` |
| `users/{uid}/companionResults/{id}` | Student | `tool`, `inputPreview`, `output`, `producedBy`, `score?`, `createdAt`, `updatedAt` |
| `users/{uid}/tombstones/{id}` | self | `collection`, `docId`, `updatedAt`, `purgeAt` (TTL) |
| `config/quota` | read-only | `dailyCap`, `warnFraction` |
| `sessions/{sid}` | Student | `ownerId`, `title`, `createdAt`, `updatedAt`, `model{name, ttsName, params}` (immutable), `assignmentId?`, `teacherId?`, `observation`, `hasSummary`, `thumbnail` (bytes ≤ 30 KiB), `lastSeq`, `checkpointSeq`, `schemaVersion` |
| `sessions/{sid}/events/{eid}` | Student | see below |
| `sessionSummaries/{sid}` | Student or linked Teacher (create once) | `ownerId`, `text`, `highlights[]`, `generatedAt`, `generatedBy`, `updatedAt` |
| `links/{teacherId}_{studentId}` | Student creates; either deletes | `teacherId`, `studentId`, `teacherName`, `studentName`, `inviteId`, `createdAt` |
| `invites/{code}` | Teacher | `teacherId`, `teacherName`, `createdAt`, `expiresAt?`, `maxRedemptions?`, `redemptionCount`, `revoked` |
| `groups/{gid}` | Teacher | `teacherId`, `name`, `updatedAt` |
| `groups/{gid}/members/{studentId}` | Teacher; Student may delete own | `teacherId`, `studentId`, `addedAt` |
| `guidance/{gid}` | Teacher | `teacherId`, `title`, `instruction`, `exercises[]`, `programs[]`, `attachmentCount`, `updatedAt` |
| `guidance/{gid}/attachments/{aid}` | Teacher | `teacherId`, `name`, `mime`, `bytes` (≤ 900 KiB), `updatedAt` |
| `assignments/{aid}` | Teacher | `teacherId`, `target{type, studentId?, groupId?}`, `instruction`, `exercises[]`, `guidanceId?`, `dueAt?`, `rev`, `createdAt`, `updatedAt` |
| `assignments/{aid}/statuses/{studentId}` | Teacher creates; Student updates status | `assignmentId`, `teacherId`, `studentId`, `title`, `dueAt?`, `rev`, `seenRev`, `status` (`open\|started\|done`), `sessionId?`, `updatedAt` |

Group and "all students" targets are resolved at creation into one `statuses` document per Student, written in batches of at most 400. The Student's assignment list is a collection-group query on `statuses` filtered by `studentId`.

### Session_Event documents (12)

The ID is the zero-padded sequence number so it is deterministic and sorts lexicographically as it does numerically: metadata `"{seq:010d}"`, heavy parts `"{seq:010d}-{part:02d}"`.

```
common:  ownerId, seq, t (ms since session start), createdAt (server timestamp), kind, heavy (bool), schema
meta (heavy=false) kinds:
  student_turn   { durationMs, tier, videoParts, hasSpeech, boardRevision, transcript?, transcriptStatus,
                   uploads[{name, mime, sizeBytes}], interruptionContext? }
  tutor_reply    { items[ {type:'text'|'call', ...typed payload} ], responseKind, model, latencyMs }
  speech         { text, startMs, durationMs, actionIndex? }
  board_ops      { ops[...], fromRevision, toRevision }
  observation    { before?, after }                 // debug-sized, optional
  system         { code }                           // retry/ignore/stop markers
heavy (heavy=true) kinds:
  turn_video       { part, parts, video: Bytes }    // ≤ 900 KiB
  board_checkpoint { part, parts, data: Bytes }     // zlib JSON, split to ≤ 900 KiB parts
```

- A Student_Turn writes one metadata event and one `turn_video` event with the same `seq`, in one batch.
- `lastSeq` on the session is advanced in the same batch (one writer assumption). A create collision (another device) causes a re-read of `lastSeq` and a retry with the next number.
- Retrying an identical write is safe: events are create-only, an identical rewrite is permitted by the rules, and Firestore `set` with the same data is idempotent.
- `transcript` and `transcriptStatus` are the only mutable metadata fields.
- Splitting: `BlobSplitter.split(bytes, 900 KiB)` returns ordered parts; `join(parts)` reassembles. Every part is below 1 MiB with overhead.

### Board snapshot

```
{ v: 1, revision, elements: [ ...typed element JSON... ], registry: { id -> {type, rect, turn} },
  viewport: [a,b,c,d,tx,ty], undoDepth }       // undo/redo stacks are not persisted
```

Element JSON uses compact keys and a stroke point encoding of quantised `int16` deltas (1/8 board unit) base64'd inside the compressed payload, which keeps a dense drawing well under the part size.

### Firestore settings (21.1)

```dart
FirebaseFirestore.instance.settings = Settings(
  persistenceEnabled: true,                       // native
  cacheSizeBytes: 104857600,                      // 100 MB LRU
);
// web:
Settings(webExperimentalForceLongPolling: false,
         persistenceEnabled: true /* multi-tab where supported */);
```

### Security_Rules (20)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn()   { return request.auth != null; }
    function me()         { return request.auth.uid; }
    function user(u)      { return get(/databases/$(database)/documents/users/$(u)).data; }
    function isTeacher()  { return signedIn() && user(me()).role == 'teacher'; }
    function isStudent()  { return signedIn() && user(me()).role == 'student'; }
    function linked(t, s) { return exists(/databases/$(database)/documents/links/$(t + '_' + s)); }
    function sameKeys(a, b, keys) { return a.diff(b).affectedKeys().hasOnly(keys); }
    function str(v, n)    { return v is string && v.size() <= n; }

    match /users/{uid} {
      allow read: if signedIn() && me() == uid;
      allow create: if signedIn() && me() == uid
        && request.resource.data.role in ['student','teacher']
        && str(request.resource.data.displayName, 80)
        && request.resource.data.keys().hasOnly(['role','displayName','birthYear','linkEligible',
             'parentalConsentAt','settings','deletionPending','createdAt','updatedAt']);
      allow update: if signedIn() && me() == uid
        && request.resource.data.role == resource.data.role           // 20.6
        && request.resource.data.createdAt == resource.data.createdAt;
      allow delete: if signedIn() && me() == uid;

      match /private/{doc} {
        allow read, write: if signedIn() && me() == uid
          && (request.method == 'delete' || str(request.resource.data.text, 2000));
      }
      match /usage/{day} {
        allow read: if signedIn() && me() == uid;
        allow create, update: if signedIn() && me() == uid
          && request.resource.data.count is int
          && request.resource.data.count <= get(/databases/$(database)/documents/config/quota).data.dailyCap
          && (!exists(/databases/$(database)/documents/users/$(uid)/usage/$(day))
              || request.resource.data.count <= resource.data.count + 1);
      }
      match /companionResults/{id} {
        allow read, write: if signedIn() && me() == uid
          && (request.method == 'delete' || str(request.resource.data.output, 20000));
      }
      match /tombstones/{id} {
        allow create, delete: if signedIn() && me() == uid;
        allow read: if signedIn() && (me() == uid || linked(me(), uid));
      }
    }

    match /config/{doc} { allow read: if signedIn(); allow write: if false; }

    match /sessions/{sid} {
      allow read: if signedIn() && (resource.data.ownerId == me() || linked(me(), resource.data.ownerId));
      allow create: if isStudent() && request.resource.data.ownerId == me()
        && str(request.resource.data.title, 120) && str(request.resource.data.observation, 1200)
        && request.resource.data.thumbnail.size() <= 30720;
      allow update: if signedIn() && resource.data.ownerId == me()
        && request.resource.data.ownerId == resource.data.ownerId
        && request.resource.data.model == resource.data.model            // 9.16
        && request.resource.data.createdAt == resource.data.createdAt
        && request.resource.data.assignmentId == resource.data.assignmentId
        && request.resource.data.teacherId == resource.data.teacherId
        && str(request.resource.data.observation, 1200);
      allow delete: if signedIn() && resource.data.ownerId == me();

      match /events/{eid} {
        allow read: if signedIn() && (resource.data.ownerId == me() || linked(me(), resource.data.ownerId));
        allow create: if signedIn() && request.resource.data.ownerId == me()
          && get(/databases/$(database)/documents/sessions/$(sid)).data.ownerId == me()
          && request.resource.data.seq is int && request.resource.data.heavy is bool
          && (request.resource.data.heavy == false
              || (request.resource.data.keys().hasAny(['video','data'])
                  && (!('video' in request.resource.data) || request.resource.data.video.size() <= 921600)
                  && (!('data' in request.resource.data) || request.resource.data.data.size() <= 921600)));
        // immutable; identical rewrite for idempotent retry, transcript fields mutable
        allow update: if signedIn() && resource.data.ownerId == me()
          && sameKeys(request.resource.data, resource.data, ['transcript','transcriptStatus']);
        allow delete: if signedIn() && resource.data.ownerId == me();
      }
    }

    match /sessionSummaries/{sid} {
      allow read: if signedIn() && (resource.data.ownerId == me() || linked(me(), resource.data.ownerId));
      allow create: if signedIn() && str(request.resource.data.text, 6000)
        && (request.resource.data.ownerId == me() || linked(me(), request.resource.data.ownerId))
        && get(/databases/$(database)/documents/sessions/$(sid)).data.ownerId == request.resource.data.ownerId;
      allow delete: if signedIn() && resource.data.ownerId == me();
    }

    match /invites/{code} {
      allow get: if signedIn();
      allow list: if isTeacher() && resource.data.teacherId == me();
      allow create: if isTeacher() && request.resource.data.teacherId == me()
        && request.resource.data.redemptionCount == 0 && request.resource.data.revoked == false;
      allow update: if signedIn() && (
        (resource.data.teacherId == me() && sameKeys(request.resource.data, resource.data, ['revoked','expiresAt','maxRedemptions']))
        || (isStudent() && sameKeys(request.resource.data, resource.data, ['redemptionCount'])
            && request.resource.data.redemptionCount == resource.data.redemptionCount + 1
            && resource.data.revoked == false
            && (resource.data.expiresAt == null || request.time < resource.data.expiresAt)
            && (resource.data.maxRedemptions == null
                || request.resource.data.redemptionCount <= resource.data.maxRedemptions)));
      allow delete: if signedIn() && resource.data.teacherId == me();
    }

    match /links/{id} {
      allow read: if signedIn() && (resource.data.studentId == me() || resource.data.teacherId == me());
      allow create: if isStudent() && request.resource.data.studentId == me()
        && id == request.resource.data.teacherId + '_' + me()
        && user(me()).linkEligible == true
        && getAfter(/databases/$(database)/documents/invites/$(request.resource.data.inviteId)).data.teacherId
             == request.resource.data.teacherId
        && getAfter(/databases/$(database)/documents/invites/$(request.resource.data.inviteId)).data.redemptionCount
             == get(/databases/$(database)/documents/invites/$(request.resource.data.inviteId)).data.redemptionCount + 1;
      allow delete: if signedIn() && (resource.data.studentId == me() || resource.data.teacherId == me());
    }

    match /groups/{gid} {
      allow read: if signedIn() && resource.data.teacherId == me();
      allow create: if isTeacher() && request.resource.data.teacherId == me();
      allow update, delete: if signedIn() && resource.data.teacherId == me();
      match /members/{sid} {
        allow read: if signedIn() && (resource.data.teacherId == me() || resource.data.studentId == me());
        allow create: if isTeacher() && request.resource.data.teacherId == me()
          && request.resource.data.studentId == sid && linked(me(), sid);          // 4.2
        allow delete: if signedIn() && (resource.data.teacherId == me() || resource.data.studentId == me());
      }
    }

    match /guidance/{gid} {
      allow read: if signedIn() && (resource.data.teacherId == me() || linked(resource.data.teacherId, me()));
      allow create: if isTeacher() && request.resource.data.teacherId == me();
      allow update, delete: if signedIn() && resource.data.teacherId == me();
      match /attachments/{aid} {
        allow read: if signedIn() && (resource.data.teacherId == me() || linked(resource.data.teacherId, me()));
        allow create: if isTeacher() && request.resource.data.teacherId == me()
          && request.resource.data.bytes.size() <= 921600;
        allow update, delete: if signedIn() && resource.data.teacherId == me();
      }
    }

    match /assignments/{aid} {
      allow read: if signedIn() && (resource.data.teacherId == me()
        || exists(/databases/$(database)/documents/assignments/$(aid)/statuses/$(me())));
      allow create: if isTeacher() && request.resource.data.teacherId == me();
      allow update, delete: if signedIn() && resource.data.teacherId == me();
      match /statuses/{sid} {
        allow read: if signedIn() && (resource.data.teacherId == me() || resource.data.studentId == me());
        allow create: if isTeacher() && request.resource.data.teacherId == me()
          && linked(me(), request.resource.data.studentId);
        allow update: if signedIn() && (resource.data.teacherId == me()
          || (resource.data.studentId == me()
              && sameKeys(request.resource.data, resource.data, ['status','sessionId','seenRev','updatedAt'])));
        allow delete: if signedIn() && (resource.data.teacherId == me() || resource.data.studentId == me());
      }
    }
    match /{path=**}/statuses/{sid} {
      allow read: if signedIn() && resource.data.studentId == me();      // collection-group list for the Student
    }
  }
}
```

Notes on the rules:
- Teachers have no `write` match on `sessions`, `events`, `memory` or `companionResults`, so all Teacher writes there are denied (6.3, 20.3). `private/memory` has no Teacher read path (11.6).
- Link deletion by either party removes the `links` document, which is the only thing that grants Teacher read access, so access stops at that moment (3.7, 3.8).
- Rule `get`/`exists` calls are billed reads. Event writes are batched, and the session lookup is cached per request, so the cost is one extra read per batch commit. Event reads use the denormalised `ownerId` and cost none.
- The usage counter rule bounds client-side cap evasion but cannot stop a modified client from skipping the guard. Firebase AI Logic quotas and App Check are the backstop (A4).
- The invite redemption rule and the link create rule use `getAfter` so the counter increment and the Link creation succeed or fail together in one transaction (3.4). Re-redeeming by the same Student fails because the Link document already exists.

### Invite redemption (3)

`InviteRepository.redeem` runs a Firestore transaction: read the invite, run the pure decision `RedemptionDecision.evaluate(invite, now)` (`ok | expired | revoked | exhausted`), then write the invite increment and the Link in the same transaction. Codes are 10 characters from a 32-character alphabet (about 50 bits) generated by `Random.secure()`, stored as the document ID. Redemption by link uses the URL `https://<host>/join/<code>`. A pending code is held in memory and in `shared_preferences` until sign-in or sign-up completes (3.10).

### Composite indexes (`firestore.indexes.json`)

```json
{
  "indexes": [
    { "collectionGroup": "sessions", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"ownerId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"DESCENDING"} ] },
    { "collectionGroup": "events", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"heavy","order":"ASCENDING"}, {"fieldPath":"seq","order":"ASCENDING"} ] },
    { "collectionGroup": "events", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"heavy","order":"ASCENDING"}, {"fieldPath":"seq","order":"DESCENDING"} ] },
    { "collectionGroup": "sessionSummaries", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"ownerId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"ASCENDING"} ] },
    { "collectionGroup": "statuses", "queryScope": "COLLECTION_GROUP",
      "fields": [ {"fieldPath":"studentId","order":"ASCENDING"}, {"fieldPath":"status","order":"ASCENDING"}, {"fieldPath":"dueAt","order":"ASCENDING"} ] },
    { "collectionGroup": "statuses", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"ASCENDING"} ] },
    { "collectionGroup": "assignments", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"DESCENDING"} ] },
    { "collectionGroup": "guidance", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"DESCENDING"} ] },
    { "collectionGroup": "groups", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"DESCENDING"} ] },
    { "collectionGroup": "invites", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"createdAt","order":"DESCENDING"} ] },
    { "collectionGroup": "links", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"teacherId","order":"ASCENDING"}, {"fieldPath":"createdAt","order":"DESCENDING"} ] },
    { "collectionGroup": "links", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"studentId","order":"ASCENDING"}, {"fieldPath":"createdAt","order":"DESCENDING"} ] },
    { "collectionGroup": "companionResults", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"tool","order":"ASCENDING"}, {"fieldPath":"updatedAt","order":"DESCENDING"} ] },
    { "collectionGroup": "tombstones", "queryScope": "COLLECTION",
      "fields": [ {"fieldPath":"updatedAt","order":"ASCENDING"} ] }
  ],
  "fieldOverrides": [
    { "collectionGroup": "tombstones", "fieldPath": "purgeAt", "ttl": true, "indexes": [] },
    { "collectionGroup": "events", "fieldPath": "video", "indexes": [] },
    { "collectionGroup": "events", "fieldPath": "data", "indexes": [] },
    { "collectionGroup": "sessions", "fieldPath": "thumbnail", "indexes": [] },
    { "collectionGroup": "attachments", "fieldPath": "bytes", "indexes": [] }
  ]
}
```

Byte fields are excluded from single-field indexes to cut write cost and index size. The emulator test suite runs every repository query once, so a missing index fails CI (12.8).

### Replay (13)

`ReplayController` builds a `ReplayTimeline` from metadata events only (`heavy == false`, paged at 50 ahead of the playhead).

- **Timeline.** Events carry `t`. `board_ops` events carry the ops; `speech` events carry caption text and duration; `student_turn` events carry duration and transcript.
- **State at time t.** `stateAt(t) = apply(ops with time ≤ t, starting from newest checkpoint with time ≤ t)`. The checkpoint is a heavy event loaded on demand; if absent or unreadable, replay starts from the empty board. For up to 500 events this is one checkpoint decode plus at most a few hundred op applications, which is within the 500 ms seek budget on a mid-range device; ops are applied on a `BoardState` that is not rendered until the final state is ready.
- **Playback.** A single `Ticker` advances the playhead at 0.5×, 1×, 1.5× or 2×. Pause, seek and speed are the only controls. No repository write method is reachable from the replay feature (it receives a read-only repository facade).
- **Memory window (13.5).** The controller keeps events in `[playhead − behindWindow, playhead + aheadWindow]` (defaults 100 behind, 150 ahead, configurable) and releases others. Checkpoints are cached by LRU of 3.
- **Missing events (13.8).** A failed page or heavy load produces a `PlaceholderEvent` at that seq and replay continues.
- **Summary (13.6, 13.7).** Replay shows `sessionSummaries/{sid}` and the session observation. If no summary exists and the viewer is the owner at session end, or a linked Teacher opening the session, `SummaryService.ensure(sid)` calls the Cloud_Model once with observation, transcripts and tutor text (no video) and uses `createOnce`; if the create fails because another client won the race, the existing document is read.
- **Audio.** Captions always show. Audio uses Local_TTS when available; Replay never calls Cloud_TTS. A Student_Turn's video plays on demand from a temp file (native) or object URL (web).

## Platform Matrix and Fallbacks

| Capability | Android / iOS / macOS | Web | Fallback |
|-----------|----------------------|-----|----------|
| ONNX (VAD, Turn_Detector) | `flutter_onnxruntime` native | `flutter_onnxruntime` web (onnxruntime-web, WASM) | none required; voice features show setup prompt |
| Turn video encoding | `flutter_quick_video_encoder` | WebCodecs + mp4-muxer | audio-only transcript turn |
| Hybrid inference | MethodChannel bridge | `js_interop` bridge | cloud route |
| Local_TTS | `mediapipe_audio` Phonon | if package supports web | Cloud_TTS_Model |
| Retrieval_Index | `mediapipe_retrieval` | if package supports web | in-memory lexical index |
| Model storage | app support directory | OPFS / Cache Storage | in-memory (re-download each run) |
| Firestore cache | default persistence | persistent cache (multi-tab where supported) | memory cache |
| Crashlytics | Android, iOS | not available | log-only |
| App Check | Play Integrity / App Attest / DeviceCheck | reCAPTCHA Enterprise | debug provider in dev |
| Orientation lock | Android, iOS | n/a | none |

Web serves with `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` when onnxruntime-web threading is enabled. Without isolation the models run single-threaded and still work.

## Accessibility (7.10, 23)

- Every control carries a `Semantics` label from the Slang translations (`t.<path>`). Each toolbar control has a keyboard and screen-reader alternative (menu action, shortcut, and an "Actions" list).
- Layouts use `MediaQuery.textScaler` up to 2.0 without fixed-height chrome; the board is exempt. Tests render main screens at 2.0 and assert no overflow.
- Theme colours are checked by a test against a 4.5:1 contrast ratio for text roles.
- Captions come from the same chunk stream as speech.
- `MediaQuery.disableAnimations` or the user setting switches camera and draw-in transitions to immediate updates.
- Touch targets are at least 48×48 through `MaterialTapTargetSize.padded` and explicit constraints on custom controls.
- Web and macOS get `FocusTraversalGroup`, visible focus rings and keyboard shortcuts for non-drawing controls (mute `M`, captions `C`, undo `Ctrl/Cmd+Z`).

## Error Handling

| Situation | Behaviour |
|-----------|-----------|
| Auth failure | Cause category message (invalid credentials, network, other provider, cancelled), retry |
| Invalid invite | Reason shown (expired, revoked, exhausted, not found) |
| Invalid Tutor action | Skipped, error code logged, remaining actions run |
| Reply with sentinel plus other content | Nothing spoken or drawn, code logged |
| Tutor request fails | Board untouched, banner, one-tap Retry turn |
| Rate limit | Backoff with jitter, up to 3 attempts |
| Daily quota reached | Reset time shown, board and review remain usable |
| Video over 900 KiB | Re-encode at lower tier, then fail with a message |
| Heavy event missing in Replay | Placeholder, playback continues |
| Model download interrupted | Resume from last byte, checksum verified |
| Retrieval sync failure | Keep checkpoint, serve old index, backoff retry |
| TTS chunk failure | Chunk shown as caption, next chunk plays |
| On-device model unavailable | Silent switch to cloud route |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Board coordinates stay in bounds

For any Tutor action, camera target or element rectangle with arbitrary (including out-of-range, negative and non-finite-rejected) coordinates, the applied element rectangle and camera target lie fully within the 1600×1200 board, and any in-bounds input is unchanged.

**Validates: Requirements 7.1, 9.8**

### Property 2: Eraser splits strokes without bridging

For any stroke and any eraser path and radius, every remaining run contains only original points in original order, no remaining point lies within the eraser radius of the eraser path, no remaining segment connects two points that were separated by an erased point, and every run has at least two points.

**Validates: Requirements 7.3**

### Property 3: Tutor operations only touch Tutor elements

For any board state and any sequence of Tutor tool calls, every Student stroke is identical before and after, calls that create an ID already in the registry or reference an unknown or Student ID are skipped, and the registry contains only Tutor-created IDs.

**Validates: Requirements 9.3, 9.6**

### Property 4: Invalid actions are isolated

For any ordered list of Tutor actions containing invalid items, the resulting board equals the board produced by applying only the valid items in the same order.

**Validates: Requirements 9.7**

### Property 5: Plots and landmarks are computed on the device and stay in bounds

For any parsable expression, range and rectangle, every sampled plot point is finite, lies inside the rectangle, and is derived only from the expression; for any requested landmark name set, computed markers lie within the rectangle, `roots` markers satisfy |f(x)| below tolerance, and names that do not apply are skipped.

**Validates: Requirements 9.4, 9.5**

### Property 6: Board snapshot round trip

For any valid board state (elements, registry, viewport), encoding to the checkpoint format, splitting, joining and decoding produces an equivalent board state.

**Validates: Requirements 2.4, 7.7**

### Property 7: Board autosave batching and durability

For any timeline of board operations, journal flushes are at least 5 seconds apart while operations arrive, and applying all flushed ops to the last checkpoint yields the final board state after a final flush.

**Validates: Requirements 7.7, 21.7**

### Property 8: Silero input framing is independent of chunking

For any PCM sample stream split into arbitrary chunk sizes, the rechunker produces exactly floor(n/512) windows with identical contents, and each model input is the previous 64 samples followed by the 512 new samples.

**Validates: Requirements 8.1, 8.12**

### Property 9: Smart Turn input preparation

For any audio of arbitrary length and sample rate, the prepared tensor has exactly 128 000 samples, equals the last min(length, 128 000) resampled samples placed at the end, and is zero-padded at the start.

**Validates: Requirements 8.11**

### Property 10: Turn state machine behaviour

For any sequence of VAD, detector, mute, timeout and board-change events, a turn starts only on speech start, the detector is consulted only after 1 second of trailing silence, an unfinished verdict keeps the same turn open, a finished verdict (or a safeguard timeout) finalises exactly once, a turn with no speech and no board change is discarded without sending, and at most one turn is active at a time.

**Validates: Requirements 8.2, 8.3, 8.4, 8.5, 8.6**

### Property 11: Frame downscale preserves aspect and respects the limit

For any board frame, the downscaled frame has a long side of at most 800 pixels and the 4:3 aspect ratio of the board.

**Validates: Requirements 22.5**

### Property 12: Encoder quality ladder meets the size ceiling

For any sequence of encoded sizes per tier, the sent payload is at most 900 KiB or the turn is not sent, tiers are tried in order T0, T1, T2 exactly once each, and a payload within the ceiling at an earlier tier is never re-encoded.

**Validates: Requirements 10.8, 21.5**

### Property 13: Video window and transcript substitution

For any history of Student_Turns with arbitrary transcript availability and arrival times, the built request contains at most 7 videos, those are exactly the newest 7 turns, every older turn appears as its transcript or the untranscribed placeholder (after at most 10 seconds of waiting), and order is preserved.

**Validates: Requirements 10.1, 10.3, 10.4**

### Property 14: Each older turn is transcribed at most once

For any sequence of sends, retries and resumes, the scheduler requests a transcript for a turn at most once while its status is `pending` or `done`, and a failed turn is retried only on a later send.

**Validates: Requirements 10.2**

### Property 15: Context includes required Tutor inputs

For any Student, session, Link state and assignment, the system instruction contains the Student_Memory, the observations of the last three sessions (newest first), the session's own observation, the locale, and the applicable Teacher_Guidance exactly when the session is linked to an Assignment or to a Teacher with an active Link.

**Validates: Requirements 5.6, 10.5, 11.4, 19.10**

### Property 16: Reply parsing and sentinel handling

For any model reply, the parser returns `Ignore` iff the trimmed text equals `<[IGNORE_TURN]>` with no tool calls, returns `Invalid` iff the sentinel appears with any other content, and otherwise returns the items in the original order with undecodable items removed.

**Validates: Requirements 9.1, 9.7, 9.12**

### Property 17: Playback executes in order and resumes correctly

For any list of reply items and any interruption point, the executed steps follow queue order with speech and animation of one action finishing before the next, interruption leaves completed actions unchanged, and a false-trigger resume replays the interrupted chunk followed by the remaining items exactly once.

**Validates: Requirements 9.2, 9.10, 9.11, 9.13**

### Property 18: Camera tracking pauses after manual control

For any reply and any time of a manual pan or zoom, no automatic camera movement occurs after that time within the same reply and automatic framing resumes in the next reply.

**Validates: Requirements 9.9**

### Property 19: Speech chunking preserves text

For any text, the chunker returns non-empty trimmed chunks in order whose concatenation (ignoring whitespace between chunks) equals the trimmed input, every chunk except possibly the last ends in `.`, `!` or `?`, and text with no terminator yields one chunk.

**Validates: Requirements 17.1**

### Property 20: Speech pipeline is sequential with depth-one prefetch and failure tolerance

For any chunk list and any subset of chunk synthesis failures, chunks play in order without overlap, at most one chunk is synthesised ahead, the caption equals exactly the playing chunk, and every failed chunk is shown as a caption and followed by the next chunk.

**Validates: Requirements 17.2, 17.3, 17.5, 17.7**

### Property 21: Observation and memory edits

For any text and any list of edits, `applyEdits` applies an edit only when `old_text` matches exactly once and edits do not overlap, the clamped observation has at most two paragraphs, the clamped memory is within its length bound, and a blank text accepts a single edit with empty `old_text`.

**Validates: Requirements 11.1, 11.2, 11.3**

### Property 22: Observation search filters

For any set of dated observations, a date range returns only observations within the range, a content query returns only observations from the index result set, and a combined query returns their intersection.

**Validates: Requirements 10.6**

### Property 23: Event identifiers are deterministic, ordered and unique

For any two sequence numbers, the identifier is a pure function of the sequence number, lexicographic order of identifiers equals numeric order, distinct sequence numbers give distinct identifiers, and re-appending an event with the same sequence number yields the same document set.

**Validates: Requirements 12.2, 12.5**

### Property 24: Blob splitting respects the document limit

For any byte array, `split` returns parts of at most 900 KiB whose in-order concatenation equals the input, and every written document is below 1 MiB.

**Validates: Requirements 10.8, 12.4**

### Property 25: Metadata queries never load heavy documents

For any session with any mix of metadata and heavy events, a metadata page returns only documents with `heavy == false`, ordered by sequence number, with page size at most 50.

**Validates: Requirements 12.6, 22.1**

### Property 26: Session event serialisation round trip

For any valid Session_Event of any kind, serialising to a Firestore map and parsing it back produces an equivalent event.

**Validates: Requirements 12.2, 12.3**

### Property 27: Replay seek equivalence and bounded memory

For any event timeline and any time t, the board state reconstructed from the nearest earlier checkpoint plus later ops equals the state reconstructed by applying all ops from the start, seeking is idempotent, the number of resident events never exceeds the configured window, and any set of unloadable events yields placeholders without stopping playback.

**Validates: Requirements 13.1, 13.3, 13.5, 13.8**

### Property 28: Summary is created once

For any interleaving of owner and Teacher summary creation attempts for one session, exactly one `sessionSummaries` document exists and all clients observe its content.

**Validates: Requirements 13.7**

### Property 29: Authorization matrix

For any actor (unauthenticated, owner Student, Teacher with active Link, Teacher without Link, other Student), any resource type (user, memory, session, event, summary, invite, group, guidance, assignment, status, link) and any operation, Security_Rules allow the operation exactly when the specification matrix allows it; in particular a Teacher can read a linked Student's sessions, events and observations but never write them and never read memory, and removing the Link removes the Teacher's access.

**Validates: Requirements 3.7, 3.8, 6.2, 6.3, 11.6, 20.1, 20.2, 20.3, 20.4**

### Property 30: Role and immutable fields cannot change

For any update to a user document or session document, the update is rejected when it changes `role`, `ownerId`, `createdAt` or the session `model` field.

**Validates: Requirements 9.16, 20.6**

### Property 31: Rules reject malformed writes

For any generated document with a wrong field type, a missing required field, an unknown field or an oversized value, Security_Rules reject the write.

**Validates: Requirements 20.5**

### Property 32: Invite redemption decision

For any invite and any redeeming Student and time, redemption succeeds exactly when the invite is not expired, not revoked and below its maximum and the Student has no existing Link to that Teacher; on success the redemption count increases by exactly one and exactly one Link is created, and on failure neither changes.

**Validates: Requirements 3.1, 3.4, 3.5, 3.6**

### Property 33: Group membership is a subset of Links

For any sequence of Link creations and removals and group add and remove operations, every Group member has an active Link to the Group's Teacher after each step, and removing a Link removes that Student from all of the Teacher's Groups without altering earlier Assignments.

**Validates: Requirements 4.2, 4.3, 4.4**

### Property 34: Assignment target resolution and ordering

For any Assignment with one target type and any Link and Group state at creation time, exactly one status record exists per resolved Student, later membership changes do not change the set, creating an Assignment with zero or more than one target type is rejected, and a Student's open Assignments are ordered by due date.

**Validates: Requirements 5.2, 5.4, 5.7**

### Property 35: Inference routing

For any task, input size, preference, device support and on-device status, tutor turns, transcription and summaries always route to the cloud; Companion tools route on-device exactly when the preference is `on_device_with_cloud_fallback`, the model is ready and the input fits, otherwise to the cloud; an on-device error re-runs on the cloud; and the reported `producedBy` equals the model class that produced the result.

**Validates: Requirements 14.3, 14.4, 14.5, 14.6, 14.9, 15.11, 15.12**

### Property 36: Cloud speech selection

For any Local_TTS availability and user setting, Tutor speech uses Local_TTS exactly when it is available and enabled, otherwise the Cloud_TTS_Model.

**Validates: Requirements 14.10, 17.4**

### Property 37: True_False_Game scoring and sealing

For any sequence of rounds, judgements and reasons, each round applies exactly the delta defined for its outcome, the score never falls below zero, and in a Student-asks round the truth choice is recorded before the answer is revealed.

**Validates: Requirements 15.5, 15.6, 15.7, 15.8, 15.9**

### Property 38: Model download is resumable and verified

For any interruption points in a download, resuming from the last received byte yields a file equal to the source when the server supports ranges, a file whose checksum matches is marked ready, and a file whose checksum does not match is deleted and never used.

**Validates: Requirements 16.3, 16.4, 16.5**

### Property 39: Incremental sync checkpoint safety

For any sequence of documents, page boundaries and failures, the checkpoint advances only after every document of its page is upserted, a failure leaves the checkpoint and index usable, no page exceeds 100 documents, repeated sync after failure converges to the index built from a failure-free run, and only documents changed after the checkpoint are re-embedded.

**Validates: Requirements 18.3, 18.4, 18.6, 18.7, 18.8**

### Property 40: Index scope and removal

For any Student, Teacher, Link set, tombstone set and Link removals, the index contains entries only for the user's scope, contains no entry for a tombstoned document or an unlinked Student, and contains no Turn_Video bytes (only text chunks).

**Validates: Requirements 6.5, 18.1, 18.2, 18.5, 18.12**

### Property 41: Locale resolution and string fallback

For any device locale (including region and script variants and unsupported locales), the selected locale is the best-matching locale in the Locale_Catalog, or English (`en`) when none matches. For any translation key and any non-base locale, the displayed string is that locale's string when present and the English string when the key is missing, and the missing key is reported in dev and staging only.

**Validates: Requirements 19.5, 19.6, 19.8, 19.9**

### Property 42: Backoff bounds

For any attempt number, the delay is between zero and `min(cap, base · 2^attempt)`, and no more than 3 attempts are made for a rate-limited request.

**Validates: Requirements 21.6**

### Property 43: Failed Tutor request preserves the board

For any board state and any Tutor request failure (timeout, rate limit, server error), the board state after the failure equals the state before, and a retry re-sends the same stored turn.

**Validates: Requirements 21.4**

### Property 44: Quota enforcement

For any sequence of cloud requests within a UTC day and any cap, the number of allowed requests never exceeds the cap, the near-limit flag is set exactly when remaining is at most 10% of the cap, and Whiteboard and review operations are never denied by the quota.

**Validates: Requirements 22.3, 22.4**

### Property 45: Account deletion completeness

For any set of documents owned by or created on behalf of a user, running account deletion (including after any partial failure and restart) leaves no document owned by that user and removes the Auth user last.

**Validates: Requirements 1.5**

### Property 46: Auth routing and error categories

For any role the home route is the role's home screen, and for any Firebase Auth error code the error maps to exactly one of the specified categories with retry available.

**Validates: Requirements 1.3, 1.4**

### Property 47: Session list ordering

For any set of sessions, the list is ordered by `updatedAt` descending and each page has at most 50 entries; deleting a session removes the session document and every event document of that session for any event count.

**Validates: Requirements 2.3, 2.6**

### Property 48: Logs and crash reports contain no content

For any log call or reported error carrying arbitrary Student content, the emitted record contains only the event code and numeric fields and none of the content.

**Validates: Requirements 20.11, 21.8**

### Property 49: Plural and parameter rendering

For any count and any parameter values, a plural or parameterised string renders the plural form that the selected locale's plural rules choose for the count and contains every supplied parameter value exactly where its placeholder stands.

**Validates: Requirements 19.7**

## Testing Strategy

**Dual approach.** Property tests cover the 48 properties above on pure Dart logic with `glados` (or `dart_check`), at least 100 iterations each. Example tests cover screens, flows and platform wiring. Each property test carries the tag `Feature: dwino-ai-platform, Property N: <title>`.

| Layer | Tests |
|-------|-------|
| Pure logic | Property tests for Properties 1–5, 8–9, 11–14, 16–24, 26–27, 32–35, 37–39, 41–42, 44, 46–49 |
| Repositories | Unit tests against the Firestore emulator and fake repositories; every repository query runs once to prove indexes (12.8); Properties 23, 25, 28, 40, 45 run against fakes plus emulator |
| Security_Rules | `@firebase/rules-unit-testing` against the emulator with a generated actor × resource × operation matrix (Properties 29–31) and one explicit test per allow and deny rule (20.7) |
| Widget | Home, Session (More cluster, captions, muted indicator), Teacher screens, Replay controls, text scale 2.0, semantics labels, keyboard focus |
| Platform contract | `HybridBridge` and `TurnVideoEncoder` tested with fake channels and recorded fixtures; the same contract test suite runs against each real adapter on device |
| Integration | Fake model endpoint replaying recorded replies (including `<[IGNORE_TURN]>`, `edit_element` sequences and invalid actions) through the real playback engine; kill-and-relaunch test for persisted turns and replies; offline write queue and reconnect |
| Performance (manual or device farm) | 55 fps drawing on a 2022 mid-range device, cold start under 3 seconds, seek under 500 ms for 500 events, halt under 200 ms, encoder size per tier |
| Static | `flutter analyze` with zero warnings in CI, string-literal lint, `print` ban, import-boundary check (`cloud_firestore` only in `data/firestore`) |

Properties not given a property test are covered by example tests, smoke tests or manual verification: 1.1, 1.2, 1.6, 1.7, 2.1, 2.2, 2.5, 2.7, 3.2, 3.3, 3.9, 3.10, 4.1, 4.5, 5.1, 5.3, 5.5, 5.8, 6.1, 6.4, 6.6, 7.2, 7.4–7.6, 7.8–7.10, 8.7–8.10, 9.14, 9.15, 12.1, 12.3, 12.7, 13.2, 13.4, 13.6, 13.9, 14.1, 14.2, 14.7, 14.8, 15.1–15.4, 15.10, 16.1, 16.2, 16.6–16.9, 17.6, 18.9–18.11, 19.1, 19.2, 19.3, 19.4, 19.10, 20.7–20.10, 21.1–21.3, 22.2, 22.6–22.8, 23.1–23.7, 24.1–24.8. Requirements 9.12, 9.14 and 9.15 describe model behaviour and are checked with a small prompt evaluation set of recorded Student turns, not an automated pass/fail property.

## Open Items

Items to verify during implementation. None of them changes the design structure.

1. **Cloud_TTS_Model adapter.** Confirm the `firebase_ai` Dart surface for audio output and voice configuration for `gemini-3.8-flash-lite-tts`. The adapter is isolated in `CloudSpeech`.
2. **Hybrid SDK surface.** Confirm the exact native Android, Apple and web Firebase AI Logic hybrid APIs, availability states and download callbacks. The typed `HybridBridge` interface hides this.
3. **`mediapipe_audio`, `mediapipe_retrieval` and `flutter_onnxruntime` on web.** Verify web support and metadata filtering. Fallbacks (Cloud_TTS, lexical index) are defined; `flutter_onnxruntime` has no fallback, so voice features would show the setup prompt.
4. **Encoder size per tier.** Measure real MP4 sizes at T0–T2 for 10 s, 30 s and 45 s turns on Android, iOS, macOS and web, and adjust bitrates and `maxTurnMs` if T2 cannot hold 900 KiB.
5. **Inline request ceiling.** Confirm the Firebase AI Logic inline data limit for 7 videos plus uploads. If 7 × 900 KiB plus files exceeds it, reduce uploads first, then reduce the window (the constant `maxVideosPerRequest` is one place).
6. **VAD model layout.** Confirm that the `silero_vad.onnx` file hosted at the specified URL uses the `[1,576]` / `[2,1,128]` / `sr` contract of the reference implementation. The loader checks input names and fails with a clear error otherwise.
7. **macOS App Check.** Confirm the DeviceCheck/App Attest provider works for the macOS flavor builds. Requirement 20.8 lists Android, iOS and web only.
8. **Large attachments and uploads (A5).** Decide with the product owner whether files between the request budget and 45 MB should be summarised on-device or rejected.
9. **Quota enforcement strength (A4).** The client cannot be trusted to count honestly. Configure Firebase AI Logic per-user rate limits and App Check enforcement as the hard limit.
10. **Teacher guidance attachments.** Limited to 900 KiB each because Firestore is the only store. Larger material must be supplied as text.
