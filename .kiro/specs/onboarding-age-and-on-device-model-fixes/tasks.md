# Implementation Plan

Run Flutter commands from `app/`. Run the exploration and preservation tests on the UNFIXED code first. Never edit `app/lib/generated/` by hand. Do not change the user's uncommitted values in `app/assets/config/config_default.json` (Consent_Age 13, hybrid inference flag on); no task below edits that file.

- [x] 1. Write bug condition exploration tests
  - **Property 1: Bug Condition** - Age, update check, model feature status, verification and copies (issues A to G)
  - **CRITICAL**: These tests MUST FAIL on unfixed code. Failure confirms the bugs exist.
  - **DO NOT attempt to fix the tests or the code when they fail**
  - **NOTE**: The tests encode the expected behavior and validate the fix when they pass after task 3
  - **GOAL**: Surface counterexamples that confirm or refute the root causes R1 to R6 of the design
  - **Scoped PBT Approach**: Scope each property to the concrete failing inputs listed below
  - A: `ageBand(birthYear 2013, birthMonth 10, now Nov 2026, minimumAge 13)` expects not `belowMinimum`; born Nov 2013 expects age 12 (needs a throwaway adapter on the old year-only function)
  - B: `deployedBuildChanged` with two different HTML bodies expects false; the version URL resolved on route `/a/b` expects `/version.json`
  - C: probes available, embedding file missing, Self_Test case throwing `embedding_model_not_installed`: expect `needsDownload`, observe `unavailable` and the result cached
  - C (delegate): fake capability query that supports only the GPU delegate; `MediapipeTextEmbedder.open` without a delegate expects success
  - E: store with the Phonon file installed and `pathOf` null; `localTtsOpener` expects an opened voice, observe `local_tts_not_installed`; `retry` expects a checking state and a report
  - F: a new `WebHybridBridge` expects status `unknown` before `refresh`, observe `HybridUnsupported`
  - D: browser test (`flutter test --platform chrome` or a manual run) that measures the longest main-thread task while a 32 MB file is verified; log read, hash, commit and manifest timings of the 2.3 MB VAD file in `flutter run` and `flutter run --release` (no fix needed for the timings, they feed design section V7)
  - G: count model-sized `Uint8List` allocations in `embedder_providers` with a fake store
  - Run on UNFIXED code. **EXPECTED OUTCOME**: tests FAIL (this proves the bugs exist)
  - Document the counterexamples (for example "born Oct 2013, Nov 2026: age 12") and update design section "Hypothesized Root Cause" if one is refuted
  - _Requirements: 1.1, 1.2, 1.5, 1.6, 1.7, 1.8, 1.9, 1.10, 1.11, 1.12, 1.14, 1.16_

- [x] 2. Write preservation property tests (BEFORE implementing the fix)
  - **Property 2: Preservation** - Behavior outside the bug conditions
  - **IMPORTANT**: Follow observation-first methodology: observe the unfixed code, then assert what it does
  - Age bands away from a threshold (year-only age at least a threshold, or at least 2 below it) keep their band for generated years and months (design Property 4)
  - Account refusal below the Minimum_Age, parental-consent block and append-only consent record; `birthYear` name, write-once rule and partial updates
  - Reload banner for two valid different reads; recommended-version banner once per day; minimum-version gate; no banner when the file cannot be read
  - Safari and iOS native-app recommendation; keyword search fallback, once-per-device warning for user-initiated search only; download only after an explicit action
  - Download resume, per-file progress, manifest written last, delete on checksum mismatch, OPFS then Cache Storage selection by catching a failure
  - Self_Test cache (7 days, per app version and platform, only `passed` and `failed`), real failure and demotion after 3 failures still select the cloud voice with the once-per-run message
  - Video encoder and hybrid messages with retry; lazy probes; cloud routing for cloud-only, flag off and no hybrid platform; native `pathOf` returns the file path and keeps one copy; display name 1 to 80 characters
  - Rules tests for the current profile rules (create, update, oversize name) in `tests/firestore-rules`
  - Run on UNFIXED code. **EXPECTED OUTCOME**: tests PASS (this confirms the baseline to preserve)
  - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 3.12, 3.13_

- [ ] 3. Fix for onboarding age and on-device model defects

  - [x] 3.1 Age: pure function, clock, profile model, repository and onboarding UI
    - Add `app/lib/core/age/age.dart` (`youngestAge`, `isValidBirth`, `ageBand`) and `age_providers.dart` (`ageClockProvider`); re-export `AgeBand` and `minorBlocked` from `onboarding_logic.dart`; move `selectableBirthYears` to start at `currentYear - minimumAge + 1`
    - Replace every `DateTime.now()` age use in `onboarding_controller.dart`, `onboarding_page.dart` and `credit_request_providers.dart` with the clock
    - Add `UserProfile.birthMonth`, `ProfileRepository` and `FirestoreProfileRepository` support (send only changed fields, send year and month only when not stored), `OnboardingDraft.birthMonth` (`profileDone` needs both, `fromJson` tolerant), `needsParentalConsent` needs both fields
    - `_ProfileStep`: name, month dropdown (`DateFormat.MMMM(locale)`), year dropdown, one helper line
    - Tests: `age_test.dart`, `onboarding_logic_test.dart`, `repositories_test.dart`, Property 3 and 4 with `kiri_check`
    - _Bug_Condition: isAgeBug(input) from design_
    - _Expected_Behavior: Property 3 (youngest age), clauses 2.1 to 2.3_
    - _Preservation: clauses 3.1 to 3.3_
    - _Requirements: 2.1, 2.2, 2.3, 3.1, 3.2, 3.3_

  - [x] 3.2 Age: Firestore rules, rules tests, shared vectors and TypeScript module
    - `firestore.rules`: add `birthMonth` to `profileKeys()`, integer 1 to 12 only with `birthYear`, write-once, `onboardingComplete: true` needs both fields; keep display name 1 to 80
    - `tests/firestore-rules`: `helpers.ts` `profile()` gets `birthMonth: 6`; `immutable.test.ts` adds the immutable `birthMonth` and "set a missing month once"; `malformed.test.ts` adds the typed case; new `age-fields.test.ts` (0, 13, 1.5, month without year, completion without either field); display name minimum 1 and maximum 80 cases; Property 6 with `fast-check`
    - Update the seed in `tools/operator/src/credit-request.property.emulator.test.ts` (`birthMonth: 1`)
    - Add `shared/age/vectors.json` (`youngestAge`, `ageBand`, `validBirth` rows: month equal, before, after, December to January, leap-year dates, minimum and consent boundaries, invalid months, future births); Dart test `app/test/core/age/age_vectors_test.dart`; TypeScript `tools/operator/src/age.ts` and `age.test.ts` (Property 5)
    - Run `npm test` in `tests/firestore-rules/` and `tools/operator/` (after `bun install`)
    - _Bug_Condition: isAgeBug(input) from design_
    - _Expected_Behavior: Properties 5 and 6, clauses 2.3 and 2.4_
    - _Preservation: clause 3.3, 3.13_
    - _Requirements: 2.3, 2.4, 3.3, 3.13_

  - [x] 3.3 Update check: base-href URL and build identity
    - `build_source_web.dart`: `Uri.parse(web.document.baseUri).resolve('version.json')` plus `?t=`, `cache: 'no-store'` through `web.window.fetch`; `build_source.dart` and `build_source_stub.dart` return `BuildIdentity?`
    - `update_logic.dart`: `BuildIdentity`, `parseBuildIdentity`, `deployedBuildChanged(BuildIdentity?, BuildIdentity?)`; `AppUpdate.check` sets the baseline only from a valid read
    - Tests: `update_logic_test.dart` (HTML, empty, missing fields, integer build number, whitespace and key order, URL on route `/x/y` with an injected fetcher), Property 7 with random read sequences
    - _Bug_Condition: isUpdateBug(input) from design_
    - _Expected_Behavior: Property 7, clauses 2.5 and 2.6_
    - _Preservation: clauses 3.4, 3.5_
    - _Requirements: 2.5, 2.6, 3.4, 3.5_

  - [-] 3.4 Model feature status, resolver, capability controller and retry busy state
    - Add `core/capability/model_feature_status.dart` (`ModelFeatureStage`, `SupportVerdict`, `InstallVerdict`, `CheckVerdict`, `decideModelFeatureStatus`) and the reason codes
    - `decideSemanticStatus` uses the fixed order (WebKit, flag or listing, support, install, opt-in, check); add `SemanticStatus.checking` and `couldNotVerify`; `model_settings.dart` shows the toggle and card for every status except `nativeAppRecommended` and `unavailable`
    - `capability_providers.dart`: `SelfTestCase.needsModel` and `reset()`; skip Self_Tests while the model is not installed and do not mark the feature conclusive; per-file listener (`ready` runs `ensure`, `missing` invalidates the cache, drops the outcome and calls `reset()`); `CapabilityState.checking` and `reports` (`CheckReport`); `retry` waits, drops caches and open failures, resets, runs `ensure`, writes the report
    - `CapabilityResolver`: `error` and `timedOut` become `FeatureState.inconclusive` with `FeatureResolution.reason`; `SelfTestRunner._runOne` maps `SelfTestFailure(code)` to `error` with the code; only `passed` and `failed` are cached
    - `PhononSpeech._task` clears a failed open future
    - Tests: `model_feature_status_test.dart` (Property 8 table), `capability_controller_test.dart` (Properties 9 and 10: event sequences, skip without model, run after ready, drop on missing, error to inconclusive, busy flag, report, `reset` called)
    - _Bug_Condition: isModelFeatureBug(input) from design_
    - _Expected_Behavior: Properties 8, 9 and 10, clauses 2.7, 2.8, 2.11, 2.12, 2.13_
    - _Preservation: clauses 3.6, 3.8, 3.9_
    - _Requirements: 2.7, 2.8, 2.11, 2.12, 2.13, 3.6, 3.8, 3.9_

  - [ ] 3.5 WebGPU adapter detection with `adapter.info`
    - `platform_specific_probes_web.dart` `_webGpuAdapter` reads `adapter.info`: unavailable when `info.isFallbackAdapter` or the deprecated `adapter.isFallbackAdapter` is true, or when `vendor`, `architecture` or `description` match `/fallback|swiftshader|llvmpipe|software|lavapipe/i`; empty strings never match
    - Tests: reference machine (`apple`, `metal-3`, empty device and description, not fallback) is available; SwiftShader (`google`, `swiftshader`), `llvmpipe` and fallback flag are unavailable
    - _Bug_Condition: isModelFeatureBug(input) from design (support verdict)_
    - _Expected_Behavior: clause 2.7 (reference machine supported)_
    - _Preservation: clause 3.6_
    - _Requirements: 2.7, 3.6_

  - [ ] 3.6 Model store API change: `openUrl`/`revoke`, remove `readFile`, add `sha256OfPart`
    - Add `core/models/model_handle.dart` (`ModelHandle`, `openModel(store, id)`: `pathOf` first, then `openUrl`, else `SelfTestFailure('open_failed')`)
    - `ModelFileStore`: add `openUrl(id)` (null on native), add `sha256OfPart(id, {onProgress, cancel})`, remove `readFile` (kept on `MemoryModelFileStore` as a test helper); document that `commit` moves where the platform can
    - `OpfsModelFileStore.openUrl` (`getFile()` then `URL.createObjectURL`, `release` revokes), `CacheStorageModelFileStore.openUrl` (`Blob` from the entries), `FallbackModelFileStore` delegates to the store that holds the file, `delete` revokes outstanding handles of the id first
    - Update every call site of `readFile` and `pathOf`: `embedder_providers.dart`, `speech_providers.dart`, `onnx_loader.dart`, `model_source*.dart` (delete `modelLocationFromBytes` and `releaseModelLocation`), `ModelDownloader` (`_checksum` replaced by `store.sha256OfPart`), `ModelProvisioner`, and every test fake; remove `kIsWeb` branches that the handle hides
    - Tests: `model_store_test.dart` (handle lifecycle, `delete` revokes, `readFile` absent from the interface, native `openModel` returns a path with a no-op release), Property 13 on `MemoryModelFileStore` and, in Chrome, on the real OPFS store
    - _Bug_Condition: isDuplicateCopyBug(input) from design_
    - _Expected_Behavior: Property 13, clause 2.16_
    - _Preservation: clauses 3.7, 3.11_
    - _Requirements: 2.10, 2.16, 3.7, 3.11_

  - [ ] 3.7 Verification: hash worker, isolate, determinate progress, move on commit and step timings
    - Add `app/web/hash_worker.js` (streaming SHA-256 over a `Blob`, progress at most every 100 ms, posts `hex`, `readMs`, `hashMs`, errors); start it from the `<base href>`; terminate it on cancel and after each hash; no main-thread fallback (a missing worker returns `DownloadFailed('verify_unavailable')` with a retry)
    - Web stores implement `sha256OfPart` through the worker; `IoModelFileStore.sha256OfPart` runs an isolate (`Isolate.spawn`, 1 MiB reads, throttled progress); `MemoryModelFileStore` keeps the `package:crypto` loop
    - `ModelDownloader` passes `onVerifyProgress`; `ModelProvisioner` publishes `FileState(verifying, received, total)`; the download card shows a determinate bar
    - `OpfsModelFileStore.commit` moves the part file (`move` feature-detected, copy only when missing or throwing); `CacheStorageModelFileStore.commit` unchanged
    - Add `LogCode.modelVerifyTimings` (numeric fields `bytes`, `readMs`, `hashMs`, `commitMs`, `manifestMs`, `totalMs`) logged with `AppLog.debug` only when `kDebugMode`
    - Record the timings of the 2.3 MB VAD file (`flutter run` and `--release`) in design section V7 to explain the slow case
    - Tests: `hash_test.dart` (isolate vectors, chunk splits, throttle with a fake clock), `app/test/web/hash_worker_test.dart` (`@TestOn('chrome')`: digests for 0, 1, 55, 56, 63, 64, 65, 1000 and 2 327 524 bytes against `crypto.subtle.digest`), Properties 11 and 12, mismatch deletes the part and returns `DownloadCorrupt`
    - _Bug_Condition: isVerifyBug(input) from design_
    - _Expected_Behavior: Properties 11 and 12, clauses 2.9 and 2.10_
    - _Preservation: clause 3.7_
    - _Requirements: 2.9, 2.10, 3.7_

  - [ ] 3.8 Remove the package download path and clear the old package cache
    - All three web loaders (Phonon `modelPath`, embedder `modelPath`, ONNX `createSession`) receive the `blob:` URL of the stored file; there is no `modelBytes` path and no write into the package cache. The user tests the real files and reports issues
    - Remove the `openPhonon` pinned-model branch, `phononInstalled()` and every `ModelStore.allowDownloads = true`
    - One-time `ModelStore().clear()` on web in the lazy model setup (not on the start-up critical path), gated by the device flag `legacyPackageModelCacheCleared`, set after success and run again only if the call threw
    - Tests: clear runs once and again only after a throw; handle released only after the package call returns and in `finally` when open throws
    - _Bug_Condition: isDuplicateCopyBug(input) and isModelFeatureBug(input) (voice opened from the package download)_
    - _Expected_Behavior: Property 13, clauses 2.11 and 2.16_
    - _Preservation: clauses 3.7, 3.11_
    - _Requirements: 2.11, 2.16, 3.7, 3.11_

  - [ ] 3.9 Embedder delegate, Local_TTS opener and ONNX loader
    - `MediapipeTextEmbedder.open({modelPath, delegate})`: the opener passes `queryUniversalEmbedderCapabilities().supportedDelegates.first`; an empty set throws `SelfTestFailure('delegate_unavailable')`; remove `modelBytes`; release the handle in `finally` after `UniversalEmbedder.create`
    - `localTtsOpener`: `openModel` then `openPhonon(modelPath: handle.location)`, release in `finally`; a package error becomes `SelfTestFailure('open_failed')` with the exception type logged
    - `onnx_loader.dart`: `openModel`, `createSession(handle.location)`, release in `finally`
    - Tests: fake capabilities with GPU only, open failure releases the handle, `local_speech_test.dart` (opener and `PhononSpeech` keep no failed open), Chrome run of the real embedder
    - _Bug_Condition: isModelFeatureBug(input) (CPU delegate on web, voice not opened from the store)_
    - _Expected_Behavior: clauses 2.11, 2.13, 2.16_
    - _Preservation: clauses 3.8, 3.11_
    - _Requirements: 2.11, 2.13, 2.16, 3.8, 3.11_

  - [ ] 3.10 On-device language model: status, refresh and settings
    - Add `HybridUnknown` (initial state of the web and channel bridges); `HybridUnsupported(reason)` with `no_prompt_api`, `device_not_eligible`, `no_sdk`, `unknown`; update every `switch` over `HybridStatus` (`OnDeviceModelCard`, `inference_router.dart` treats unknown as not ready, `_withHybrid`, `capabilities` returns none)
    - Web bridge `_readStatus` mapping (`LanguageModel` missing, `unavailable`, `downloadable`, `downloading`, `available`, exception); `HybridCodec.status` maps the same strings
    - Open point 1: check the options that the Firebase JS SDK passes to `LanguageModel.create` and pass the same to `availability()`
    - `InferenceSettings` as a `ConsumerStatefulWidget` that calls `ensure(Feature.hybrid)` after the first frame and when the preference changes to on-device; the card renders checking, not supported with reason, needs download (Download button from the tap, progress ring, retry, no cancel and no size), downloading, failed and ready; description text separates this model from the voice and search models
    - Tests: `hybrid_bridge_test.dart` and `hybrid_conformance.dart` (initial `HybridUnknown`, mapping, `no_prompt_api`), `inference_routing_property_test.dart` (add `HybridUnknown`, never ready), `inference_settings_test.dart` (all states, the download button calls `prepare`, opening the section calls `ensure` once), Property 14; native messages including Apple Intelligence unchanged
    - _Bug_Condition: isModelFeatureBug(input) (initial hybrid status)_
    - _Expected_Behavior: Property 14, clauses 2.14 and 2.15_
    - _Preservation: clause 3.10_
    - _Requirements: 2.14, 2.15, 3.10_

  - [ ] 3.11 Notices, retry UI, slang keys and translation parity
    - `FeatureUnavailableNotice` takes the resolution (state and reason); `StatusBanner.actionBusy` disables the action with a progress indicator; a `Toast` shows `capability.retryResult` or `capability.retryNowReady`; `_LocalVoiceFile` and the search card call `ensure` when the file is already installed and render from `ModelFeatureStatus`
    - Add slang keys to `app/lib/i18n/en.i18n.json` and to every other language file in the same change: `onboarding.birthMonth`, `onboarding.birthDateHelp` (remove `birthYearHelp` and its uses), `capability.localTtsCouldNotVerify`, `capability.localTtsChecking`, `capability.couldNotVerify`, `capability.retryResult`, `capability.retryNowReady`, `capability.reason.*`, `search.reason.*`, `search.checking`, `search.couldNotVerify`, `settings.onDeviceModelDescription`, `settings.onDeviceReason.noPromptApi`, `.deviceNotEligible`, `.noSdk`, and the checking text for the on-device model
    - Run `dart run tool/check_translations.dart`; keep the `string_literal` and `removed_capability_entries` static tests green; no color or size literals
    - Tests: `feature_unavailable_notice_test.dart` (busy disabled state, reason text, result toast)
    - _Bug_Condition: isModelFeatureBug(input) (retry without busy state, voice notice for every non-usable state)_
    - _Expected_Behavior: Property 10, clauses 2.3, 2.12, 2.13_
    - _Preservation: clause 3.9_
    - _Requirements: 2.3, 2.12, 2.13, 3.9_

  - [ ] 3.12 Main design text and display name limit
    - Update `.kiro/specs/dwino-ai-platform/design.md` as listed in this design's "Main design edits": profile model and onboarding screen, field table and rules sketch (`birthMonth`, display name 1 to 80 in both sketches), minors and consent paragraph, Model_Pack and Verify text, capability section, Settings, Inference, web update check, Property 30
    - Test: static check that `firestore.rules`, the Dart constant and the design state the same display name maximum (Property 15)
    - _Bug_Condition: isNameLimitDoc(input) from design_
    - _Expected_Behavior: Property 15, clause 2.17_
    - _Preservation: clause 3.13_
    - _Requirements: 2.17, 3.13_

  - [ ] 3.13 Regenerate code
    - Run `dart run build_runner build --delete-conflicting-outputs` from `app/` (models, providers, slang, env); commit `app/lib/generated/` and check `git diff --exit-code -- lib/generated` is clean after a second run
    - Confirm `app/assets/config/config_default.json` is unchanged by this work
    - _Requirements: 2.3, 3.12_

  - [ ] 3.14 Verify bug condition exploration tests now pass
    - **Property 1: Expected Behavior** - Age, update check, model feature status, verification and copies
    - **IMPORTANT**: Re-run the SAME tests from task 1 - do NOT write new tests
    - **EXPECTED OUTCOME**: Tests PASS (confirms the bugs are fixed)
    - _Requirements: 2.1 to 2.17_

  - [ ] 3.15 Verify preservation tests still pass
    - **Property 2: Preservation** - Behavior outside the bug conditions
    - **IMPORTANT**: Re-run the SAME tests from task 2 - do NOT write new tests
    - **EXPECTED OUTCOME**: Tests PASS (no regressions)
    - _Requirements: 3.1 to 3.13_

  - [ ] 3.16 End-to-end verification
    - Chrome 157, `flutter run -d chrome` and a release build, on the reference machine: onboarding with month and year; semantic search shows the download card with size, downloads, shows verifying with progress on a responsive page, then ready; the voice downloads, shows "Checking the voice", then no fallback message; Settings, Inference shows checking, then a download card or ready; no reload banner on a deep route under `flutter run`
    - DevTools: one OPFS copy per file, no heap growth by the file size when the embedding model loads, no `mediapipe-models-v1` cache
    - Update check on `flutter build web` served with a Hosting-like rewrite: banner only after `build_number` changes
    - Android, iOS and macOS: downloads, isolate hash progress, file path loads, one copy, on-device messages unchanged
    - Run in the order of `.github/workflows/ci.yml`: codegen, `git diff --exit-code -- lib/generated`, `dart run tool/check_translations.dart`, `flutter analyze`, `flutter test`, rules tests, query-plan tests
    - _Requirements: 2.1 to 2.17, 3.1 to 3.13_

- [ ] 4. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.
