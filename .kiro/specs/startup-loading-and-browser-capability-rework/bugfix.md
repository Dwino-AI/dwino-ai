# Bugfix Requirements Document

## Introduction

Two start-up defects in the Flutter app.

1. **Splash without a Material ancestor.** While the Route_Guard inputs load, `MainApp` draws `SplashView` in the `MaterialApp.router` `builder`, above the Navigator and therefore above any `Scaffold` or `Material`. `SplashView` contains `DwinoLogo`, which wraps its content in an `InkWell`. `InkWell` needs a `Material` ancestor, so Flutter logs "No Material widget found" and shows the red error widget until the splash is removed and the router renders. The splash is also interactive: tapping the logo calls `context.go('/')` on web while the guard is still loading. The app already shows a native splash (`flutter_native_splash`) until `runApp` runs, so an in-Flutter splash widget above the Navigator is redundant.
2. **False unsupported-browser screen on a supported browser.** On web the unsupported-browser screen is decided only by the required Capability_Probes (WebAssembly, IndexedDB, microphone API), never by the browser version, and `cfg_browser_support` is used for display only. The IndexedDB probe is capped at 80 ms, and a timeout is reported as "IndexedDB missing". IndexedDB is a baseline API that every supported browser has, so it should not be probed at all. On a cold start or a busy machine the open call can take longer than 80 ms, so a current Chrome (for example 157.0.8103.79) is sent to the unsupported-browser screen, which then lists minimum versions the user already meets. The result is computed once per run and is not re-checked.

Decisions that shape the fix:

- `SplashView` is removed. There is no loading route. The `MaterialApp.router` builder returns a `Scaffold`-based loading page in place of the router's child until the guard inputs and async start-up work are ready.
- The user agent is used only for the minimum-version gate (and to choose the platform in messages). The unsupported-browser screen is decided only by the browser name and version compared with `cfg_browser_support`. Capability_Probes never decide it.
- An unrecognized, spoofed or undeterminable browser is neither blocked nor silently allowed: it gets a dismissible, non-repeating warning.
- iOS and iPadOS browsers and Safari on macOS below 26 are not blocked. Only tutor sessions (create or open), which need WebCodecs audio encoding, are unavailable, with a message that suggests the iOS or macOS app.
- Capability_Probes and Self_Tests (including the video-encoder Self_Test) never run at start-up. They run only when the feature that needs them is used, and a failing probe shows a message specific to that feature.
- Baseline APIs that all major browsers have supported since about 2016-2017 are not probed: WebAssembly (Flutter web cannot load without it), IndexedDB, `localStorage` and `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage and Service Workers, Blob and URL, `requestAnimationFrame`. The browser version gate covers old browsers. There is no "IndexedDB is required" message, no retry for it, no in-memory fallback and no "localStorage unavailable" fallback. If a baseline API fails at runtime, normal error handling and logging apply.
- Probes remain only for: the WebGPU adapter (when a user-initiated action first triggers semantic search), WebCodecs H.264 and Opus together with the video-encoder Self_Test (when a tutor session opens), and hybrid inference availability (when used). The Local_TTS and embedder Self_Tests run when those features are used. All are lazy per feature. Nothing else is probed: the baseline APIs above, and also the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads and cross-origin isolation, because the packages that use them (`record`, `sqlite3`, onnxruntime-web) choose their own implementation.
- Microphone: no custom probe. Permission and recording go through the `record` package, and its errors are mapped: permission errors and errors we can recognize get a specific message, and every other error gets the generic microphone message.
- WebGPU is required only for semantic search in browsers. Without a hardware adapter, every search that would be semantic uses keyword search (FTS). The warning is tied to a user-initiated search, not to a screen: it is shown once per device, the first time a user-initiated action (Student search, Teacher search or any other user-initiated search UI) triggers semantic search. Agent or tool-initiated searches (for example Tutor history search tool calls) fall back to FTS silently and neither show the warning nor set the once-per-device flag.
- Model files on web use OPFS where it works and Cache Storage otherwise, chosen by catching a failure at the point of use in the model store. There is no memory fallback for model files (the spec has none). The Retrieval_Index storage is chosen by the `sqlite3` package: OPFS, else IndexedDB, and as its own last resort an in-memory database for that session. The app adds no probe, no fallback and no message, and the incremental sync rebuilds the index next time.
- Firestore on web uses its built-in persistent cache with the multi-tab manager (`persistenceEnabled` true, `webPersistentTabManager: WebPersistentMultipleTabManager()`), with no probe and no memory fallback.
- Firefox for Android has no special rule. Its versions match desktop Firefox, so the plain Firefox version rule applies.
- All new user-facing strings go through slang translations.

## Bug Analysis

### Current Behavior (Defect)

1.1 WHEN the app starts and `guardInputsProvider` is loading THEN the system builds `SplashView` (with `DwinoLogo`'s `InkWell`) in the `MaterialApp` builder with no `Material` ancestor, logs "No Material widget found", and shows a Flutter error widget until the splash is removed.

1.2 WHEN the splash is visible on web and the user taps the logo THEN the system runs `context.go('/')` from a widget that sits outside the router, while the guard inputs are still loading.

1.3 WHEN the web probe for IndexedDB (a baseline API) takes longer than 80 ms to open the database (cold start, slow disk, busy tab) on a browser that supports IndexedDB THEN the system treats the probe as failed and marks the browser as unsupported.

1.4 WHEN a required probe (WebAssembly, IndexedDB, microphone API; the first two are baseline APIs that should not be probed) reports missing for any reason, including a timeout, a missing `mediaDevices` on an insecure origin, or a blocked storage API THEN the system redirects to the unsupported-browser screen, which lists minimum versions (such as Chrome 113.0) that the user's browser (such as Chrome 157.0.8103.79) already meets, and does not re-run the probe, so the state lasts until the user reloads.

1.5 WHEN a web capability probe is slow, or fails, THEN the system has already run it at start-up, on the critical path of the route guard, instead of when the feature that needs it is about to be used.

1.6 WHEN a probe times out THEN the system records the capability as "missing" instead of "inconclusive".

1.7 WHEN microphone access fails on web THEN the system relies on a custom microphone probe that cannot tell an insecure origin, a missing `mediaDevices`, a denied permission and a missing input device apart, instead of mapping the errors of the `record` package (specific messages for permission errors and recognizable errors, the generic microphone message otherwise).

### Expected Behavior (Correct)

2.1 WHEN the app starts THEN the system SHALL NOT render any in-Flutter splash widget above the Navigator. `SplashView` SHALL be removed, and the native splash from `flutter_native_splash` SHALL remain the only splash, removed after `runApp` as today.

2.2 WHEN the first frame is drawn while asynchronous start-up work (guard inputs, configuration) is still running THEN the system SHALL return a `Scaffold`-based loading page from the `MaterialApp.router` builder in place of the router's child. The loading page SHALL have its own `Scaffold`/`Material` ancestor and SHALL NOT be a route. The system SHALL NOT log "No Material widget found" or show an error widget.

2.3 WHEN the loading page is visible THEN the system SHALL NOT show an interactive `DwinoLogo` and SHALL NOT run navigation from it. Where the loading page shows the logo, it SHALL be non-interactive.

2.3a WHEN the loading page is shown THEN the router SHALL keep the originally requested location, so deep links and the Target_Path are preserved, and SHALL evaluate its redirect again when the guard inputs arrive. The system SHALL NOT flash a wrong screen.

2.4 WHEN the app runs on web THEN the system SHALL decide the unsupported-browser screen only from the browser name and version, parsed from the user agent (or reliable browser information such as user-agent client hints when available), compared with the `cfg_browser_support` minimum versions for Chrome, Edge, Firefox and Safari. A Capability_Probe result, success, failure, or timeout, SHALL NOT influence this decision.

2.5 WHEN the system compares a browser version with a minimum version THEN it SHALL compare numerically per dot-separated segment, treat a missing segment as 0, and SHALL NOT compare lexicographically. Chrome 157.0.8103.79 SHALL pass the minimum 113.0, and Chrome 99.0 SHALL fail it.

2.6 WHEN the system parses a Chrome user agent THEN it SHALL use only the major version reliably, because Chrome's user-agent reduction sets the minor, build and patch parts to 0, and SHALL compare it with the minimum accordingly (a minimum of 113.0 passes for any 113.x.x.x).

2.7 WHEN the browser is Safari THEN the system SHALL read the version from the `Version/` token, not from the `Safari/` token. WHEN the browser is any browser on iOS or iPadOS (Chrome `CriOS`, Firefox `FxiOS`, Edge `EdgiOS`, and others), which all use the WebKit engine THEN the system SHALL take the iOS version from the user agent as the engine version, because the browser's own version token does not describe the engine, and SHALL apply the iOS rule of 2.7a.

2.7a WHEN the engine is WebKit with a version below the Safari minimum for WebCodecs audio encoding (26 in the baseline), on iOS, iPadOS or Safari on macOS THEN the system SHALL NOT show the unsupported-browser screen and SHALL NOT block the app. Only creating or opening a tutor session SHALL be unavailable. WHEN the user tries to create or open a tutor session THEN the system SHALL show a message that explains the reason and suggests downloading the iOS app (on iOS and iPadOS) or the macOS app (on macOS Safari). Every other feature SHALL keep working.

2.8 WHEN the browser is Edge (`Edg/`, `EdgA/`) or Firefox (`Firefox/`, including Firefox for Android) THEN the system SHALL compare its own version token with the Edge or Firefox minimum by one plain version rule, with no platform-specific rule. Firefox on iOS (`FxiOS/`) is WebKit and follows 2.7 and 2.7a.

2.9 WHEN the browser is not recognized, is spoofed, or cannot be determined (an empty or unusual user agent, a bot, or a browser with no usable engine token) THEN the system SHALL NOT block it and SHALL NOT silently allow it. The system SHALL show a non-blocking warning that names the recommended browsers and versions from `cfg_browser_support` and the native apps, and states that Dwino may not work properly in this browser. A Chromium-based browser that is not Chrome or Edge (Brave, Opera, Samsung Internet, Vivaldi) SHALL be compared by its `Chrome/` engine token against the Chrome minimum, and only WHEN that token is absent or unparseable SHALL the warning be shown.

2.9a WHEN the warning of 2.9 is shown THEN it SHALL be dismissible and SHALL NOT repeat: the dismissal SHALL be remembered per browser, and without a dismissal the warning SHALL show at most once per session.

2.10 WHEN a recognized browser is below the minimum (other than the WebKit case of 2.7a) THEN the system SHALL show the unsupported-browser screen with the minimum versions from `cfg_browser_support`, and the screen SHALL show the detected browser name and version.

2.11 WHEN a feature that needs one of the remaining probes is about to be used (the WebGPU adapter when a user-initiated action first triggers semantic search, WebCodecs H.264 and Opus when a tutor session opens, hybrid inference availability when used) THEN the system SHALL run the Capability_Probe for it at that moment, off the route-guard path, and SHALL cache a conclusive result for the application run. The Self_Tests SHALL run when their feature is used (Local_TTS and the embedder when first used, the video encoder when a tutor session opens). No probe and no Self_Test SHALL run at start-up or for a feature that is not in use.

2.11c WHEN the app uses the microphone, AudioWorklet, MediaRecorder, OPFS, IndexedDB for the Retrieval_Index, WebAssembly threads or cross-origin isolation THEN the system SHALL NOT run a Capability_Probe for it, SHALL NOT show a message about it before use, and SHALL NOT send an Analytics_Event capability name or result code for it. The `record`, `sqlite3` and onnxruntime-web packages SHALL choose their own implementation and thread count. IF one fails at runtime THEN normal error handling and logging SHALL apply, and for the microphone the mapping of 2.15 SHALL apply. Serving the web build with cross-origin isolation headers SHALL remain a hosting setting, with no probe and no message (Requirement 32 criterion 15).

2.11a WHEN the app uses a baseline web API (WebAssembly, IndexedDB, `localStorage`, `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage, Service Workers, Blob and URL, `requestAnimationFrame`) THEN the system SHALL NOT run a Capability_Probe for it and SHALL NOT show an "X is required" message or retry for it. The system SHALL NOT add a fallback for it (no in-memory storage, no "localStorage unavailable, applies for the run only" consent fallback). IF such an API fails at runtime THEN normal error handling and logging SHALL apply.

2.11b WHEN a tutor session opens THEN the system SHALL run the WebCodecs probe and the video-encoder Self_Test at that moment. The system SHALL NOT run them at start-up or within a time after the first frame.

2.12 WHEN a Capability_Probe fails for a feature THEN the system SHALL show a message specific to that feature (for example "tutor sessions are not supported in this browser" for WebCodecs), keep every other screen usable, and SHALL NOT show the unsupported-browser screen.

2.12a WHEN the system shows any new user-facing string of this fix (loading page text, unsupported-browser screen, unrecognized-browser warning, iOS and macOS tutor message, probe messages) THEN it SHALL come from the slang translations, with identical keys in every language file.

2.13 WHEN a Capability_Probe cannot finish THEN the system SHALL NOT use a short fixed timeout that turns a slow probe into "missing". The probe SHALL prefer feature detection that does not depend on timing (for example `VideoEncoder.isConfigSupported`, or the WebGPU adapter request), and a probe that needs an asynchronous call SHALL have a generous timeout that returns "inconclusive", never "missing".

2.14 WHEN a probe result is "inconclusive" THEN the system SHALL let the user continue to use the feature (try the real operation), SHALL treat only a real failure of that operation as failure, and SHALL NOT cache the inconclusive result as a failure.

2.15 WHEN microphone access or recording fails THEN the system SHALL map the error reported by the `record` package as follows: a permission error SHALL show the permission-denied message, an error the system can recognize (for example no input device, or an insecure context where the error makes it determinable) SHALL show its specific message, and every other error SHALL show the generic microphone message, with a retry action. The system SHALL NOT need to verify on web beforehand which errors `record` throws: it recognizes what it can and uses the generic message otherwise. The system SHALL NOT run a custom microphone probe, SHALL NOT request the permission until the user starts the feature, SHALL NOT treat "permission not yet asked" as an error, and SHALL NOT report "unsupported browser" for any of them. A permission denied SHALL keep the draw-only mode of Requirement 22 criterion 11.

2.16 WHEN a feature probe (WebGPU, WebCodecs, hybrid inference) has failed or was inconclusive THEN the system SHALL offer a retry action in the feature's message, except for the WebGPU fallback of 2.17, and SHALL run the probe again, replacing the cached result, when the user chooses it.

2.17 WHEN a user-initiated action first triggers semantic search on web and the WebGPU probe finds no hardware adapter THEN the system SHALL use keyword search (FTS) for every search that would be semantic, and SHALL show one warning that semantic search is unavailable in this browser and keyword search is used. The warning SHALL be shown once per device, the first time a user-initiated action triggers semantic search while WebGPU is unavailable (Student search, Teacher search or any other user-initiated search UI), and SHALL be remembered in the per-device settings (the spec has a per-device persistence mechanism: Requirement 4 criterion 10 and Requirement 32 criterion 14), not once per run. The warning SHALL NOT be tied to a particular screen. A search initiated by an agent or tool (for example the Tutor history search tool calls of Requirement 25 criterion 9) SHALL fall back to keyword search silently, SHALL NOT show the warning and SHALL NOT set the once-per-device flag. The search API SHALL distinguish the two cases with an origin parameter (`SearchOrigin.user | agent`). Other agent tools do not use search: the Tutor tools of Requirement 27 criterion 9 only edit Student_Memory and Session_Observations.

2.18 WHEN model files are stored on web THEN the system SHALL use OPFS where it works and Cache Storage otherwise, selected by catching a failure at the point of use in the model store, not by a probe. The system SHALL NOT add a memory fallback for model files. The Retrieval_Index SHALL use the storage chosen by the `sqlite3` package: OPFS, else IndexedDB, and as the package's own last resort an in-memory database for that session. The app code SHALL add no probe, no fallback and no message for it, and the index SHALL be rebuilt by the incremental sync the next time.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN `DwinoLogo` is shown on a screen that has a Material ancestor (app bars, login, headers) THEN the system SHALL CONTINUE TO render it unchanged and, on web, navigate to `/` when it is tapped.

3.2 WHEN the guard inputs have finished loading THEN the system SHALL CONTINUE TO show the router content for the guarded route without a flash of a wrong screen, and SHALL CONTINUE TO keep the native splash until `runApp` runs.

3.3 WHEN the browser is a known browser at or above the `cfg_browser_support` minimum THEN the system SHALL CONTINUE TO show the normal app, including on a cold start, a slow disk or a busy tab.

3.4 WHEN a feature is selected for use THEN the system SHALL CONTINUE TO use Capability_Probe results and Self_Test results, not the browser name or version (Requirement 32, criterion 2, narrowed to feature selection only).

3.5 WHEN the remaining probes (WebGPU, WebCodecs, hybrid inference) fail THEN the system SHALL CONTINUE TO treat the feature as unavailable and keep the other features usable.

3.6 WHEN the app runs on Android, iOS or macOS (native builds) THEN the system SHALL CONTINUE TO skip the browser version check and the web probes and never show the unsupported-browser screen.

3.7 WHEN `cfg_browser_support` is parsed THEN the system SHALL CONTINUE TO validate it and display its versions exactly as before.

3.8 WHEN the engine is WebKit below 26 THEN the system SHALL CONTINUE TO run every feature that does not need WebCodecs audio encoding (for example Whiteboard, Companion_Tools, settings).

3.8a WHEN the app runs on web THEN Firestore SHALL CONTINUE TO use its persistent cache with the multi-tab manager (`WebPersistentMultipleTabManager()`), now without a probe or a memory fallback (Requirement 34 criterion 1).

3.9 WHEN a Self_Test or Capability_Probe outcome is reported THEN the system SHALL CONTINUE TO send it as an Analytics_Event with feature names and result codes only (Requirement 32, criterion 16), and the result codes SHALL now include "inconclusive". The feature names SHALL be limited to the remaining probes and Self_Tests, with none for the removed probes.

## Bug Condition

```pascal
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

// Property: Fix Checking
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

// Property: Preservation Checking
FOR ALL X WHERE NOT isBugCondition_Splash(X) AND NOT isBugCondition_Browser(X) AND NOT isBugCondition_Probe(X) DO
  ASSERT F(X) = F'(X)
END FOR
```

Counterexamples: starting the app in debug logs the `_InkResponseStateWidget` error with ancestors `InkWell, DwinoLogo, Center, ColoredBox, SplashView, Positioned, Stack, ... ScaffoldMessenger`; `SupportMatrix.evaluate` on a snapshot where `Probe.indexedDb` is false only because `_capped` returned `false` after 80 ms, with user agent Chrome 157.0.8103.79. Comparing "99.0" with "113.0" as strings would pass 99 as higher, so the numeric comparison is a required property.


## Concerns and Contradictions With the Main Spec

Items 1 to 3 and 5 to 10 of the earlier list are resolved by the user decisions below. The main spec (`dwino-ai-platform/requirements.md`) has been updated: Requirement 3 criterion 18 (loading page), Requirement 23 criterion 6, and Requirement 32 criteria 1, 2, 4, 4a, 6, 6a, 7, 7a, 8, 16 and 17, and Requirement 34 criterion 1 (Firestore web cache; the user's "24.1" is criterion 1 of Requirement 34 in the current numbering). `design.md` and `tasks.md` have not been changed and need a follow-up.

### Resolved

- **Requirement 32.2 (no user agent).** Resolved: the user agent is allowed only for the minimum-version gate, the unrecognized-browser warning and the platform choice in messages. Never for feature selection.
- **Probes at start (32.1) and the version-only gate (32.6).** Resolved: probes are lazy, and the gate uses only the version.
- **iOS browsers and the Safari 26 baseline.** Resolved: iOS and Safari below 26 are not blocked. Only tutor sessions are unavailable, with a message that suggests the iOS or macOS app (2.7a).
- **Firefox for Android.** Resolved: no special rule. Plain Firefox version rule (2.8). The "name-plus-platform" concern is removed.
- **Self_Test cost (32.8).** Resolved: the video-encoder Self_Test runs when the Tutor screen or a session opens (2.11b). Other Self_Tests run when their feature is first used.
- **Baseline APIs (IndexedDB, WebAssembly, localStorage and others).** Resolved: not probed, no "X is required" message, no retry, no in-memory or localStorage fallback. Normal error handling and logging apply if one fails (2.11a). This replaces the earlier decision of an "IndexedDB is required" message.
- **Unknown or spoofed browsers.** Resolved: a dismissible, non-repeating warning (2.9, 2.9a), not a block and not silent.
- **Loading state through the router.** Resolved: no loading route. The builder returns a `Scaffold` loading page, and the router keeps the requested location and re-evaluates its redirect (2.2, 2.3a).
- **Microphone probe without the permission prompt.** Resolved as a documented browser limit: "permission not yet asked" until the first user-triggered capture (2.15).

### Open follow-ups

1. **`design.md` line 751** says probes finish in under 100 ms and run as fast checks. Replace with lazy probes with no short timeout for newer or runtime-dependent features only. Remove the IndexedDB and WebAssembly probes and the app's own in-memory fallback of the Retrieval_Index storage (`design.md` lines 33 and 783: "OPFS, else IndexedDB, else memory"; say instead that the `sqlite3` package picks OPFS, else IndexedDB, else its own in-memory database for the session, and the app adds no fallback, probe or message) and the "IndexedDB is required" message design.
2. **Firestore persistence and other storage.** Set Firestore web to `persistenceEnabled` true with `webPersistentTabManager: WebPersistentMultipleTabManager()` and no probe, memory fallback or IndexedDB message. Remote Config cache and consent storage have no `localStorage` fallback or probe. Also update the Self_Test text and `tasks.md` task 3.9 and the probe tasks (lines 102 and 119 to 125) of this fix.
3. **User agent reliability.** The user agent can be spoofed, reduced (Chrome) or absent. This is acceptable because the gate is a courtesy, and undeterminable browsers get the warning, not a block. Where available, `navigator.userAgentData` gives a more reliable Chrome and Edge major version. Firefox and Safari do not send it, so a user-agent parser is still needed.

4. **Unknown Chromium browsers** are compared by their `Chrome/` token. Browsers that send no usable token reach features that then fail with a feature-specific message, after the warning. This is the accepted trade-off.
5. **Design and tasks for the probe decisions** (`design.md`, `tasks.md`): remove the probe code, messages, capability ids and analytics result codes for the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads and cross-origin isolation, and the six-outcome microphone probe. Add the `record` error mapping (specific messages for permission and recognizable errors, generic otherwise), the lazy WebGPU probe with the once-per-device keyword-search warning for user-initiated searches only (`SearchOrigin.user | agent`), the OPFS-to-Cache-Storage try/catch in the model store, and the slang keys for the new and removed messages.
6. **Suggestion, not changed:** the search filter label "Tool results" (slang key `search.kindCompanion`) is vague for students. Consider "Quizzes and translations" or "Study tools". Not part of this fix.
