# Implementation Plan

Requirement numbers (1.x, 2.x, 3.x) refer to `bugfix.md` in this spec. Design properties refer to `design.md` in this spec (Properties 1 to 6: loading page, browser gate, lazy probes, preservation, microphone errors, keyword fallback). Task labels use the design numbers. Commit after each sub-task, as in the main plan. Run `./gen.sh` after changing annotated code or slang files, and never edit `app/lib/generated/` by hand.

- [x] 1. Write bug condition exploration test
  - **Property 1: Bug Condition** - Splash without Material, probe-decided unsupported browser, eager and timing-dependent probes (exercises design Properties 1, 2 and 3)
  - **CRITICAL**: This test MUST FAIL on unfixed code. Failure confirms the bug exists
  - **DO NOT attempt to fix the test or the code when it fails**
  - **NOTE**: The test encodes the expected behavior, so it validates the fix when it passes after implementation
  - **GOAL**: Surface counterexamples for `isBugCondition_Splash`, `isBugCondition_Browser` and `isBugCondition_Probe`
  - **Scoped PBT Approach**: The bugs are deterministic, so scope each property to the concrete failing inputs below. Drive the app only through its rendered result, provider overrides and a fake web probe runner, so the same test file compiles before and after the fix (the only edits allowed after the fix are renames of override providers)
  - Put the tests in `app/test/features/system/startup_bugfix_exploration_test.dart` and `app/test/core/capability/browser_gate_exploration_test.dart`
  - Splash case: pump `MainApp` with `guardInputsProvider` overridden to `loading: true`. Assert that no exception is reported (no "No Material widget found") and that no `InkWell` or `DwinoLogo` is in the tree. Tap the logo area and assert no navigation happens (`isBugCondition_Splash`)
  - Browser case: user agent Chrome 157.0.8103.79, `cfg_browser_support` minimum Chrome 113.0, fake probe runner where every probe the code requests times out (the test must not reference a probe or feature id that the fix removes, so it compiles before and after). Assert the unsupported-browser screen is not shown. Repeat with a fake probe runner that reports every probe as unavailable (`isBugCondition_Browser`)
  - Browser case, true positive: Chrome 99.0 with every probe passing. Assert the unsupported-browser screen is shown and names Chrome 99.0 (guards against a lexicographic comparison)
  - Probe case: count calls of the fake probe runner and Self_Test runner during `bootstrap` and the first frames. Assert zero calls before any feature is used (`isBugCondition_Probe`)
  - Run the tests on UNFIXED code
  - **EXPECTED OUTCOME**: Tests FAIL (this is correct, it proves the bug exists)
  - Document the counterexamples (for example "Chrome 157.0.8103.79 with timed-out probes shows the unsupported-browser screen", "`InkWell` ancestors `DwinoLogo, SplashView, Stack` and no `Material`", "probes run at start-up")
  - Mark the task complete when the tests are written, run, and the failures are documented
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6_

- [x] 2. Write preservation property tests (BEFORE implementing the fix)
  - **Property 4: Preservation** - Unaffected inputs behave as before
  - **IMPORTANT**: Follow the observation-first methodology
  - Observe on UNFIXED code, then write tests that assert the observed behavior for inputs where none of the three bug conditions holds
  - Observe and test `resolveRedirect` for generated non-loading `GuardInputs` and paths. Property: result equals a golden route table captured from the unfixed code (3.2). Put it in `app/test/core/routing/route_guard_preservation_test.dart`
  - Observe and test `DwinoLogo` inside a `Scaffold`: golden unchanged, and on web a tap navigates to `/` (3.1)
  - Observe and test `cfg_browser_support` parsing and display: the shared JSON vectors in `shared/` give the same parsed values and the same `SupportMatrix.minimumVersions` (3.7)
  - Observe and test feature selection: for generated probe and Self_Test snapshots, `SupportMatrix` feature states and the selected fallback are unchanged, and the user agent is not an input (3.4, 3.5)
  - Observe and test the Self_Test judges (`self_test_judges.dart`) and the 7-day result cache: outputs unchanged for generated inputs (3.4)
  - Observe and test native builds: the browser check and web probes are skipped and the unsupported-browser screen is never shown (3.6)
  - Observe and test Firestore web settings: `persistenceEnabled` true with `WebPersistentMultipleTabManager` (3.8a)
  - Observe and test analytics: `capability_probe` and `self_test` events carry only feature names and result codes (3.9)
  - Observe and test a known browser above the minimum with all probes passing: the normal app is shown (3.3)
  - Run the tests on UNFIXED code
  - **EXPECTED OUTCOME**: Tests PASS (this confirms the baseline behavior to preserve)
  - Mark the task complete when the tests are written, run, and passing on unfixed code
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8a, 3.9_

- [x] 3. Fix for the loading splash, the probe-decided browser gate and eager probes

  - [x] 3.1 Replace the splash with a Scaffold loading page
    - Delete `SplashView` from `app/lib/features/system/system_pages.dart` and its use in `app/lib/app.dart`
    - Add `LoadingPage` in `app/lib/features/system/loading_page.dart`: a `Scaffold` with token colors, a non-interactive `CircularProgressIndicator`, an optional non-interactive logo (not `DwinoLogo`), and the slang label `common.loading`. No `InkWell`, no navigation, not a route
    - In the `MaterialApp.router` builder return `LoadingPage` in place of `child` while `guardInputs.loading`, keep `FocusTraversalGroup` and `UpdateBanner`, and add `BrowserWarningBanner` above it (task 3.5)
    - Remove `ref.watch(capabilityStartupProvider)` and `ref.watch(hybridStartupProvider)` from `MainApp` (the providers are deleted in task 3.6). Keep the credit recovery, telemetry sync, index sync and deletion resume watches
    - Confirm the router `refreshListenable` re-runs the redirect when the guard inputs change, and add it if it is missing. `resolveRedirect` returns `null` while `loading` is true. Do not add a `/loading` path
    - _Bug_Condition: isBugCondition_Splash(X) where X.guardInputsLoading AND NOT hasMaterialAncestor(X.loadingWidget)_
    - _Expected_Behavior: Property 1 of design.md: LoadingPage with its own Scaffold, no error, no navigation, requested location kept_
    - _Preservation: 3.1 DwinoLogo on screens with a Material ancestor, 3.2 guarded route without a flash_
    - _Requirements: 2.1, 2.2, 2.3, 2.3a, 3.1, 3.2_

  - [x] 3.2 Add the pure browser parser, `compareVersions` and `evaluateBrowser`
    - Create `app/lib/core/capability/browser/` with `browser_info.dart`, `browser_parser.dart`, `version_compare.dart` and `browser_verdict.dart`, all plain Dart with no framework imports
    - `compareVersions`: split on `.`, compare integer segments, treat a missing segment as 0, never compare strings. For Chrome and Edge compare by major only when the minimum minor part is 0 (reduced user agent)
    - `parseBrowser`: Edge (`Edg/`, `EdgA/`), Firefox (`Firefox/`, including Android), Chromium (`Chrome/`, major from `userAgentData` when present), Safari (`Version/`, never `Safari/`), iOS and iPadOS browsers (`CriOS`, `FxiOS`, `EdgiOS` and others) by the iOS version from `OS x_y`, everything else `unknown`. It never throws
    - `evaluateBrowser(BrowserInfo, BrowserSupportConfig)` returns `supported`, `unsupported(browser, version)`, `webkitTutorUnavailable(platform)` or `unknown`. It takes no probe input. `unknown` is never `unsupported`
    - _Bug_Condition: isBugCondition_Browser(X) where showsUnsupportedPage(X) <> isBelowMinimum(parseBrowser(X.userAgent), X.minVersions)_
    - _Expected_Behavior: Property 2 of design.md: the gate depends only on browser name and version_
    - _Preservation: 3.7 cfg_browser_support parsing, 3.8 WebKit below 26 keeps other features_
    - _Requirements: 2.4, 2.5, 2.6, 2.7, 2.7a, 2.8, 2.9, 2.10, 3.7, 3.8_

  - [x] 3.3 Add the web adapter and `browserVerdictProvider`
    - Add `browser_info_web.dart` (reads `navigator.userAgent`, `userAgentData` and `maxTouchPoints`) and `browser_info_stub.dart` (native returns `supported`, so no web code runs on native)
    - Add `browserVerdictProvider`, watching the effective `browserSupport` section so a Remote_Config update recomputes it
    - Feed the `unsupportedBrowser` guard input from the verdict being `unsupported`, not from `SupportMatrix`
    - Update the unsupported-browser page to show the detected browser name and version and the minimums from `SupportMatrix.minimumVersions`
    - _Bug_Condition: isBugCondition_Browser(X)_
    - _Expected_Behavior: expectedBehavior from design.md Property 2_
    - _Preservation: 3.3 known browser at or above the minimum shows the normal app, 3.6 native skips the check_
    - _Requirements: 2.4, 2.10, 3.3, 3.6_

  - [x] 3.4 Show the tutor-unavailable message for WebKit below 26
    - New-session and open-session entry points read `browserVerdictProvider`. For `webkitTutorUnavailable` they show the slang message with an iOS app suggestion (iOS, iPadOS) or a macOS app suggestion (Safari on macOS) and do not start the session
    - Whiteboard, Companion_Tools and settings stay usable on the same browser
    - _Bug_Condition: isBugCondition_Browser(X) for WebKit engine below 26_
    - _Expected_Behavior: tutor sessions unavailable with an app suggestion, no block_
    - _Preservation: 3.8 every feature that does not need WebCodecs audio encoding keeps working_
    - _Requirements: 2.7, 2.7a, 3.8_

  - [x] 3.5 Add the unknown-browser warning banner
    - Add `BrowserWarningBanner` in `features/system/`: for an `unknown` verdict it names the recommended browsers and versions from `cfg_browser_support` and the native apps, and says Dwino may not work properly
    - Dismissible. The dismissal is stored per browser (user agent hash) in `SharedPreferences`. Without a dismissal it shows at most once per session. It never blocks
    - _Bug_Condition: isBugCondition_Browser(X) where parseBrowser(X.userAgent) is unknown_
    - _Expected_Behavior: warning, not a block and not silent_
    - _Preservation: 3.3 known browsers never see the banner_
    - _Requirements: 2.9, 2.9a, 3.3_

  - [x] 3.6 Remove probe-based gating and make probes lazy
    - In `support_matrix.dart` remove `requiredOnWeb`, `missingRequired` and `MatrixResult.unsupportedBrowser`. Keep `minimumVersions` and the per-feature `states`
    - Delete `unsupportedBrowserProvider`, `CapabilityController.start()` and `capabilityStartupProvider` from `capability_providers.dart`
    - Add `ProbeResult` (`available`, `unavailable(reason)`, `inconclusive(reason)`) and `FeatureState.inconclusive`
    - Add `CapabilityController.ensure(Feature)`: run the probes, then the Self_Test, cache a conclusive result for the run, keep the 7-day Self_Test cache, share concurrent calls, never cache `inconclusive`. Add `retry(Feature)` that drops the cached result and runs `ensure` again
    - Call `ensure` at the point of use: Tutor screen or session open (`videoEncoder`, `vad`, `turnDetector`), first Local_TTS, first semantic search of any origin (`retrieval`, see task 3.11) and the first hybrid call. Do not call it for the microphone, the Retrieval_Index storage, a model download, baseline APIs or before Firestore operations
    - Send `capability_probe` and `self_test` events with the new result code `inconclusive`, feature names and codes only
    - _Bug_Condition: isBugCondition_Probe(X) where X.ranAtStartup OR (X.timedOut AND X.reportedMissing)_
    - _Expected_Behavior: Property 3 of design.md: probes run only on use, timeout is inconclusive_
    - _Preservation: 3.4 feature selection from probes and Self_Tests, 3.5 optional probe failures, 3.9 analytics_
    - _Requirements: 2.11, 2.11c, 2.12, 2.14, 2.16, 3.4, 3.5, 3.9_

  - [x] 3.7 Replace timing-based web probes with the three remaining probes
    - In `platform_specific_probes_web.dart` keep only WebGPU, WebCodecs H.264 and Opus, and hybrid availability. Delete the WebAssembly, IndexedDB, Cache Storage, `isSecureContext`, `navigator.mediaDevices`, WebAssembly threads, cross-origin isolation, AudioWorklet, MediaRecorder and OPFS probes, the six-outcome microphone probe, their `Probe` enum entries, capability ids, messages and analytics names, and replace `_capped(...)`
    - WebCodecs uses `VideoEncoder.isConfigSupported` and `AudioEncoder.isConfigSupported` for the exact configuration. WebGPU uses `navigator.gpu.requestAdapter()`: a missing `gpu`, a `null` adapter or `isFallbackAdapter` true is `unavailable('noHardwareAdapter')`, and a 10 s timeout returns `inconclusive`, never `unavailable`
    - After `inconclusive` let the user try the real operation and count only a real failure of that operation as a failure
    - _Bug_Condition: isBugCondition_Probe(X) where X.timedOut AND X.reportedMissing_
    - _Expected_Behavior: Property 3 of design.md_
    - _Preservation: 3.5 the remaining probes keep making only their feature unavailable_
    - _Requirements: 2.11c, 2.13, 2.14, 3.5_

  - [x] 3.8 Add feature-specific messages with retry and run the encoder Self_Test on open
    - Add `FeatureUnavailableNotice(feature, reason)` that shows the feature message (slang) and a Retry button that calls `retry`. Use it only for the web video encoder (including its `inconclusive` state), hybrid and Local_TTS. It is not used for the microphone (task 3.10), the WebGPU fallback (task 3.11), OPFS or any baseline API, and it never shows the unsupported-browser screen
    - Run the video-encoder Self_Test when the Tutor screen or a session opens, not after a delay from the first frame, and not earlier
    - _Bug_Condition: isBugCondition_Probe(X)_
    - _Expected_Behavior: feature-specific message with retry, other screens usable_
    - _Preservation: 3.5, 3.9_
    - _Requirements: 2.11b, 2.12, 2.16, 3.5_

  - [x] 3.9 Remove the baseline-API probes and the memory storage fallbacks
    - Firestore (web): in `_configureFirestore` set `Settings(persistenceEnabled: true, webPersistentTabManager: WebPersistentMultipleTabManager())` and fix the comment that says the SDK falls back to memory. No probe, no memory cache, no IndexedDB message, no pre-use capability check in the repositories
    - Retrieval_Index (web): the `sqlite3` package (through `sqlite_async`) chooses OPFS, else IndexedDB, and as its own last resort an in-memory database for that session. No `ensure`, no probe, no message and no app fallback; the incremental sync rebuilds the index next time. Remove the app's own "else memory" wording and code, and any wording that makes OPFS depend on a probe, in `sqlite_retrieval_index.dart`, `retrieval_index.dart` and `index_storage_web.dart`
    - Model store (web): add `FallbackModelStore` over `OpfsModelStore` and `CacheStorageModelStore`. A write goes to OPFS and, when that call throws, to Cache Storage. A read looks in OPFS and then in Cache Storage. No probe, no capability id, no message, no analytics event and no cached verdict. Delete the model store memory fallback and the `ensure(opfs)` call. When both stores fail the download card shows its error and retry
    - Remote_Config cache and consent storage: use `SharedPreferences` only. Remove any `localStorage` probe or fallback and the "applies for the run only" consent fallback
    - Delete `StorageUnavailable`, `IndexedDbRequiredNotice`, `ensure(indexedDb)` and the `indexedDb`, WebAssembly, Cache Storage and OPFS capability ids, with their tests. If a baseline API fails at runtime, normal error handling and logging apply
    - Leave cross-origin isolation headers as a hosting setting in `firebase.json`, with no client code
    - _Bug_Condition: isBugCondition_Probe(X) for a baseline API probed or given a fallback_
    - _Expected_Behavior: no probe, message, retry or fallback for baseline APIs; model files use OPFS then Cache Storage_
    - _Preservation: 3.6 native storage unchanged, 3.5 other features unaffected, 3.8a Firestore persistent multi-tab cache_
    - _Requirements: 2.11a, 2.11c, 2.18, 3.5, 3.6, 3.8a_

  - [x] 3.10 Map microphone errors from `record` to specific messages or the generic message
    - Delete the custom microphone probe code. The voice controller calls `record` (`hasPermission()`, then the stream) only when the user starts the microphone. It calls no `ensure` and reads neither `isSecureContext` nor `navigator.mediaDevices`
    - Add the pure `mapMicrophoneError(Object error) -> MicrophoneError` in `app/lib/features/tutor/voice/`. It never throws and returns `permissionDenied` (`hasPermission()` false or an error naming a denied permission), `noInputDevice`, `insecureContext` (only when the error itself names a security failure) or `other` (everything else, including any error we cannot recognize). "Permission not yet asked" is not an error
    - Show one message per result (specific for permission errors and recognized errors, the generic microphone message otherwise) with a Retry that starts the recorder again: `turn.permissionDenied` (with `turn.permissionAction` and the draw-only mode of Requirement 22 criterion 11), `turn.micNoInputDevice`, `turn.micInsecureContext` or `turn.micOther` (replaces `turn.micFailed`), plus `turn.micRetry`. No result shows the unsupported-browser screen or sends a capability event
    - No web verification of what `record` throws is needed (main design Open Item 19 is resolved): recognize what we can, and map everything else, including an undeterminable insecure context, to `other`
    - _Bug_Condition: microphone failure reported through a custom probe instead of the `record` error_
    - _Expected_Behavior: Property 5 of design.md_
    - _Requirements: 2.11c, 2.15_

  - [x] 3.11 Fall back to keyword search without WebGPU and warn once per device
    - Add `enum SearchOrigin { user, agent }` and a required `origin` parameter on `SearchService.search` (`app/lib/core/data/` or the search feature). Student search, Teacher search and any other user-initiated search UI pass `user`. Agent or tool calls (Tutor `search_session_observations`) pass `agent`. On web `ensure(retrieval)` runs the WebGPU probe and then the embedder Self_Test when the first semantic search runs, whatever its origin. Native runs `embedderSupported`
    - When the result is `unavailable`, `retrieval` takes the `lexicalIndex` fallback: the search screen does not offer the embedding model and every search that would be semantic, whatever its origin (Student search, Tutor `search_session_observations`, Teacher search), runs the FTS query. When it is `inconclusive`, the embedder is tried and a real failure falls back to FTS for that query
    - Add `semanticFallbackWarningSeen` (`SharedPreferences` key `device.semanticFallbackWarningSeen.v1`, default false) and `markSemanticFallbackWarningSeen()` to `DevicePreferences` in `app/lib/core/state/device_preferences.dart`, next to `nativeAppHintSeen`
    - A search with `SearchOrigin.user` shows `search.semanticUnavailableWebGpu` when the result is `unavailable` and the flag is false, then sets the flag. The warning is not tied to a screen and has no Retry. A search with `SearchOrigin.agent` shows nothing and never sets the flag
    - _Bug_Condition: isBugCondition_Probe(X) for the WebGPU probe_
    - _Expected_Behavior: Property 6 of design.md_
    - _Preservation: 3.5 other features stay usable_
    - _Requirements: 2.11, 2.16, 2.17, 3.5_

  - [x] 3.12 Add slang keys and keep translation parity
    - Add keys under `system`, `capability`, `turn` and `search` in `app/lib/i18n/en.i18n.json`: `common.loading`, detected browser name and version, unknown-browser warning (title, body, dismiss), `capability.tutorUnavailableIos`, `capability.tutorUnavailableMacos`, `capability.fallbackHybrid`, `capability.videoEncoderInconclusive`, `capability.hybridInconclusive`, `capability.retry`, the microphone messages from `mapMicrophoneError` (`turn.micNoInputDevice`, `turn.micInsecureContext`, `turn.micOther` in place of `turn.micFailed`, `turn.micRetry`; `turn.permissionDenied` and `turn.permissionAction` stay) and the WebGPU warning `search.semanticUnavailableWebGpu`
    - Delete the old microphone probe keys (microphone API, `mediaDevices` and the other probe messages) and add no key for the microphone probe, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads, cross-origin isolation, IndexedDB, `localStorage` or consent-storage messages. Delete any that exist
    - Add the same keys to every other language file, regenerate with `./gen.sh`, and run `dart run tool/check_translations.dart`
    - No user-facing string of this fix is hard-coded
    - _Requirements: 2.12a_

  - [x] 3.13 Write unit tests for the pure browser logic
    - `compareVersions`: missing segments, leading zeros, `99.0` versus `113.0`, `113` versus `113.0`, `157.0.8103.79` versus `113.0`
    - `parseBrowser` on real user agents: Chrome (reduced), Edge desktop and Android, Firefox desktop, Android and `FxiOS`, Safari macOS (`Version/`), iPhone and iPad Safari, `CriOS`, `EdgiOS`, Brave, Opera, Samsung Internet, an empty string and a bot
    - `evaluateBrowser`: every verdict, including WebKit 18 on iOS, WebKit 26, and Chromium without a `Chrome/` token
    - Put the tests in `app/test/core/capability/browser/`
    - _Requirements: 2.5, 2.6, 2.7, 2.7a, 2.8, 2.9, 2.10_

  - [x] 3.14 Write property tests for `compareVersions` and `evaluateBrowser`
    - **Property 2: Bug Condition** - Browser gate depends only on name and version
    - Property: for any pair of version strings, `compareVersions` agrees with segment-wise integer comparison, is antisymmetric and transitive, and treats `a` and `a.0` as equal
    - Property: for any generated Chrome user agent with major `m`, `evaluateBrowser` is `unsupported` iff `m < min`, for any probe snapshot (probe results are not an input to the function)
    - Property: for any generated user agent string, including random bytes, `parseBrowser` never throws and an `unknown` result never yields `unsupported`
    - Property: for any generated iOS user agent below the WebKit minimum, the verdict is `webkitTutorUnavailable`, never `unsupported`
    - **Validates: Requirements 2.4, 2.5, 2.6, 2.7, 2.7a, 2.9, 2.10**
    - _Requirements: 2.4, 2.5, 2.6, 2.7, 2.7a, 2.9, 2.10_

  - [x] 3.15 Write property test for the loading guard
    - **Property 1: Bug Condition** - Loading page has a Material ancestor and is inert
    - Property: for any generated `GuardInputs` with `loading` true and any requested path, `resolveRedirect` returns `null`, and after the inputs become ready it returns the same result as with those inputs from the start
    - **Validates: Requirements 2.3a, 3.2**
    - _Requirements: 2.3a, 3.2_

  - [x] 3.16 Write property test for lazy probes and inconclusive results
    - **Property 3: Bug Condition** - Probes are lazy, scoped and never time out into "missing"
    - Fake probe runner and clock. Property: for any probe outcome timeline, a timeout produces `inconclusive`, never `unavailable`, and no probe runs unless `ensure` was called
    - `ensure`: concurrent calls share one future, `inconclusive` is not cached, `retry` replaces the cached result, a conclusive result is cached for the run
    - Counting test: no probe and no Self_Test run during `bootstrap` and the first frames, the video-encoder Self_Test runs once when the Tutor screen opens and not before
    - WebGPU probe with a fake `navigator.gpu`: no `gpu`, a `null` adapter, a fallback adapter (`unavailable`), a hardware adapter (`available`) and a never-completing call (`inconclusive` after the timeout)
    - The `Probe` enum holds only `webGpu`, `webCodecsVideoH264`, `webCodecsAudioOpus`, `hybrid` and the native queries. After an `inconclusive` result the real operation is attempted, and only its failure marks the feature failed
    - **Validates: Requirements 2.11, 2.11b, 2.11c, 2.13, 2.14, 2.16**
    - _Requirements: 2.11, 2.11b, 2.11c, 2.13, 2.14, 2.16_

  - [x] 3.17 Write property test for `mapMicrophoneError`
    - **Property 5: Bug Condition** - Microphone errors map to a specific or the generic message
    - Property: for any error generated from known browser and OS error names (`NotAllowedError`, `NotFoundError`, `SecurityError`), unknown names and arbitrary strings, `mapMicrophoneError` returns exactly one of `permissionDenied`, the recognized `noInputDevice` or `insecureContext`, or the generic `other`, never throws, returns `insecureContext` only for an error that names a security failure, and returns `other` for an unrecognized error
    - Examples: a denied permission, a missing device, a security failure, an unknown error name and an arbitrary string map to `permissionDenied`, `noInputDevice`, `insecureContext`, `other` and `other`
    - Widget test with a fake `record` that throws a permission error, a recognizable error and an unrecognized error: the specific message for the first two and the generic message for the third, each with a Retry, draw-only mode on a denied permission, no unsupported-browser screen, no capability analytics event, and no `ensure` or probe call on the microphone start path
    - **Validates: Requirements 2.15**
    - _Requirements: 2.11c, 2.15_

  - [x] 3.18 Write tests for the keyword fallback, the once-per-device warning and the model store
    - **Property 6: Bug Condition** - Keyword fallback, once-per-device warning and storage choice
    - Property: for any WebGPU probe result, `DevicePreferences` state and `SearchOrigin` (`user`, `agent`) and caller (Student, Tutor history, Teacher), a search runs as keyword search exactly when the probe is `unavailable`; the warning is shown exactly when the origin is `user`, the probe is `unavailable` and `semanticFallbackWarningSeen` is false, and the flag is then set, so a later run shows none; an `agent` search never shows it and never sets the flag, even when it runs first; `inconclusive` shows no warning and tries the embedder
    - `DevicePreferences`: `semanticFallbackWarningSeen` defaults to false, persists under `device.semanticFallbackWarningSeen.v1`, and `markSemanticFallbackWarningSeen()` sets it
    - Example: an agent-initiated Tutor history search runs first on a fresh device and shows no warning and leaves the flag false; the first user-initiated search afterwards shows the warning once
    - `FallbackModelStore` with a fake OPFS store that throws: the write lands in Cache Storage, a read finds it, no probe is called, there is no memory store, and when both stores throw the error reaches the download card
    - Retrieval_Index (web): a source check that the app code opens the index only through `sqlite_async`/`sqlite3` and contains no in-memory database fallback, probe, `ensure` call or message of its own (the package's own last-resort in-memory database is accepted)
    - **Validates: Requirements 2.17, 2.18**
    - _Requirements: 2.17, 2.18_

  - [x] 3.19 Write widget tests for the loading page and the browser screens
    - `LoadingPage` has a `Scaffold`, no `InkWell`, no `DwinoLogo`, and no tap target
    - Pump `MainApp` with `guardInputsProvider` loading, then ready: no Flutter error is reported and no text "No Material widget found" is logged, the deep link is shown after the inputs arrive, and no other route shows in between
    - Unsupported-browser page shows the detected name and version. Warning banner: dismissal is remembered per browser and it shows once per session without a dismissal. WebKit below 26: creating or opening a tutor session shows the iOS or macOS app message while the Whiteboard and Companion_Tools open
    - _Requirements: 2.2, 2.3, 2.3a, 2.7a, 2.9a, 2.10_

  - [x] 3.20 Write the regression test for the two original bugs
    - Put it in `app/test/regression/splash_and_browser_gate_regression_test.dart` and keep it permanently
    - Bug 1: pump `MainApp` with loading guard inputs and assert that no exception is reported and no widget error is built. Assert it fails if `SplashView` or an `InkWell` without a `Material` is reintroduced above the Navigator
    - Bug 2: user agent Chrome 157.0.8103.79, minimum Chrome 113.0, probes slower than 80 ms or timed out, insecure origin without `mediaDevices`: the normal app is shown and the unsupported-browser screen is not. Chrome 99.0: the unsupported-browser screen names Chrome 99.0
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 2.2, 2.4, 2.5, 3.3_

  - [x] 3.21 Verify bug condition exploration test now passes
    - **Property 1: Expected Behavior** - Loading page, version-only gate, lazy probes (design Properties 1, 2 and 3)
    - **IMPORTANT**: Re-run the SAME tests from task 1. Do NOT write new tests
    - The tests from task 1 encode the expected behavior. When they pass, the expected behavior is satisfied
    - **EXPECTED OUTCOME**: Tests PASS (confirms the bug is fixed)
    - Also run the tests of tasks 3.14 to 3.18, which cover Properties 1 to 3, 5 and 6
    - _Requirements: 2.1, 2.2, 2.3, 2.3a, 2.4, 2.5, 2.9, 2.10, 2.11, 2.13, 2.15, 2.17, 2.18_

  - [x] 3.22 Verify preservation tests still pass
    - **Property 4: Preservation** - Unaffected inputs behave as before
    - **IMPORTANT**: Re-run the SAME tests from task 2. Do NOT write new tests
    - **EXPECTED OUTCOME**: Tests PASS (confirms no regressions)
    - Confirm `flutter analyze`, `flutter test`, `dart run tool/check_translations.dart` and the `git diff --exit-code -- lib/generated` check pass
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.8a, 3.9_

  - [x] 3.23 Write a static test for removed capability entries
    - Put it in `app/test/static/`. Assert that the `Probe` enum, the capability feature ids and the analytics feature names contain no `indexedDb`, `webAssembly`, `wasmThreads`, `crossOriginIsolated`, `audioWorklet`, `mediaRecorder`, `originPrivateFileSystem`, `cacheStorage`, `localStorage` or microphone entry
    - Assert that `en.i18n.json` and every other language file contain no key about those entries, including IndexedDB-required, storage-unavailable, `localStorage`, "applies for the run only" and the old microphone probe messages
    - Assert that no source under `app/lib` references `IndexedDbRequiredNotice`, `StorageUnavailable` or `ensure(indexedDb)`, and that no `ensure` call exists for the microphone, OPFS or the Retrieval_Index storage, and that no app source under `app/lib` opens an in-memory database or adds a fallback for the Retrieval_Index (the `sqlite3` package's own last resort is accepted)
    - _Requirements: 2.11a, 2.11c_

  - [x] 3.24 Write a Firestore settings check test
    - Assert that the web Firestore settings have `persistenceEnabled` true and `WebPersistentMultipleTabManager`, no memory cache, and that no capability probe runs before the first Firestore operation
    - _Requirements: 2.11a, 3.8a_

- [x] 4. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.
