# Splash Material Ancestor and Browser Support Fix Bugfix Design

## Overview

Two start-up defects share one cause: work that is not needed for the first frame sits on the critical path, and its result is read as a verdict.

1. `MainApp` draws `SplashView` (with `DwinoLogo`, which wraps an `InkWell`) in the `MaterialApp.router` builder, above the Navigator and above any `Material`. Flutter logs "No Material widget found" and shows the error widget, and a tap on the logo runs `context.go('/')` outside the router.
2. On web, `SupportMatrix.evaluate` reports `unsupportedBrowser` when a required Capability_Probe (WebAssembly, IndexedDB, microphone API) is missing. IndexedDB and WebAssembly are baseline APIs that should never have been probed. The IndexedDB probe is capped at 80 ms and reports a timeout as missing, so a current Chrome (157.0.8103.79) lands on the unsupported-browser screen, which lists minimums it already meets. The probes run at start-up through `capabilityStartupProvider` and are not run again.

The fix has these parts:

- Remove `SplashView`. The builder returns a `Scaffold`-based `LoadingPage` in place of the router's child while `guardInputs.loading`. There is no loading route. The router keeps the requested location and redirects again when the inputs arrive.
- Add a pure `evaluateBrowser` function that decides the unsupported-browser screen only from the browser name and version and `cfg_browser_support`. Add the unknown-browser warning and the WebKit-below-26 tutor-only limit.
- Remove the probes for baseline APIs (WebAssembly, IndexedDB, `localStorage`, `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage, Service Workers, Blob and URL, `requestAnimationFrame`). The version gate covers old browsers. There is no "X is required" message, no retry and no fallback for them. If one fails at runtime, normal error handling and logging apply.
- Keep only three Capability_Probes and make them lazy (`ensure(feature)` at the point of use): the WebGPU adapter (when semantic search is first run), WebCodecs H.264 and Opus (when a tutor session opens) and hybrid inference availability (when used). They use timing-independent detection, a generous timeout that yields `inconclusive`, and a feature-specific message with retry. The exception is the WebGPU fallback: without a hardware adapter, search uses keyword search (FTS). A user-initiated search (Student search, Teacher search or any other user-initiated search UI) also shows one warning per device the first time it triggers semantic search, remembered in the existing per-device settings (`DevicePreferences`). An agent or tool-initiated search (for example Tutor history search tool calls) falls back silently and neither shows the warning nor sets the flag. The search API tells them apart with `SearchOrigin.user | agent`. The Self_Tests (video encoder, Local_TTS, embedder, VAD, Turn_Detector) run lazily when their feature is used.
- Remove every probe, capability id, message and analytics id for the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads and cross-origin isolation, including the custom microphone probe with its six outcomes. The packages that use these APIs choose their own implementation: `record` (microphone, AudioWorklet, MediaRecorder), `sqlite3` (Retrieval_Index storage) and onnxruntime-web (threads). Cross-origin isolation headers are only a hosting setting.
- Send microphone permission and recording through the `record` package only, and map its errors: permission errors and errors we can recognize (no input device, insecure context where the error makes it determinable) get a specific message, and every other error gets the generic microphone message, each with a retry.
- Remove the in-memory storage fallbacks. Firestore on web uses its built-in persistent cache with `WebPersistentMultipleTabManager` and no probe. The web model store tries OPFS and falls back to Cache Storage when OPFS throws, with no probe and no memory fallback. The `sqlite3` package chooses the Retrieval_Index storage (OPFS, else IndexedDB, else its own in-memory database for the session) and the app adds no fallback.

The main spec (`dwino-ai-platform/design.md`) is updated in the same change: Key decision A9, the start-up path, the routing guard text, the Browser gate, the Capability service, the storage sections (Firestore cache, Retrieval_Index, consent), the support matrix and the platform table.

## Glossary

- **Bug_Condition (C)**: The inputs that trigger a defect. Three conditions: `isBugCondition_Splash`, `isBugCondition_Browser`, `isBugCondition_Probe`.
- **Property (P)**: The behavior required for those inputs after the fix.
- **Preservation**: Behavior that must not change: `DwinoLogo` on screens with a Material ancestor, the normal app on supported browsers, failures of the remaining probes (WebGPU, WebCodecs, hybrid), native builds, `cfg_browser_support` parsing, and WebKit-below-26 features other than tutor sessions.
- **`MainApp`**: Root widget in `app/lib/app.dart`. Owns the `MaterialApp.router` builder.
- **`SplashView`**: Widget in `app/lib/features/system/system_pages.dart` shown above the Navigator. Removed by this fix.
- **`LoadingPage`**: New widget in `features/system/`. A `Scaffold` with a non-interactive indicator. Not a route.
- **`guardInputsProvider` / `guardInputs.loading`**: Riverpod provider in `core/routing/guard_inputs_provider.dart` that builds the immutable input of `resolveRedirect`. `loading` is true until auth, profile and config are ready.
- **`resolveRedirect`**: Pure Route_Guard function in `core/routing/route_guard.dart`.
- **`evaluateBrowser`**: New pure function in `core/capability/browser/` that returns a `BrowserVerdict` from `BrowserInfo` and `BrowserSupportConfig`.
- **`BrowserVerdict`**: `supported`, `unsupported(browser, version)`, `webkitTutorUnavailable(platform)` or `unknown`.
- **`SupportMatrix`**: Pure class in `core/capability/support_matrix.dart`. Keeps feature states. Loses `requiredOnWeb` and `unsupportedBrowser`.
- **Baseline API**: A web API that all supported browsers have had since about 2016-2017 (WebAssembly, IndexedDB, `localStorage`, `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage, Service Workers, Blob and URL, `requestAnimationFrame`). Never probed.
- **`CapabilityController`**: Riverpod notifier in `core/capability/capability_providers.dart`, the implementation of the `CapabilityService` interface (`stateOf`, `ensure`, `retry`). Gains `ensure(feature)` and `retry(feature)`. Loses `start()` and `capabilityStartupProvider`.
- **`Probe`**: Enum of the remaining probes: `webGpu`, `webCodecsVideoH264`, `webCodecsAudioOpus`, `hybrid` and the native capability queries (`nativeVideoEncoder`, `embedderSupported`, `textToSpeechSupported`, `audioClassifierSupported`).
- **`mapMicrophoneError`**: New pure function in `features/tutor/voice/` that maps an error reported by the `record` package to `permissionDenied`, a recognized specific result (`noInputDevice`, `insecureContext`) or the generic `other`.
- **`FallbackModelStore`**: Web model store that writes to OPFS and, when that call throws, to Cache Storage. Chosen by try and catch at the point of use, not by a probe.
- **`DevicePreferences`**: Existing per-device settings (`SharedPreferences`). Gains `semanticFallbackWarningSeen`, set only by a user-initiated search.
- **`SearchOrigin`**: Enum `user | agent` passed to `SearchService.search`. `user` is a search the user starts in a search UI. `agent` is a search a Tutor tool call or other agent makes.
- **`ProbeResult`**: `available`, `unavailable(reason)` or `inconclusive(reason)`. Replaces the boolean probe result.
- **Capability_Probe / Self_Test**: Runtime feature test (only WebGPU adapter, WebCodecs and hybrid availability) and the fixed-input check that rejects degenerate output.
- **`cfg_browser_support`**: Remote_Config section `browserSupport` with the minimum version per browser (Chrome, Edge, Firefox, Safari).

## Bug Details

### Bug Condition

The splash defect appears whenever `guardInputs.loading` is true: the builder places `SplashView` in the `Stack` above the Navigator, with no `Material` ancestor for the `InkWell` in `DwinoLogo`.

The browser defect appears on web whenever a required probe reports missing for a reason that is not a real absence of the capability (a timeout of 80 ms on a baseline API such as IndexedDB, an insecure origin without `mediaDevices`), or whenever the browser is above the minimum but the screen is shown anyway. A third form of the probe defect is a probe that should not exist (microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation), because the package that uses the API reports its own failure. The decision uses probe results (`SupportMatrix.unsupportedBrowser`) instead of the browser name and version, and the probes run at start-up and once.

**Formal Specification:**
```
FUNCTION isBugCondition_Splash(X)
  INPUT: X of type StartupFrame
  OUTPUT: boolean
  RETURN X.guardInputsLoading AND NOT hasMaterialAncestor(X.loadingWidget)
END FUNCTION

FUNCTION isBugCondition_Browser(X)
  INPUT: X of type WebStart (userAgent, minVersions, probeResults)
  OUTPUT: boolean
  RETURN showsUnsupportedPage(X) <> isBelowMinimum(parseBrowser(X.userAgent), X.minVersions)
END FUNCTION

FUNCTION isBugCondition_Probe(X)
  INPUT: X of type ProbeRun
  OUTPUT: boolean
  RETURN X.ranAtStartup OR (X.timedOut AND X.reportedMissing)
END FUNCTION
```

### Examples

- Debug start with a signed-in cached user: `guardInputs.loading` is true for a few frames. Actual: red "No Material widget found" with ancestors `InkWell, DwinoLogo, Center, ColoredBox, SplashView, Positioned, Stack`. Expected: a `Scaffold` loading page, no error.
- On web the user taps the logo during loading. Actual: `context.go('/')` runs while inputs load. Expected: nothing happens, the loading page has no interactive element.
- Chrome 157.0.8103.79, cold start, IndexedDB open takes 120 ms. Actual: `Probe.indexedDb` is false, the unsupported-browser screen lists Chrome 113.0. Expected: normal app.
- Chrome 99.0 on a page served over HTTP with no `mediaDevices`. Actual: unsupported screen for the wrong reason (missing probe). Expected: unsupported screen because 99 < 113, naming Chrome 99.0.
- Chrome 157 on an insecure origin. Actual: unsupported screen. Expected: normal app. No microphone probe runs. When the user starts the microphone and `record` reports an error that names a security failure, the message is "the microphone needs a secure connection (HTTPS)" with a retry. An error that does not make the cause determinable shows the generic microphone message with a retry.
- Microphone errors from `record`: a denied permission shows the permission message and keeps draw-only mode, a missing device shows "no microphone found", anything unrecognized shows the generic message. Each has a retry, and none shows the unsupported-browser screen or sends a capability analytics event.
- Chrome 157 with no hardware WebGPU adapter, first user-initiated semantic search (Student search, Teacher search or another user-initiated search UI). Expected: keyword search (FTS), one warning, remembered in `DevicePreferences`, so a later run shows no warning. Agent-initiated searches (Tutor history search tool calls) use keyword search silently, never show the warning and never set the flag, even when they run first.
- Private browsing where OPFS throws on a model download. Expected: the model store writes to Cache Storage, with no message and no probe. If both fail, the download card shows its error and retry, and there is no memory fallback.
- Safari 18 on iPhone (or Chrome `CriOS` on iPhone with iOS 18.2). Actual: probes decide. Expected: app works, creating or opening a tutor session shows the message that suggests the iOS app.
- Brave (Chromium 130, user agent with `Chrome/130`). Expected: compared with the Chrome minimum, supported. A user agent `"Mozilla/5.0 (compatible; Bot)"`: not blocked, dismissible warning once.
- Comparison edge: `compareVersions("99.0", "113.0") < 0` and `compareVersions("113", "113.0") == 0`.
- IndexedDB blocked in Firefox: no probe and no "IndexedDB is required" message. Firestore uses its persistent cache as configured, and an SDK failure goes through normal error handling and logging. No memory cache is configured.

## Expected Behavior

### Preservation Requirements

**Unchanged Behaviors:**
- `DwinoLogo` on screens with a Material ancestor renders unchanged and navigates to `/` on web when tapped (3.1).
- After the guard inputs are ready the router shows the guarded route with no wrong-screen flash, and the native splash stays until `runApp` (3.2).
- A known browser at or above the minimum shows the normal app on a cold start, a slow disk or a busy tab (3.3).
- Feature selection uses probe and Self_Test results, not the browser name or version (3.4).
- Failing remaining probes (WebGPU, WebCodecs, hybrid) make only that feature unavailable (3.5).
- Native builds skip the browser check and the web probes and never show the unsupported-browser screen (3.6).
- `cfg_browser_support` is validated and displayed exactly as before (3.7).
- WebKit below 26 keeps every feature except tutor sessions (3.8).
- Probe and Self_Test outcomes are sent as Analytics_Events with feature names and result codes only, with the new code `inconclusive`. The feature names are limited to the remaining probes and Self_Tests (3.9).

**Scope:**
All inputs that are not a loading frame, a web start, or a probe run are unaffected. This includes:
- Screens that already have a `Material` ancestor and their taps.
- Native start-up and native probes (these also become lazy, but their outcomes do not change).
- Self_Test judging functions (`self_test_judges.dart`) and the 7-day Self_Test result cache.
- Firestore on web keeps `persistenceEnabled` true with `WebPersistentMultipleTabManager()` (3.8a).

## Hypothesized Root Cause

1. **Widget above the Navigator**: `app.dart` adds `SplashView` to the builder `Stack`. A builder `child` is the Navigator, so everything beside it has no `Scaffold`. `DwinoLogo` needs `Material` for its `InkWell`. Confirmed by the error ancestors in the bug report.
2. **Probe result used as a browser verdict**: `SupportMatrix.evaluate` computes `missingRequired` from `requiredOnWeb`, and `unsupportedBrowserProvider` feeds `guardInputs`. Missing is conflated with unsupported.
3. **Timing-dependent probe**: `_capped(Probe.indexedDb, _canOpenIndexedDb())` in `platform_specific_probes_web.dart` returns false after 80 ms. Timeout is mapped to a boolean, so "slow" becomes "missing". The custom microphone probe is a boolean, so insecure origin, missing devices and denied permission look the same, and a six-outcome rewrite would still duplicate what the `record` package already reports. The microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads and cross-origin isolation are used through `record`, `sqlite3` and onnxruntime-web, which choose their own implementation, so probing them adds a verdict that those packages do not follow.
4. **Eager, one-shot start**: `capabilityStartupProvider` calls `CapabilityController.start()` after the first frame, and the result is never refreshed, so a transient failure stays for the run.
5. **Browser version only displayed**: `cfg_browser_support` goes through `SupportMatrix.minimumVersions` for display, and no code compares the user's version.
6. **Probing and falling back for baseline APIs**: the design probes IndexedDB and WebAssembly and has app-level memory fallbacks (Retrieval_Index, Firestore cache, consent storage). A baseline API needs neither. The Retrieval_Index storage and the model store also use OPFS probes where a try and catch (model store) or the package itself (`sqlite3`) is enough. The probe is the source of the false verdict, and the fallbacks add paths no supported browser needs.

## Correctness Properties

Property 1: Bug Condition - Loading page has a Material ancestor and is inert

_For any_ start-up frame where `guardInputs.loading` is true (isBugCondition_Splash holds), the fixed `MainApp` SHALL build a `LoadingPage` with its own `Scaffold` in place of the router's child, SHALL NOT build `SplashView` or an interactive `DwinoLogo`, SHALL log no "No Material widget found" and show no error widget, SHALL NOT call navigation from the loading page, and SHALL keep the requested location so that the redirect evaluated after the inputs arrive equals the redirect that would have been evaluated with the inputs from the start.

**Validates: Requirements 2.1, 2.2, 2.3, 2.3a**

Property 2: Bug Condition - Browser gate depends only on name and version

_For any_ web start (isBugCondition_Browser holds), the fixed system SHALL show the unsupported-browser screen if and only if `evaluateBrowser(parse(userAgent), minVersions)` is `unsupported`, independent of every Capability_Probe result and of timing. `compareVersions` SHALL compare per dot-separated segment numerically with a missing segment as 0, Chrome SHALL be compared by major, Safari by `Version/`, an iOS browser by the iOS version, Edge and Firefox (including Firefox for Android) by their own token, and other Chromium browsers by `Chrome/`. For a `webkitTutorUnavailable` verdict the app SHALL NOT be blocked, and for an `unknown` verdict it SHALL NOT be blocked and SHALL show a dismissible, once-per-session warning remembered per browser.

**Validates: Requirements 2.4, 2.5, 2.6, 2.7, 2.7a, 2.8, 2.9, 2.9a, 2.10**

Property 3: Bug Condition - Probes are lazy, scoped, never time out into "missing" and report feature-specific results

_For any_ probe run (isBugCondition_Probe holds), the fixed system SHALL run the probe and its Self_Test only when the feature is about to be used (never at start-up and never in the Route_Guard), SHALL prefer timing-independent detection, SHALL return `inconclusive` and never `unavailable` when an asynchronous probe does not finish within its generous timeout, SHALL NOT cache an `inconclusive` result as a failure, SHALL let the user try the real operation after `inconclusive`, SHALL show a message specific to the feature with a retry that replaces the cached result (except for the WebGPU fallback), and SHALL run the WebCodecs probe and the video-encoder Self_Test when the Tutor screen or a session opens. The only probes SHALL be the WebGPU adapter (first semantic search), WebCodecs H.264 and Opus (a tutor session opens) and hybrid availability. The system SHALL NOT probe, and SHALL NOT have a capability id, message or analytics id for, the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation or any baseline API (WebAssembly, IndexedDB, `localStorage`, `sessionStorage`, `fetch`, Web Workers, Cache Storage, Service Workers and similar), SHALL NOT show an "X is required" message or retry for them, and SHALL NOT add a fallback (no memory storage, no consent "applies for the run only" mode).

**Validates: Requirements 2.11, 2.11a, 2.11b, 2.11c, 2.12, 2.12a, 2.13, 2.14, 2.16**

Property 4: Preservation - Unaffected inputs behave as before

_For any_ input where none of the three bug conditions holds (a screen with a Material ancestor, a ready-guard route, a known browser at or above the minimum, a native build, a remaining probe (WebGPU, WebCodecs, hybrid) that fails, a WebKit-below-26 feature other than tutor sessions, a `cfg_browser_support` value), the fixed system SHALL produce the same result as the original, preserving `DwinoLogo` rendering and navigation, route content without a flash, the normal app, feature selection from probes and Self_Tests, unavailability of the feature whose probe failed, native skipping of the browser check, configuration parsing and display, and analytics events (with the added `inconclusive` code and feature names limited to the remaining probes and Self_Tests), and Firestore on web using the persistent cache with the multi-tab manager.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.8a, 3.9**

Property 5: Bug Condition - Microphone errors map to one specific message

_For any_ error reported by the `record` package while the user starts or runs the microphone (generated from known browser and OS error names, unknown names and arbitrary strings), the fixed system SHALL show exactly one message, with a retry: the permission-denied message for a permission error, a specific message for an error it can recognize (no input device, or insecure context only when the error itself makes it determinable), and the generic microphone message for every other error. An unrecognized error SHALL map to the generic message. The system SHALL NOT run a custom microphone probe, SHALL NOT request the permission before the user starts the feature, SHALL NOT treat "permission not yet asked" as an error, SHALL NOT report "unsupported browser" for any of them, and SHALL keep the draw-only mode for permission denied.

**Validates: Requirements 2.15**

Property 6: Bug Condition - Keyword fallback, once-per-device warning and storage choice

_For any_ web semantic search where the WebGPU probe finds no hardware adapter, the fixed system SHALL run keyword search (FTS) for every search that would be semantic, whatever its origin. SHALL show one warning, the first time a user-initiated search (`SearchOrigin.user`: Student search, Teacher search or any other user-initiated search UI) triggers semantic search, remembered in `DevicePreferences` so that it is not shown again on the device, and SHALL show no retry for it. An agent-initiated search (`SearchOrigin.agent`, for example Tutor history search tool calls) SHALL fall back silently, SHALL NOT show the warning and SHALL NOT set the flag. _For any_ web model file write where OPFS throws, the model store SHALL write to Cache Storage with no probe and no message, and SHALL have no memory fallback. The Retrieval_Index storage SHALL be chosen by the `sqlite3` package with no probe, no message and no memory fallback.

**Validates: Requirements 2.17, 2.18**

## Fix Implementation

### Changes Required

Assuming the root causes above are correct.

**File**: `app/lib/app.dart` and `app/lib/features/system/system_pages.dart`

**Function**: `MainApp.build`, `SplashView`

1. **Remove `SplashView`** and its use. Add `LoadingPage` (a `Scaffold`, `ColoredBox`-free, token colors, a non-interactive `CircularProgressIndicator`, an optional logo as a plain image or `ExcludeSemantics` painter, not `DwinoLogo`; optional label from slang `common.loading`).
2. **Builder**: `builder: (context, child) => ... guardLoading ? const LoadingPage() : child`, keeping `FocusTraversalGroup`, the `UpdateBanner` and, above it, the new `BrowserWarningBanner`. The router and the `Navigator` are created either way, so the requested location is kept.
3. **Remove the lazy-start watches** `ref.watch(capabilityStartupProvider)` and `ref.watch(hybridStartupProvider)` from `MainApp`. Keep the others (credit recovery, telemetry sync, index sync, deletion resume).

**File**: `app/lib/core/routing/route_guard.dart`, `guard_inputs_provider.dart`, `app_router.dart`

**Function**: `resolveRedirect`, `guardInputs`

1. **Loading**: while `guardInputs.loading`, `resolveRedirect` returns `null` for the requested location (unchanged rule 2 wording: no redirect). Confirm the router's `refreshListenable` re-runs the redirect when inputs change; add it if missing. No `/loading` path.
2. **Blocking state** `unsupportedBrowser` is fed by a new `browserVerdictProvider` (verdict is `unsupported`), not by `SupportMatrix`.

**File**: `app/lib/core/capability/browser/` (new): `browser_info.dart`, `browser_parser.dart`, `version_compare.dart`, `browser_verdict.dart`, `browser_info_web.dart` and `_stub.dart`

**Function**: `parseBrowser`, `compareVersions`, `evaluateBrowser`

1. **Parser** (pure Dart): rules in the main design "Browser gate". Edge `Edg/`, `EdgA/`; Firefox `Firefox/`; Chromium `Chrome/` (major from `userAgentData` when present); Safari `Version/`; iOS WebKit engine version from `OS x_y`; everything else `unknown`.
2. **`compareVersions`**: split on `.`, integer segments, missing as 0, no string comparison. For Chrome and Edge compare by major only when the minor part is 0 in the minimum (reduced user agent).
3. **`evaluateBrowser`**: returns `supported`, `unsupported`, `webkitTutorUnavailable(platform)` or `unknown`. No probe input.
4. **Web adapter** reads `navigator.userAgent`, `userAgentData`, `maxTouchPoints`; native returns `supported`.
5. **`browserVerdictProvider`** watches the effective `browserSupport` section (so a Remote_Config update recomputes it).
6. **`BrowserWarningBanner`** for `unknown`: dismissible, stored per browser (user agent hash) in `SharedPreferences`, at most once per session otherwise.
7. **Unsupported-browser page**: show the detected name and version and the minimums from `SupportMatrix.minimumVersions`.
8. **Tutor-unavailable message**: the new-session and open-session entry points read `browserVerdictProvider` and, for `webkitTutorUnavailable`, show a message with an iOS app (iOS, iPadOS) or macOS app (Safari on macOS) suggestion instead of starting.

**File**: `app/lib/core/capability/support_matrix.dart`

**Function**: `SupportMatrix.evaluate`

1. **Remove** `requiredOnWeb`, `missingRequired`, `MatrixResult.unsupportedBrowser`, and the `unsupportedBrowserProvider` in `capability_providers.dart`.
2. **Keep** `minimumVersions` (display) and the per-feature `states`.

**File**: `app/lib/core/capability/capability_providers.dart`, `capability_types.dart`, `capability_state.dart`, `probes/*`

**Function**: `CapabilityController` (implements `CapabilityService`), probes

1. **Interface and types.** `CapabilityService` has `stateOf(Feature)`, `ensure(Feature)` and `retry(Feature)`. Add `ProbeResult` (`available`, `unavailable(reason)`, `inconclusive(reason)`) and `FeatureState.inconclusive`. A probe never returns "missing" for a timeout.
2. **Probe enum.** Reduce `Probe` to `webGpu`, `webCodecsVideoH264`, `webCodecsAudioOpus`, `hybrid`, `nativeVideoEncoder`, `embedderSupported`, `textToSpeechSupported` and `audioClassifierSupported`. Delete `microphoneApi`, `audioWorklet`, `webAssembly`, `wasmThreads`, `crossOriginIsolated`, `mediaRecorder`, `indexedDb`, `originPrivateFileSystem` and `cacheStorage`, with their probe functions, capability ids, messages and tests.
3. **`ensure(Feature)`**: runs the feature's probes, then its Self_Test, caches a conclusive result for the run (and keeps the 7-day Self_Test cache), shares concurrent calls, never caches `inconclusive`, logs `capability_probe` and `self_test` events with the new code. Feature to probes: `videoEncoder` (web: `webCodecsVideoH264`, `webCodecsAudioOpus`; native: `nativeVideoEncoder`), `retrieval` (web: `webGpu`; native: `embedderSupported`), `localTts` (native: `textToSpeechSupported`), `hybrid` (`hybrid`), and none for `vad` and `turnDetector`.
4. **`retry(Feature)`**: drops the cached result and runs `ensure` again.
5. **Delete `start()`** and `capabilityStartupProvider`. Call sites ask `ensure` at the point of use: Tutor screen or session open (`videoEncoder`, `vad`, `turnDetector`), first Local_TTS use, first semantic search (see the search item below), and the first hybrid call. There is no `ensure` call for the microphone, the Retrieval_Index, a model download or Firestore.
6. **Web probes** (all lazy): `VideoEncoder.isConfigSupported` and `AudioEncoder.isConfigSupported` for the exact configuration, and `navigator.gpu.requestAdapter()` for WebGPU. A missing `navigator.gpu`, a `null` adapter or an adapter with `isFallbackAdapter` true is `unavailable('noHardwareAdapter')`. `requestAdapter` gets a 10 s timeout that returns `inconclusive`. Replace `_capped(...)` with these checks and delete the others in `platform_specific_probes_web.dart`.
7. **`FeatureUnavailableNotice(feature, reason)`** shows the feature message and a Retry button that calls `retry`. It is used for `videoEncoder` (and its `inconclusive` state), `hybrid`, and Local_TTS. It is not used for the microphone (item below) or for the WebGPU fallback.

**File**: `app/lib/features/tutor/voice/` (microphone start and `mapMicrophoneError`)

**Function**: `mapMicrophoneError`, the voice controller's start path

1. **Remove the custom microphone probe.** The voice controller calls `record` (`hasPermission()`, then the stream) only when the user starts the microphone. It does not call `ensure` for the microphone and it does not read `isSecureContext` or `navigator.mediaDevices`.
2. **Add `mapMicrophoneError(Object error) -> MicrophoneError`**, a pure function that never throws and returns `permissionDenied` (`hasPermission()` false, or an error naming a denied permission), `noInputDevice` (an error naming a missing device), `insecureContext` (only when the error itself names a security failure) or `other` (everything else, including an unrecognized error). "Permission not yet asked" is not an error: the first start shows the browser prompt.
3. **Show one message per result** with a Retry action that starts the recorder again: `turn.permissionDenied` (with the existing `turn.permissionAction`, and the draw-only mode of Requirement 22 criterion 11), `turn.micNoInputDevice`, `turn.micInsecureContext` or `turn.micOther` (replaces `turn.micFailed`), plus `turn.micRetry`. No result shows the unsupported-browser screen or sends a capability event.
4. **Resolved decision (main design Open Item 19).** What `record` throws on web is not verified beforehand: permission errors and errors we can recognize get a specific message, and everything else, including an undeterminable insecure context, gets the generic `other` message.

**File**: `app/lib/core/data/` or the search feature (`SearchService`), `app/lib/core/state/device_preferences.dart`

**Function**: `SearchService.search`, `DevicePreferencesController`

1. **Search origin.** `SearchService.search` takes a `SearchOrigin` parameter (`user | agent`). Student search, Teacher search and any other user-initiated search UI pass `user`. Agent or tool calls (Tutor `search_session_observations`) pass `agent`. On web `ensure(retrieval)` runs the `webGpu` probe and then the embedder Self_Test when the first semantic search runs, whatever its origin. Native runs `embedderSupported`.
2. **Fallback.** When the result is `unavailable`, `retrieval` takes the `lexicalIndex` fallback: the search screen does not offer the embedding model, and every search that would be semantic, whatever its origin (Student search, Tutor `search_session_observations` of Requirement 25 criterion 9, Teacher search of Requirement 51 criterion 1), runs the FTS query. When the probe is `inconclusive`, the embedder is tried, and a real failure falls back to keyword search for that query.
3. **Warning once per device.** Add `semanticFallbackWarningSeen` (`SharedPreferences` key `device.semanticFallbackWarningSeen.v1`, default false) and `markSemanticFallbackWarningSeen()` to `DevicePreferences`, next to `nativeAppHintSeen`. A search with `SearchOrigin.user` shows `search.semanticUnavailableWebGpu` when the probe is `unavailable` and the flag is false, and sets the flag. The warning is not tied to a screen and has no Retry. A search with `SearchOrigin.agent` shows nothing and never sets the flag.

**File**: `app/lib/bootstrap/bootstrap.dart`, model store, Retrieval_Index storage, Firestore data layer

**Function**: `_configureFirestore`, `FallbackModelStore` (web model store), `index_storage_web.dart`, `sqlite_retrieval_index.dart`

1. **Firestore (web)**: set `Settings(persistenceEnabled: true, webPersistentTabManager: WebPersistentMultipleTabManager())` (the SDK's built-in persistent cache). No probe, no `ensure(indexedDb)`, no memory cache, no IndexedDB message. Update the comment that says the SDK falls back to memory.
2. **Model store (web)**: add `FallbackModelStore` over `OpfsModelStore` and `CacheStorageModelStore`. A write goes to OPFS and, when that call throws, to Cache Storage. A read looks in OPFS and then in Cache Storage. No probe, no capability id, no message, no analytics event, no cached verdict. Delete the memory fallback of the model store and the `ensure(opfs)` call. When both stores fail, the download card shows the error and its retry, and normal error handling and logging apply.
3. **Retrieval_Index (web)**: the `sqlite3` package (through `sqlite_async`) chooses its storage: OPFS, else IndexedDB, and as its own last resort an in-memory database for that session. The app calls no `ensure`, runs no probe, shows no message and adds no fallback of its own; the incremental sync rebuilds the index next time. Remove the app's own "else memory" wording and code from `sqlite_retrieval_index.dart`, `retrieval_index.dart` and `index_storage_web.dart`, and the wording that makes OPFS depend on a probe. A runtime failure goes through normal error handling and logging.
4. **Remote_Config cache and consent**: no change in storage (both use `SharedPreferences`, which is localStorage on web). No probe, no "localStorage unavailable" fallback and no "applies for the run only" consent mode.
5. **Cross-origin isolation**: the headers stay a hosting setting (`firebase.json`) with no probe, no message and no client code. onnxruntime-web chooses its thread count.

**File**: `app/lib/i18n/en.i18n.json` and every other language file; `app/lib/generated/` regenerated

1. **Add keys**: `turn.micNoInputDevice`, `turn.micInsecureContext`, `turn.micOther` (replaces `turn.micFailed`), `turn.micRetry`; `search.semanticUnavailableWebGpu`; `capability.fallbackHybrid`, `capability.videoEncoderInconclusive`, `capability.hybridInconclusive`, `capability.tutorUnavailableIos`, `capability.tutorUnavailableMacos`, `capability.retry`; under `system` the loading label (`common.loading`), the detected browser name and version, and the unknown-browser warning (title, body, dismiss). `turn.permissionDenied` and `turn.permissionAction` stay.
2. **Remove or never add** keys for the microphone API, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation, IndexedDB, `localStorage` and consent storage.
3. **Keep key parity** across languages (`dart run tool/check_translations.dart`) and regenerate with `./gen.sh`.

## Testing Strategy

### Validation Approach

Two phases: surface counterexamples on the unfixed code, then verify the fix and preservation. The pure functions (`evaluateBrowser`, `compareVersions`, `resolveRedirect`, the `ensure` state machine with fake probes) are plain Dart and are the main subject of property tests.

### Exploratory Bug Condition Checking

**Goal**: Show the bug before the fix and confirm or refute the root causes.

**Test Plan**: Widget test of `MainApp` with `guardInputsProvider` overridden to `loading`; unit tests of `SupportMatrix.evaluate` and a fake web probe runner; a test that counts probe calls during `bootstrap` and the first frame. Run on UNFIXED code.

**Test Cases**:
1. **Material ancestor**: pump `MainApp` with loading inputs and expect no exception from the `InkWell` (will fail on unfixed code with "No Material widget found").
2. **Logo tap**: tap the logo while loading and expect no `go` call (will fail on unfixed code on web).
3. **Slow IndexedDB**: on the unfixed code, a probe snapshot with `Probe.indexedDb` false from a timeout and user agent Chrome 157.0.8103.79 must not give unsupported (will fail on unfixed code). After the fix this probe no longer exists, so the test becomes: no probe result is an input of the verdict.
4. **Insecure origin**: `Probe.microphoneApi` false, Chrome 157, expect not unsupported (will fail on unfixed code). After the fix this probe no longer exists, so the test becomes: Chrome 157 on an insecure origin shows the normal app and no probe runs.
5. **Startup probing**: assert no probe runs before a feature is used (will fail on unfixed code).
5a. **Removed probes**: assert the `Probe` enum, the capability ids and the analytics feature names hold nothing for the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads or cross-origin isolation (will fail on unfixed code).
6. **String comparison guard**: `"99.0"` versus `"113.0"` (a lexicographic implementation passes 99, so a correct implementation must fail it).

**Expected Counterexamples**:
- The unsupported verdict follows `missingRequired`, not the version.
- Probe timeout is `false`.
- Possible causes: widget above the Navigator, probe result used as a verdict, timeout mapped to missing, eager start.

### Fix Checking

**Goal**: For all inputs where a bug condition holds, the fixed code gives the expected behavior.

**Pseudocode:**
```
FOR ALL X WHERE isBugCondition_Splash(X) DO
  ASSERT no_flutter_error(render'(X)) AND no_navigation_outside_router(X)
END FOR
FOR ALL X WHERE isBugCondition_Browser(X) DO
  ASSERT showsUnsupportedPage'(X) = isBelowMinimum(parseBrowser(X.userAgent), X.minVersions)
         AND unknownBrowser(X.userAgent) IMPLIES NOT showsUnsupportedPage'(X)
         AND probeResults NOT used
END FOR
FOR ALL X WHERE isBugCondition_Probe(X) DO
  ASSERT probe'(X) runs only when feature is about to be used
         AND timeout'(X) = inconclusive
         AND failure'(X) shows a feature-specific message
END FOR
```

### Preservation Checking

**Goal**: For all inputs where no bug condition holds, the fixed code equals the original.

**Pseudocode:**
```
FOR ALL X WHERE NOT isBugCondition_Splash(X) AND NOT isBugCondition_Browser(X) AND NOT isBugCondition_Probe(X) DO
  ASSERT F(X) = F'(X)
END FOR
```

**Testing Approach**: Property-based tests (the repository uses generators in `test/` and shared JSON vectors) because they cover many user agents, versions and guard inputs, and catch edge cases that examples miss.

**Test Plan**: Capture the behavior of the unfixed code for non-buggy inputs first (golden route table for `resolveRedirect` with non-loading inputs, `DwinoLogo` goldens, `browserSupport` parser vectors), then keep those tests green after the fix.

**Test Cases**:
1. **Logo preservation**: `DwinoLogo` inside a `Scaffold` renders the same golden and navigates to `/` on web tap.
2. **Route guard preservation**: for generated non-loading `GuardInputs` and paths, `resolveRedirect` is unchanged.
3. **Supported browser**: generated user agents of Chrome, Edge, Firefox, Safari at or above the minimum, with any probe outcome and any probe timing, show the normal app.
4. **Native**: verdict is `supported` and no web probe runs.
5. **Optional probes and Self_Tests**: failures keep other features usable and judges (`self_test_judges.dart`) are unchanged.
6. **Config**: `cfg_browser_support` parse and display vectors from `shared/` are unchanged.

### Unit Tests

- `compareVersions`: missing segments, leading zeros, `99.0` versus `113.0`, `113` versus `113.0`, `157.0.8103.79` versus `113.0`.
- `parseBrowser` on real user agents: Chrome (reduced), Edge desktop and Android, Firefox desktop, Android and `FxiOS`, Safari macOS (`Version/`), iPhone and iPad Safari, `CriOS`, `EdgiOS`, Brave, Opera, Samsung Internet, an empty string, a bot.
- `evaluateBrowser`: every verdict, including WebKit 18 on iOS and WebKit 26, and Chromium without a `Chrome/` token.
- `LoadingPage`: has a `Scaffold`, no `InkWell`, no `DwinoLogo`.
- `CapabilityController.ensure`: concurrent calls share one future, `inconclusive` is not cached, `retry` replaces the cache, conclusive results are cached for the run.
- `mapMicrophoneError`: a denied permission (`hasPermission` false, `NotAllowedError`), a missing device (`NotFoundError`), a security failure (`SecurityError`), an unknown error name and an arbitrary string map to `permissionDenied`, `noInputDevice`, `insecureContext`, `other` and `other`. The function never throws. The microphone start path calls no probe and `ensure` is never called for it.
- WebGPU probe with fake `navigator.gpu`: no `gpu`, a `null` adapter, a fallback adapter (`unavailable`), a hardware adapter (`available`) and a never-completing call (`inconclusive` after the timeout).
- `DevicePreferences`: `semanticFallbackWarningSeen` defaults to false, persists under `device.semanticFallbackWarningSeen.v1`, and `markSemanticFallbackWarningSeen()` sets it.
- `SearchService` with a fake probe: `unavailable` gives keyword search for every origin and caller; the warning shows once, on the first `SearchOrigin.user` search (Student or Teacher), and never for `SearchOrigin.agent`, which also leaves the flag unset; `inconclusive` tries the embedder.
- `FallbackModelStore` with a fake OPFS store that throws: the write lands in Cache Storage, a read finds it, no probe is called, and there is no memory store.
- A static test that the `Probe` enum, the capability ids and the analytics feature names contain no `indexedDb`, `webAssembly`, `wasmThreads`, `crossOriginIsolated`, `audioWorklet`, `mediaRecorder`, `originPrivateFileSystem`, `cacheStorage` or microphone entry, and that translations contain no key about them (including "IndexedDB is required").
- Warning banner: dismissal remembered per browser, once per session without a dismissal.
- Translation parity for the new keys.

### Property-Based Tests

- For any version string pair, `compareVersions` agrees with segment-wise integer comparison and is antisymmetric and transitive.
- For any generated Chrome user agent with major `m`, `evaluateBrowser` is `unsupported` iff `m < min`, for any probe snapshot (probe results are not an input).
- For any generated `GuardInputs` with `loading` true and any requested path, `resolveRedirect` returns null, and after the inputs become ready returns the same result as with those inputs from the start.
- For any probe outcome timeline, a timeout produces `inconclusive`, never `unavailable`, and no probe runs unless `ensure` was called.
- For any error generated from known and unknown browser and OS error names and arbitrary strings, `mapMicrophoneError` returns exactly one of the four results, never throws, returns `insecureContext` only for an error that names a security failure, and returns `other` for an unrecognized error (Property 5).
- For any WebGPU probe result, `DevicePreferences` state and `SearchOrigin`, a search runs as keyword search exactly when the probe is `unavailable`, the warning is shown exactly when the origin is `user`, the probe is `unavailable` and the flag is false (and the flag is then set), and an `agent` search never shows it or sets the flag (Property 6).
- For any user agent string (including random bytes), `parseBrowser` never throws and `unknown` is never `unsupported`.

### Integration Tests

- App start in the web test harness with loading inputs: no Flutter error, the requested deep link is shown after the inputs arrive, no wrong screen in between.
- Web start with Chrome 157: normal app, whatever the speed of IndexedDB (no probe runs); Chrome 99: unsupported screen with the detected version.
- iOS 18 user agent: app usable; creating a tutor session shows the iOS app message; Whiteboard and Companion_Tools work.
- Only the WebGPU, WebCodecs and hybrid probes can run, and each only when its feature is used (a probe-call counter stays at zero for every other API, including the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation and the baseline APIs), no "IndexedDB is required" string exists in the translations, and bootstrap configures Firestore web with `persistenceEnabled: true` and `WebPersistentMultipleTabManager()` and no memory cache.
- Tutor screen open runs the video-encoder Self_Test once, and not before.
- Starting the microphone on web with a fake `record` that throws a permission error, a recognizable error and an unrecognized error: the specific message for the first two and the generic message for the third, each with a retry, draw-only mode on a denied permission, no unsupported-browser screen and no capability analytics event.
- First user-initiated semantic search on web with no hardware adapter: keyword results, one warning, no warning on the second run on the same device. An agent-initiated Tutor history search runs first on a fresh device: keyword results, no warning, flag unset, and the first user-initiated search afterwards still shows the warning once.
- Model download on web with OPFS throwing: the file is stored in Cache Storage, no message appears, and no memory store exists.
