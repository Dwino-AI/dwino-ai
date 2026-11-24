# Onboarding Age and On-Device Model Fixes Bugfix Design

## Overview

Eight defects (A to H of `bugfix.md`) were found on the web build (Chrome 157, Apple Silicon, `flutter run`). They share one theme: the app decides too early, from too little information, and reports the guess as a fact.

- **A. Age.** Onboarding stores only `birthYear`, so a user is treated as the youngest age the year allows for up to 12 months after the real birthday. The fix adds `birthMonth`, one pure month-aware age function with shared test vectors, and matching Firestore rules.
- **B. False reload banner.** The version file is requested relative to the current route and compared as raw text. The fix requests it from the `<base href>` root, parses it to a build identity and compares identities.
- **C, E, F. Model features reported unavailable.** Semantic search, the Local_TTS voice and the on-device language model are judged before their model is installed, errors are mapped to "unavailable", and nothing re-evaluates when the model arrives. Source reading found two additional causes: the embedder is created with the CPU delegate, which the package refuses in browsers, and the voice is opened through the package's own download because the store has no web path. The fix is one ordered three-state decision (not supported, needs download, installed) plus a "could not be verified" outcome for errors, Self_Tests that run only after install and verify, and a busy retry.
- **D. Verification freeze.** SHA-256 runs on the main thread in the app's own `ModelDownloader` verification (`package:crypto`), not in a package's model store. The fix hashes in a Web Worker (web) or an isolate (native), shows determinate progress, commits with a move instead of a copy and logs step timings.
- **G. Duplicate model copies.** On web the app hands bytes to packages. The fix exposes the stored file as a revocable `blob:` URL. Source reading shows that all three web packages (Phonon, the embedder, onnxruntime-web) read `modelPath` with a plain `fetch` in a same-origin worker, so the fix uses a `blob:` URL for all three with no bytes fallback and no package-cache fallback. This is implemented optimistically; real-file results come from the user's testing.
- **H. Display name limit.** The design states 80 characters with a minimum of 1.

Fixes are limited to the files named in Fix Implementation. The app has no live users, so there is no migration.

## Glossary

- **Bug_Condition (C)**: The inputs that trigger a defect. One condition per issue letter in Bug Details, plus the combined `isBugCondition`.
- **Property (P)**: The behavior required on those inputs (Correctness Properties).
- **Preservation**: Behavior outside the bug conditions that must not change (clauses 3.1 to 3.13).
- **youngest age**: The age computed with the birthday assumed to fall on the last day of the birth month. A user born in month M of year Y is N years old from the first day of month M+1 of year Y+N. Computed in UTC.
- **Age_Band**: `belowMinimum`, `minor` (at or above the Minimum_Age, below the Consent_Age) or `adult`.
- **Model feature**: A feature that needs a downloaded model: semantic search (embedding model), Local_TTS (Phonon voice) and the on-device language model (`hybrid`).
- **Model feature status**: The single value the UI shows for a model feature: `checking`, `notSupported`, `needsDownload`, `downloading`, `verifyingFile`, `verifyingModel`, `ready`, `failed` or `couldNotVerify` (defined in Fix Implementation, part C/E/F).
- **Self_Test**: The fixed-input check of a feature (Requirement 32 criteria 8 and 9). Its outcome is `passed`, `failed` (a verdict), `error` or `timedOut` (could not be verified).
- **ModelHandle**: A revocable reference to a stored model file: a file path (native) or a `blob:` URL (web). New in `core/models/model_handle.dart`.
- **Hash worker**: `app/web/hash_worker.js`, a dedicated Web Worker that computes SHA-256 incrementally over a `Blob`.
- **Build identity**: The `version` and `build_number` parsed from `version.json`.
- **`modelPath` loads**: Package calls that receive a model location (a path or URL) instead of a pinned `model:` or bytes.

## Bug Details

### Bug Condition

**Formal Specification:**

```
FUNCTION isBugCondition(input)
  INPUT: input of type AppInput  // a profile write, an age decision, an update check, a download, a feature evaluation, a model load
  OUTPUT: boolean

  RETURN isAgeBug(input) OR isUpdateBug(input) OR isModelFeatureBug(input)
      OR isVerifyBug(input) OR isDuplicateCopyBug(input) OR isNameLimitDoc(input)
END FUNCTION

FUNCTION isAgeBug(input)                                     // A: 1.1 to 1.4
  RETURN input.kind = AgeDecision
         AND input.birthMonth IS NOT USED
         AND youngestAgeFromYearOnly(input.birthYear, input.now) != youngestAge(input.birthYear, input.birthMonth, input.now)
      OR input.kind = ProfileWrite AND input.hasBirthYear AND NOT input.hasBirthMonth
      OR input.kind = AgeConsumer AND NOT usesSharedAgeFunction(input.consumer)
END FUNCTION

FUNCTION isUpdateBug(input)                                  // B: 1.5, 1.6
  RETURN input.kind = BuildCheck
         AND (input.pageRoute != "/" AND versionUrl(input) != baseHrefRoot + "version.json"
              OR input.response IS NOT a valid version file AND promptsReload(input)
              OR rawText(input.read1) != rawText(input.read2) AND identity(input.read1) = identity(input.read2))
END FUNCTION

FUNCTION isModelFeatureBug(input)                            // C, E, F: 1.7, 1.8, 1.11 to 1.15
  RETURN input.kind = FeatureEvaluation
         AND (   selfTestRan(input) AND NOT input.modelInstalled
              OR input.selfTest.result IN {error, timedOut} AND shownAs(input) IN {unavailable, notSupported}
              OR input.modelInstalled AND NOT input.modelOpenedFromStore                 // web voice opened by the package's own download
              OR input.embedderOpenedWithCpuDelegate AND input.platform = web           // package refuses it
              OR input.statusInitial = unsupported AND input.feature = hybrid           // before any check ran
              OR input.retryPressed AND NOT busyStateShown(input)
              OR input.modelBecameInstalled AND NOT reEvaluated(input))
END FUNCTION

FUNCTION isVerifyBug(input)                                  // D: 1.9, 1.10
  RETURN input.kind = Verify AND input.platform = web
         AND (hashRunsOnMainThread(input) OR NOT determinateProgressShown(input) OR commitCopiesFile(input))
END FUNCTION

FUNCTION isDuplicateCopyBug(input)                           // G: 1.16
  RETURN input.kind = StoreModel AND input.platform = web
         AND (copiesOf(input.fileId) > 1 OR input.fileId IS read fully into page memory)
END FUNCTION

FUNCTION isNameLimitDoc(input)                               // H: 1.17
  RETURN input.kind = DesignText AND input.displayNameMax != 80
END FUNCTION
```

### Examples

- **A.** November 2026, Minimum_Age 13, born October 2013. Expected: 13, account allowed. Actual: year-only gives `2026 - 2013 - 1 = 12`, refused. Born November 2013: expected 12 until 1 December 2026. Born December 2013 viewed in January 2027: expected 13.
- **B.** The user is on `/onboarding/profile` and the check requests `/onboarding/version.json`. Firebase Hosting rewrites `**` to `/index.html` (see `firebase.json`), so a `200` HTML page returns, and the next read of a page with a changed timestamp differs from the first. Expected: no banner.
- **C.** Reference machine (adapter vendor `apple`, architecture `metal-3`, empty device and description). Settings shows "Search by meaning isn't available" before any download. Expected: the download card with the size.
- **D.** The 2.3 MB VAD file shows "Verifying" with no progress and the page stalls. Expected: a determinate bar and a responsive page.
- **E.** After the Phonon file is downloaded and verified on web, Settings shows the cloud-voice fallback message and "Try again" does nothing. Expected: "Checking the voice", then no message when the Self_Test passes.
- **F.** Settings, Inference shows "This device or browser has no on-device model" on Chrome 157 where `LanguageModel.availability()` returns `downloadable`. Expected: a download card.
- **G.** The 388 MB embedding file is read into Dart memory and copied twice more by the package options; Phonon is stored a second time in `mediapipe-models-v1`.
- **H (edge, no behavior change).** The display name has 80 characters: accepted. 81: rejected. Empty: rejected.

## Expected Behavior

### Preservation Requirements

**Unchanged Behaviors:**
- A user clearly on one side of an age threshold keeps the same band (3.1). Account refusal, the parental-consent block and the append-only consent record are unchanged (3.2).
- `birthYear` keeps its name, meaning and write-once rule; partial updates send only changed fields (3.3).
- A really deployed newer build still shows the reload banner; the recommended-version banner and the minimum-version gate are unchanged (3.4). An unreadable version file still shows nothing (3.5).
- Safari and iOS browsers still get the native-app recommendation instead of semantic search; keyword search, the once-per-device warning for user-initiated searches and the explicit-action download are unchanged (3.6).
- Resume from the last byte, per-file progress, manifest written last, delete on checksum mismatch and the OPFS then Cache Storage selection by catching a failure are unchanged (3.7).
- A real Self_Test failure with the model installed, and demotion after 3 failures, still select the cloud voice with the once-per-run message; passed or failed verdicts obtained with the model installed are cached 7 days per app version and platform (3.8).
- The video encoder and hybrid messages keep their feature-specific text, now with the busy retry; probes and Self_Tests stay lazy (3.9).
- Cloud-only, flag-off and no-hybrid-platform cases answer from the cloud without user action; the Tutor always runs in the cloud; on-device initialisation starts from a user gesture; Android, iOS and macOS on-device messages (including Apple Intelligence) are unchanged (3.10).
- Android, iOS and macOS keep passing file paths and keep one copy in application storage (3.11).
- `consentAge` 13 and the hybrid flag on in `config_default.json` stay (3.12). The display name accepts 1 to 80 characters, strips control characters and rejects an empty name (3.13).

**Scope:**
All inputs that do not involve a birth date, the web version check, a model feature evaluation, a model checksum, a model load on web or the profile rules text are unaffected. Native model storage, the download transfer loop and the credit protocol are outside the change.

## Hypothesized Root Cause

Each item was checked against the code and the package sources (`~/.pub-cache/hosted/pub.dev`, `mediapipe_core-0.4.0`, `mediapipe_audio-0.4.0`, `mediapipe_retrieval-0.4.0`, `flutter_onnxruntime-1.9.0`, `crypto-3.0.8`) and, where noted, by running Chrome 157 (the user's version) on this machine. Items marked "not verified" could not be run here.

### Verified findings

**V1. Does each web package accept a `blob:` URL as the model location? Yes, all three.**

| Package and path | How the URL is used | Evidence |
|---|---|---|
| `mediapipe_audio` `TextToSpeech` (Phonon), `TextToSpeechOptions(modelPath:)` | `WebTaskWorker.create` sets `modelPath = Uri.base.resolve(path)` (`web_task_bridge.dart` line 66), the worker passes it as `baseOptions.modelAssetPath` (`assets/worker.js` line 16), and Google's `audio_bundle.mjs` 1.2.3 runs `fetch(modelAssetPath.toString()).then(r => r.arrayBuffer())` and copies the bytes into the WASM file system | Bundle text read from jsDelivr in Chrome (function `us`). The README states "Google's runtime reads the file itself" for URLs |
| `mediapipe_retrieval` `UniversalEmbedder`, `UniversalEmbedderOptions(modelPath:)` | `assets/worker.js` runs `fetch(modelPath)` and passes `response.body.getReader()` as `modelAssetBuffer`, so the model streams and never enters Dart memory | `mediapipe_retrieval-0.4.0/assets/worker.js` lines 17 to 27 |
| `flutter_onnxruntime` web, `createSession(String)` | The plugin calls `ort.InferenceSession.create(modelPath)`; `onnxruntime-web` 1.30.0 (the version `index.html` loads) loads a string with `fetch(e)` and reads `Content-Length` | `flutter_onnxruntime_web_plugin.dart` line 192 and `ort.min.js` loader text. The app already passes a blob URL here today |

Supporting measurements (Chrome 157.0.8103.79, headless, localhost origin):
- `Uri.base.resolve('blob:http://host/uuid')` returns the same string (Dart `Uri` run on the VM; dart2js uses the same implementation), so the package does not alter a blob URL.
- A 24 MB OPFS `File` turned into a blob URL with `URL.createObjectURL(file)` is fetched by a dedicated worker with status 200, a `Content-Length` header and all bytes in 15 ms. A `Blob` joined from Cache Storage entries works the same.
- A fetch after `URL.revokeObjectURL` fails with `TypeError: Failed to fetch`. The URL must stay alive until the package has finished loading.
- A `File` posted to a worker with `postMessage` keeps its name and is readable with `blob.stream()` without copying the file into memory.
- Not verified: Firefox and Safari behavior of the same calls, and an end-to-end load of the real 87 MB and 388 MB files. The user tests these (Testing Strategy, Integration Tests, and Open point 3).

**V2. The packages keep no second copy for `modelPath` loads.** `resolveTaskModel` (`mediapipe_core/lib/src/task_options.dart` line 89) calls `ModelStore` only when `options.model != null` (a pinned model). `ModelStore` (cache `mediapipe-models-v1`) is therefore used by the app today only because `openPhonon()` without a path sets `ModelStore.allowDownloads = true` and passes `AudioModels.phonon`. Loads with `modelPath` never read or write that cache. The fetch of a blob URL does not use the HTTP cache either. Result: no package keeps a copy, so no package-cache step exists.

**V3. Memory facts that drive the change.** Today on web `embedder_providers.dart` reads the 388 MB file with `readFile` (one Dart-side buffer), `TaskOptions` copies it with `Uint8List.fromList(...).asUnmodifiableView()`, and `WebTaskWorker.create` copies it again with `Uint8List.fromList(bytes)` before transferring it. With a blob URL the page holds none of it. The retrieval worker still concatenates the streamed chunks inside the worker (Google's code), and the audio worker holds the 87 MB `ArrayBuffer` while loading. Both are worker memory, released after load, and outside the app's control.

**V4. Embedder delegate (a cause not listed in `bugfix.md`).** `UniversalEmbedderOptions` defaults to `Delegate.cpu`. `retrieval/capabilities.dart` offers on web only the GPU delegate (`Delegate.cpu` is mapped to native targets, and its web reason text is "Use Delegate.gpu"), and `UniversalEmbedder.create` calls `requireDelegate(await queryUniversalEmbedderCapabilities(), options.delegate)`. `MediapipeTextEmbedder.open` passes no delegate, so on web the open throws `RuntimeUnavailableException` even with the model installed. The package README names the pattern: `delegate: capabilities.supportedDelegates.first`. Phonon is not affected: `textToSpeechCapabilitiesForPlatform` includes the `web/unknown` target for the CPU delegate.

**V5. The WebGPU checks do not reject the reference machine.** In Chrome 157 `adapter.info` returned `vendor: "apple"`, `architecture: "metal-3"`, `device: ""`, `description: ""`, `info.isFallbackAdapter: false`. The package string is `"WebGPU apple metal-3"` (`readWebGpuAdapter` joins the non-empty parts). `hasHardwareWebGpu` requires the prefix `WebGPU` and no match of `/fallback|swiftshader|llvmpipe|software|lavapipe/i`, so the string passes. Empty `device` and `description` are skipped by the join and do not matter. So the "no adapter" message of clause 1.7 does not come from the adapter. It comes from the ordering and error mapping described in R3.

The deprecated property is gone: `adapter.isFallbackAdapter` is `undefined` in Chrome 157 (deprecated in 138). Both the package (`readWebGpuAdapter`) and the app probe (`_webGpuAdapter` in `platform_specific_probes_web.dart`) read it, so neither can flag a software adapter by that property. The package still catches software adapters by name (SwiftShader reports vendor `google`, architecture `swiftshader`). The app probe has no name check and so accepts any adapter. The fix reads `adapter.info.isFallbackAdapter` and applies the same name pattern to `info.vendor`, `info.architecture` and `info.description`.

**V6. Web Storage facts.** `FileSystemFileHandle.move()` exists in Chrome (102 and later, files only), Firefox 111 and Safari 15.2 (MDN browser-compat-data). In Chrome 157 it renamed a 24 MB part file to the final name in 0 ms and the part name was gone. Cache Storage has no rename.

**V7. Why verification freezes.** `ModelDownloader._checksum` feeds 1 MB chunks into `package:crypto` `sha256` on the main thread. Benchmark of the same code compiled with dart2js (node, this machine): `-O4` 168 MB/s, `-O0` 4.1 MB/s. DDC (the `flutter run` compiler) is not available as a standalone benchmark here, so `-O0` is the closest proxy, not a measurement of DDC. At 4 MB/s the 2.3 MB VAD file blocks the page for about 0.5 s and the 388 MB embedding model for about 95 s. At release speed the 388 MB hash still blocks the main thread for about 2.3 s and the page cannot paint progress between 1 MB chunks. Other cost in the same step: `OpfsModelFileStore.commit` copies the whole part into a new file (`writable.write(part)`) and `CacheStorageModelFileStore.commit` rewrites all bytes into one entry. Without step timings the split for the 2.3 MB file cannot be proven here, which is why the fix adds the timing log (R4).

**V8. The hybrid status starts wrong.** `WebHybridBridge._status` starts as `HybridUnsupported` and only `CapabilityController._withHybrid` calls `refresh()`. `InferenceSettings` and `OnDeviceModelCard` never call `ensure(Feature.hybrid)`, so the card reads the initial value. Chrome 157 on this machine returned `LanguageModel.availability()` = `downloadable` (headless profile), so the message is wrong. The bridge calls `availability()` without options; Chrome's guide says to pass the same options as the later `create` call, so the SDK's options must be checked (Open point 1).

### Root causes

1. **R1 (A): year-only age.** `youngestAge = currentYear - birthYear - 1` is the only age rule. The profile model, repository, rules, tests, shared vectors and UI know no month. `DateTime.now()` is called in three places, so there is no single clock.
2. **R2 (B): relative URL and raw-text comparison.** `Uri.base.resolve('version.json')` resolves against the current route. `deployedBuildChanged` compares raw bodies, and the first read (valid or not) becomes the baseline.
3. **R3 (C, E): ordering and mapping.** `CapabilityController._ensure` runs the Self_Test right after the probes. With no model it throws, the runner stores `error`, `CapabilityResolver` maps `error` to `unavailable`, the feature is added to `_conclusive` so `ensure` never runs again, and `retestUnverified` skips only `passed` and `failed`, so an `error` outcome is retried only when `modelPackReady` flips, which concerns the required files and not the optional embedding or voice files. `decideSemanticStatus` checks `featureState == unavailable` before `modelInstalled`. `speechSelfTests` opens Phonon through `localTtsOpener`, which on web has no path, finds no package copy and throws `local_tts_not_installed`. `_LocalVoiceFile` shows the fallback notice for every state that is not usable, including `unverified`, and only calls `ensure` when the file *changes* to ready. `PhononSpeech._task ??= _open()` keeps a failed open future for good, so a retry would see the same error. V4 adds the delegate failure for the embedder.
4. **R4 (D): hash on the main thread and copy on commit.** See V7.
5. **R5 (G): the store exposes bytes, not locations.** `ModelFileStore` has `pathOf` (null on web) and `readFile` (all bytes). Every web consumer therefore reads bytes or lets the package download.
6. **R6 (F): initial status and no refresh.** See V8. The model card has no checking state, no reason and no wording that separates this model from the voice and search models.
7. **R7 (H): a documentation slip.** The rules sketch in the main design omitted the minimum (`>= 1`) that `firestore.rules` enforces. The current main design text already says 80 in both sketches; the fix adds the minimum so the sketch equals the rules.

## Correctness Properties

Property 1: Bug Condition - Each defect resolves to its expected behavior

_For any_ input where `isBugCondition` holds, the fixed system SHALL: compute age from birth month and year with the youngest-age rule and store `birthMonth` write-once (A); read the version file from the base-href root, ignore invalid files and compare build identities (B); resolve semantic search, the Local_TTS voice and the on-device language model to one ordered status, run Self_Tests only after install and verify, report errors as could-not-verify, re-evaluate on install and show a busy retry (C, E, F); hash in a worker or isolate with determinate progress and commit by move (D); keep one copy of each model and pass a path or a revocable `blob:` URL (G); and state a display name maximum of 80 with a minimum of 1 (H).

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 2.8, 2.9, 2.10, 2.11, 2.12, 2.13, 2.14, 2.15, 2.16, 2.17**

Property 2: Preservation - Behavior outside the bug conditions is unchanged

_For any_ input where `isBugCondition` does NOT hold, the fixed system SHALL produce the same result as the original: the same age band when the month cannot change it, the same consent and refusal behavior, the same banners for really deployed builds, the same keyword-search and native-app recommendations, the same download resume and mismatch handling, the same cached Self_Test verdicts, the same cloud routing, native file paths and display name limits.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 3.12, 3.13**

Property 3: Youngest age from birth month and year

_For any_ valid birth year Y, birth month M and UTC date (ny, nm), `youngestAge` SHALL equal `ny - Y - (nm > M ? 0 : 1)`; it SHALL never decrease as the date advances; it SHALL increase by exactly 1 on the first day of month M+1 of each year; and the Age_Band SHALL be `belowMinimum` below the Minimum_Age, `minor` from the Minimum_Age up to below the Consent_Age, and `adult` otherwise. In November 2026, born October 2013 gives 13 and born November 2013 gives 12.

**Validates: Requirements 2.1, 2.2**

Property 4: Year-only decisions only move by the month

_For any_ birth year and month and any date, the new age SHALL equal the old year-only age or the old age plus 1, so that a user whose old age is at least a threshold stays on the same side and a user whose old age is at least 2 below a threshold stays on the other side.

**Validates: Requirements 3.1, 3.2**

Property 5: Dart and TypeScript agree on the shared vectors

_For any_ vector in `shared/age/vectors.json` (month equal to, before and after the current month, the December to January rollover, leap-year dates, minimum and consent boundaries, invalid months and future births), the Dart and TypeScript implementations SHALL return the expected value.

**Validates: Requirements 2.4**

Property 6: Profile rules accept a valid birth month once

_For any_ profile write, the rules SHALL accept `birthMonth` only as an integer from 1 to 12 and only when `birthYear` is present in the resulting document, SHALL reject a change or removal of an already stored `birthYear` or `birthMonth`, SHALL accept setting a missing one once, and SHALL reject `onboardingComplete: true` without both fields.

**Validates: Requirements 2.3, 3.3**

Property 7: The update check prompts only for a valid, different build identity

_For any_ sequence of reads (valid files, non-200 answers, HTML fallbacks, invalid JSON, JSON without identity, network failures, timeouts), the reload banner SHALL appear exactly when two valid reads have different identities; an invalid or failed read SHALL never set the baseline or prompt; two valid reads that differ only in whitespace or key order SHALL be equal; the request URL SHALL always be the base-href root plus `version.json` whatever the route.

**Validates: Requirements 2.5, 2.6, 3.4, 3.5**

Property 8: Model feature status follows the fixed order

_For any_ combination of support verdict (pending, supported, unsupported with reason, inconclusive), install verdict (unknown, missing, downloading, verifying, installed, failed) and check verdict (none, running, passed, failed, error, timed out), the status SHALL be: `checking` while the support verdict is pending; `notSupported` with its reason when unsupported; otherwise `needsDownload`, `downloading`, `verifyingFile` or a failed-download state while the model is not installed, never `failed` or `couldNotVerify`; and, only with the model installed, `verifyingModel` while no verdict exists, `ready` on a pass, `failed` on a failed verdict and `couldNotVerify` on an error or timeout. An error or timeout SHALL never produce `notSupported` or `failed`.

**Validates: Requirements 2.7, 2.8, 2.11, 2.13, 2.14**

Property 9: Self_Tests run only with the model installed and never cache a non-verdict

_For any_ sequence of events (feature use, download progress, install, removal, retry, app restart), a Self_Test SHALL start only when the model of its feature is installed and verified; a missing-model result, an error and a timeout SHALL never be cached; removing the model SHALL drop the outcome and the cached verdict of the feature; and installing it SHALL start the evaluation again without user action.

**Validates: Requirements 2.8, 2.11, 3.8**

Property 10: Retry shows a busy state and a visible result

_For any_ feature in `failed`, `couldNotVerify`, `notSupported` or `demoted`, pressing the retry action SHALL drop the cached result and the cached open failure, mark the feature as checking until the run ends, disable the action while it runs, and then publish a check report (time and reason code) that the UI shows even when the result is unchanged.

**Validates: Requirements 2.12, 3.9**

Property 11: Streaming hash is independent of chunking and platform

_For any_ byte sequence and any split into chunks (including empty, 1, 55, 56, 63, 64 and 65 bytes and a size that is not a multiple of 64), the hash worker and the isolate hasher SHALL return the same hex digest as a reference SHA-256 of the whole sequence. A digest that differs from the manifest SHALL delete the part file and return `DownloadCorrupt`.

**Validates: Requirements 2.9, 3.7**

Property 12: Verification progress is determinate, monotone and throttled

_For any_ hash run, the reported verified bytes SHALL be non-decreasing, never exceed the total, end at the total on success, and be reported at most 10 times per second; the main thread SHALL never run the hash loop on web.

**Validates: Requirements 2.9, 2.10**

Property 13: One copy, a live handle until released

_For any_ sequence of download, commit, open, release and delete on a model store, the file SHALL exist once; commit SHALL not rewrite its bytes where a move exists; an opened web handle SHALL be a `blob:` URL that stays readable until released and is revoked on release; a native handle SHALL be the stored file path; and no code path SHALL read the whole file into Dart memory.

**Validates: Requirements 2.10, 2.16, 3.7, 3.11**

Property 14: The hybrid status starts unknown and maps the availability values

_For any_ bridge before its first refresh, the status SHALL be `unknown` (never `unsupported`) on platforms that have a hybrid SDK; `LanguageModel.availability()` values `unavailable`, `downloadable`, `downloading` and `available` SHALL map to unsupported (with a reason), downloadable, downloading and ready; a missing `LanguageModel` SHALL map to unsupported with the reason `no_prompt_api`; and opening Settings, Inference SHALL refresh the status before the model card shows a non-checking state.

**Validates: Requirements 2.14, 2.15**

Property 15: Display name limits

_For any_ string, the display name check SHALL accept it exactly when, after control characters are removed, it has 1 to 80 characters and is not only spaces, and the design, `firestore.rules` and the Dart constant SHALL state the same maximum.

**Validates: Requirements 2.17, 3.13**

## Fix Implementation

### Changes Required

#### Part A: Age

**Pure function.** New `app/lib/core/age/age.dart` (no Flutter or Firebase imports), moved out of `features/onboarding/onboarding_logic.dart` because credit requests and the privacy settings also use it:

```dart
/// Youngest age the birth month and year allow, in UTC. The birthday is assumed to be the last day of the birth month.
int youngestAge({required int birthYear, required int birthMonth, required DateTime now}) {
  final utc = now.toUtc();
  return utc.year - birthYear - (utc.month > birthMonth ? 0 : 1);
}
bool isValidBirth({required int birthYear, required int birthMonth, required DateTime now, int maxAge = 120});
AgeBand ageBand({required int birthYear, required int birthMonth, required DateTime now, required ConsentConfig config});
```

`AgeBand`, `minorBlocked` stay available from `onboarding_logic.dart` through an `export`. `selectableBirthYears` now runs from `currentYear - minimumAge + 1` down (the first year that is always refused, so a too-young user can say so; this keeps the intent of the old "plus one" comment) and moves with the month rule.

**Clock.** New `ageClockProvider` (`DateTime Function()`, default `() => ref.read(serverClockProvider).now().toUtc()`) in `core/age/age_providers.dart`. `onboarding_controller.dart` (`band`, `complete`), `onboarding_page.dart` and `credit_request_providers.dart` read it instead of `DateTime.now()`. Tests override it. The Privileged_Backend uses its own server time, also UTC, so client and backend agree on month boundaries.

**Profile model and repository.** `UserProfile.birthMonth` (`int?`, next to `birthYear`); `ProfileRepository.create/update` and `FirestoreProfileRepository` take `birthMonth` and send only fields that changed (`'birthMonth': ?birthMonth`). `onboarding_controller.complete` uses a pair: `existing` year and month when both are stored, else the draft pair; it sends `birthYear` and `birthMonth` only when the stored value is null (the write-once rule makes an unchanged value harmless). `OnboardingDraft` gains `birthMonth`; `profileDone` needs both; `fromJson` stays tolerant. `credit_request_providers.needsParentalConsent` needs both fields, else returns false as before (an incomplete profile never reaches it because the Route_Guard sends it to onboarding).

**UI (one screen).** `_ProfileStep` shows the name field, then a row with a month dropdown and a year dropdown, then one helper line. Month names come from `DateFormat.MMMM(locale)` of `intl` (already a dependency), so no 12 extra keys. Slang keys in `app/lib/i18n/en.i18n.json` (the only language file today; every new key must exist in each file at the time it is added): `onboarding.birthMonth` "Month of birth", `onboarding.birthDateHelp` "We only ask for the month and year, to apply the right privacy rules." (replaces `birthYearHelp`, which is removed together with its uses). `tooYoungMessage` is unchanged.

**Rules** (`firestore.rules`):

```
function profileKeys() { return ['uid','displayName','avatar','birthYear','birthMonth','locale','inferencePreference','onboardingComplete',
  'lastActiveWorkspaceId','schemaVersion','createdAt','updatedAt']; }
// in profileTypesOk(d):
(!('birthYear' in d) || d.birthYear is int) &&
(!('birthMonth' in d) || (d.birthMonth is int && d.birthMonth >= 1 && d.birthMonth <= 12 && 'birthYear' in d)) &&
(d.get('onboardingComplete', false) != true || ('birthYear' in d && 'birthMonth' in d)) &&
// in update:
(resource.data.get('birthMonth', null) == null || !changed().hasAny(['birthMonth'])) &&
```

The last `profileTypesOk` line enforces "not valid for onboarding completion" (Requirement 5 criterion 14) on create and update. This is a stricter reading than "the client does not prompt"; see Decisions for the user.

**Tests and vectors.**
- `shared/age/vectors.json` with `youngestAge` rows `{birthYear, birthMonth, nowYear, nowMonth, nowDay, expected}`, `ageBand` rows `{..., minimumAge, consentAge, expected}` and `validBirth` rows. Dart: `app/test/core/age/age_vectors_test.dart` (reads `../shared/age/vectors.json` like `credit_math_vectors_test.dart`).
- TypeScript: `tools/operator/src/age.ts` and `age.test.ts` (vitest, reads `../../shared/age/vectors.json`). This is the module the Privileged_Backend imports for Requirement 44 criterion 8 when it is built; no backend code exists in the repository yet. Operator tools compute no age today (checked).
- Rules tests in `tests/firestore-rules`: `helpers.ts` `profile()` gets `birthMonth: 6`; `immutable.test.ts` adds `birthMonth` to the immutable field list (value changed to a different valid month) and a test that a missing month can be set once; `malformed.test.ts` adds `typed: birthMonth '6'`, plus a new case file `age-fields.test.ts` for out of range (0, 13, 1.5), month without year, and `onboardingComplete: true` without either field; `tools/operator/src/credit-request.property.emulator.test.ts` seed adds `birthMonth: 1`.

#### Part B: Update check

**Files:** `core/services/app_update/build_source_web.dart`, `build_source.dart`, `update_logic.dart`, `app_update_providers.dart`, and `build_source_stub.dart`.

- URL: `Uri.parse(web.document.baseUri).resolve('version.json')` plus `?t=<millis>`. `document.baseURI` honors the `<base href="/">` of `web/index.html`, so any route yields `/version.json`. Fetch with `cache: 'no-store'` through `web.window.fetch` (the `http` call and its extra header are dropped).
- `readDeployedBuild()` now returns `BuildIdentity?` (stub returns null). New pure `parseBuildIdentity(String body)` in `update_logic.dart`: `jsonDecode`, require an object with a non-empty string `version` and a `build_number` that is a non-empty string or an integer (Flutter writes `{"app_name","version","build_number","package_name"}`); anything else, including HTML, returns null. `BuildIdentity` is a value class (`==` on both fields).
- `AppUpdate.check`: the baseline is set by the first valid identity only (a null read leaves `_baseline` null and the next valid read becomes the baseline); `deployedBuildChanged(BuildIdentity? baseline, BuildIdentity? latest)` compares identities. Under `flutter run` the dev server answers an unknown path with the start page and a success status (per `bugfix.md`; not run here), which now parses to null, so no baseline and no banner. Firebase Hosting rewrites `**` to `/index.html`, so the same protection covers a deployment where `version.json` is missing.
- Optional hosting hardening (not required by the fix): add a `Cache-Control: no-cache` header for `/version.json` in `firebase.json`, like `/index.html`. The `?t=` parameter and `no-store` already bypass caches.

#### Part C, E, F: Model feature status

**Model.** New pure `core/capability/model_feature_status.dart`:

```dart
enum ModelFeatureStage { checking, notSupported, needsDownload, downloading, verifyingFile, verifyingModel, ready, failed, couldNotVerify }
sealed class SupportVerdict { pending | supported | unsupported(reason) | inconclusive(reason) }
sealed class InstallVerdict { unknown | missing | downloading(fraction) | verifying(fraction) | installed | downloadFailed(code) }
sealed class CheckVerdict  { none | running | passed | failed(code) | error(code) | timedOut }
ModelFeatureStatus decideModelFeatureStatus(SupportVerdict, InstallVerdict, CheckVerdict);  // order of Property 8
```

Reason codes (analytics-safe, mapped to slang text): `webkit`, `no_hardware_webgpu`, `no_prompt_api`, `device_not_eligible`, `flag_off`, `not_listed`, `no_engine`; failures `open_failed`, `delegate_unavailable`, `timeout`, `quality_failed`, `error`.

**Per feature wiring** (providers next to each feature, each watching the model pack state):
- *Semantic search*: `decideSemanticStatus` keeps `SemanticStatus` for the existing consumers but takes the new verdicts: WebKit first (`nativeAppRecommended`), then flag or listing (`unavailable` with reason), then support (probe `unavailable` gives `unavailable` with `no_hardware_webgpu`; probe not yet run gives the new `SemanticStatus.checking`), then install (`modelMissing`, `downloading`), then opt-in (`optedOut`), then the check (`verifying`, `ready`, `unavailable` only for a failed verdict, new `couldNotVerify`). `model_settings.dart` shows the toggle and card for every status except `nativeAppRecommended` and `unavailable`, and shows the reason text with `unavailable`.
- *Local_TTS*: support is `Probe.textToSpeechSupported` (native) and supported on web (the package query offers the CPU delegate there); install is `modelPackState[phonon]`; check is the Self_Test outcome.
- *Hybrid*: support, install and check come from the bridge status (see Part F below), install `downloadable` is `missing`, `downloading` is `downloading(progress)`, `ready` is `installed`.

**Capability controller** (`capability_providers.dart`):
- `SelfTestCase` gets `bool get needsModel` (default false) and `Future<void> reset()` (default no-op). `_runSelfTests` and `retestUnverified` skip cases whose model is not installed (`modelInstalledProvider(feature)`: the manifest-checked `FileState.ready` of the feature's file, or `HybridReady`). A skipped feature records nothing and is not added to `_conclusive`, so the next `ensure` runs again.
- `_ensure` still runs probes first and records a conclusive probe verdict, but its Self_Test step runs only when the model is installed.
- `_listenForModelPack` listens per model feature file (`ref.listen(modelPackStateProvider.select((s) => s[fileId]?.status))`): to `ready` runs `ensure(feature)`, to `missing` calls `_cache.invalidate(feature)`, removes the outcome and calls `case.reset()`. The hybrid listener already retests on `HybridReady`. This replaces the `modelPackReady` listener, which covers only required files.
- `CapabilityState` gains `Set<Feature> checking` and `Map<Feature, CheckReport> reports` (`CheckReport(at, reasonCode)`). `_ensure`, `retry` and `retestUnverified` add the feature to `checking` in a `try`/`finally`.
- `retry(feature)`: waits for a running check, drops `_conclusive`, the cached verdict, the outcome and calls every case's `reset()` (this clears `PhononSpeech._task`, `EmbedderHolder` and the hybrid state), then `ensure`, then writes the `CheckReport`.
- `CapabilityResolver._state`: `failed` stays `unavailable`; `error` and `timedOut` become `FeatureState.inconclusive` (displayed as "could not be verified"), both carrying the outcome code in a new `FeatureResolution.reason`. `skipped` stays unproven. `announceable` is unchanged, so only a failed verdict or a demotion announces the fallback (Requirement 32 criterion 13).
- `SelfTestRunner._runOne` maps a thrown `SelfTestFailure(code)` to `error` with that code (analytics-safe); other exceptions keep `error`/`'error'`. Nothing else about caching changes: only `passed` and `failed` are written, and now only with the model installed.

**Probe fix.** `platform_specific_probes_web.dart` `_webGpuAdapter` reads `adapter.info`: unavailable when `info.isFallbackAdapter` is true, when the deprecated `adapter.isFallbackAdapter` is true, or when `vendor`, `architecture` or `description` match `/fallback|swiftshader|llvmpipe|software|lavapipe/i` (the package's own pattern). Empty strings never match. On the reference machine (`apple`, `metal-3`, empty, empty, not fallback) it returns available.

**Embedder delegate.** `MediapipeTextEmbedder.open` takes `Delegate delegate`. The opener queries `queryUniversalEmbedderCapabilities()` and passes `supportedDelegates.first`; an empty set throws `SelfTestFailure('delegate_unavailable')`. The `modelBytes` parameter is removed.

**Local_TTS opener and open failures.** `localTtsOpener` becomes:

```dart
final store = await ref.read(modelFileStoreProvider.future);
final handle = await openModel(store, kPhononFileId);        // throws SelfTestFailure('open_failed') when missing or unreadable
try { return await openPhonon(modelPath: handle.location); } finally { await handle.release(); }
```

`openPhonon({String? modelPath})` becomes `openPhonon(String modelPath)`; the pinned branch, `ModelStore.allowDownloads = true` and `phononInstalled()` are deleted, so the package can never start its own download. A package error during open becomes `SelfTestFailure('open_failed')` with the exception type logged. `PhononSpeech._task` and `EmbedderHolder` clear their cached future on failure (the holder already does; `PhononSpeech` gets the same `catchError`).

**UI.**
- `_LocalVoiceFile` and the search card call `ensure(feature)` from a post-frame callback when the file is already installed (not only on a change), and render from `ModelFeatureStatus`: needs download shows the download card, `verifyingModel` shows "Checking the voice", `failed` shows `capability.fallbackLocalTts`, `couldNotVerify` shows a new message with its reason.
- `FeatureUnavailableNotice` takes the resolution (state and reason code) instead of the hard-coded `FeatureState.unavailable`. For `localTts` the failed message is `fallbackLocalTts`, the could-not-verify message is `capability.localTtsCouldNotVerify`; the existing video-encoder and hybrid keys keep their meaning. The retry action reads `checking.contains(feature)`: while true it is disabled and shows a progress indicator (new `actionBusy` parameter on `StatusBanner`). When a run ends, a `Toast` shows `capability.retryResult` ("Checked just now. {reason}") or `capability.retryNowReady`.
- New slang keys (all in `capability`, `settings` and `search` groups): `capability.localTtsCouldNotVerify`, `capability.localTtsChecking`, `capability.couldNotVerify` (generic, with `{reason}`), `capability.retryResult`, `capability.retryNowReady`, `capability.reason.*` (one per reason code above), `search.reason.*`, `search.checking`, `search.couldNotVerify`.

#### Part D: Verification

**Interface** (`core/models/model_store.dart`): `ModelFileStore` gains `Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel})` and `Future<void> commit(String id)` documents "moves, never copies where the platform can". The store hashes because only it holds the platform file. `ModelDownloader` replaces `_checksum` with `store.sha256OfPart` and passes progress to a new `onVerifyProgress` callback; `ModelProvisioner` publishes `FileState(verifying, received: verified, total: size)`, so `DownloadCard` (verifying state) shows a determinate bar. `MemoryModelFileStore` keeps the `package:crypto` loop (tests only).

**Web.**
- `app/web/hash_worker.js`: a dependency-free streaming SHA-256 (about 3.5 KB), written for this change; no license or network dependency. Receives `{id, blob}`, reads with `blob.stream().getReader()`, calls `update` per chunk, posts `{id, progress}` at most every 100 ms (so at most 10 per second) and finally `{id, hex, ms, readMs, hashMs}`; errors post `{id, error}`. Prototype measured in Chrome 157 on this machine: byte-for-byte equal to `crypto.subtle.digest` for 0, 1, 55, 56, 63, 64, 65, 1000 and 2 327 524 bytes and for 128 MB; 133 MB/s (128 MB in 961 ms, 9 progress messages). Estimates: VAD 2.3 MB about 20 ms, Phonon 87 MB about 0.7 s, embedding 388 MB about 2.9 s, all off the main thread and unaffected by DDC because the worker is plain JavaScript. WebCrypto cannot hash a stream, and `hash-wasm` was not needed (its sha256 would be faster but adds a vendored binary; kept as an optional later step).
- Location and serving: `app/web/hash_worker.js` sits next to `db_worker.js`. `flutter run` serves `web/` at the root and `flutter build web` copies it to `build/web/`, so one relative URL works in both. The Dart side starts `web.Worker(Uri.parse(web.document.baseUri).resolve('hash_worker.js').toString())` so the `<base href>` applies. No Content-Security-Policy or header exists in `index.html` or `firebase.json`; if one is added, `worker-src 'self'` is needed (the worker is a same-origin file; cross-origin isolation headers do not affect it). The worker is created per hash and terminated afterwards, or terminated on cancel.
- Input: the store hands the worker a `Blob`: for OPFS the `File` from `getFile()`; for Cache Storage a `Blob` joined from the part entries. A `Blob` or `File` posts by reference, so the worker reads chunks from disk with no whole-file buffer and the same code serves both stores.
- If the worker cannot start (file missing, CSP), `sha256OfPart` throws and the downloader returns `DownloadFailed('verify_unavailable')` with the retry. There is deliberately no main-thread fallback: it would bring the freeze back and is the memory-fallback kind of silent degradation the spec rules out.
- `OpfsModelFileStore.commit`: remove any existing target, `part.move(id)` through `callMethod('move', id)` (not in the `web` 1.1.x typed API; feature-detected by `has('move')`), and fall back to the current copy only when `move` is missing or throws. Measured 0 ms in Chrome 157.
- `CacheStorageModelFileStore.commit`: Cache Storage has no rename, so commit keeps its existing write path (the rare fallback store; the OPFS move covers the common case). The hash worker still reads it as a `Blob`, so verification does not depend on this.

**Native.** `IoModelFileStore.sha256OfPart` runs `Isolate.spawn` with a `SendPort`: the isolate reads the `.part` file in 1 MiB chunks (`RandomAccessFile.read`), feeds `package:crypto`, and posts progress at most every 100 ms and the digest at the end (`Isolate.run` returns only a final value, so it cannot report progress). Reference speed on this machine: Dart VM 108 MB/s, so 388 MB takes about 3.6 s off the UI isolate. `commit` is already a `rename`.

**Step timings.** New `LogCode.modelVerifyTimings` (a numeric-only line, no free text) logged with `AppLog.debug` only when `kDebugMode`: `bytes`, `readMs`, `hashMs`, `commitMs`, `manifestMs`, `totalMs`. On web `readMs` and `hashMs` come from the worker (time awaiting `reader.read()` and time in `update`). The same fields feed the analysis in the Testing Strategy that explains the 2.3 MB VAD case. Expected shape: in `flutter run` the old main-thread hash dominates (about 0.5 s of `-O0`-class Dart plus 1 MB chunk yields); after the fix `hashMs` is about 20 ms and the sum of commit and manifest is a few milliseconds. In a release build the hash is not the dominant part of the download (388 MB over a typical connection takes far longer than 2.9 s).

#### Part G: One copy, `blob:` URLs

**Handle API** (`core/models/model_handle.dart`, pure):

```dart
abstract interface class ModelHandle {
  /// A file path (native) or a `blob:` URL (web). Valid until [release].
  String get location;
  Future<void> release();
}
Future<ModelHandle> openModel(ModelFileStore store, String id);   // pathOf first, then openUrl; throws SelfTestFailure('open_failed')
```

`ModelFileStore` changes: add `Future<ModelHandle?> openUrl(String id)` (null on native; the web stores return a handle), keep `pathOf`, and remove `readFile` from the interface (kept only on `MemoryModelFileStore` as a test helper). `OpfsModelFileStore.openUrl`: `getFile()` then `URL.createObjectURL(file)`; `release` calls `URL.revokeObjectURL`. `CacheStorageModelFileStore.openUrl`: build a `Blob` from the part blobs (or the committed entry's `response.blob()`), then the same. `FallbackModelFileStore` delegates to the store that has the file. A store `delete` revokes outstanding handles of that id first.

**Consumers:**
- `embedder_providers.dart`: `openModel` then `MediapipeTextEmbedder.open(modelPath: handle.location, delegate: ...)`, `release()` in `finally` after `UniversalEmbedder.create` returns (the model is loaded by then).
- `speech_providers.dart`: as in the Local_TTS opener above.
- `onnx_loader.dart`: `openModel`, `OnnxRuntime().createSession(handle.location)`, `release()` in `finally`. `model_source*.dart` (`modelLocationFromBytes`, `releaseModelLocation`) are deleted.
- `kIsWeb` branches in these files are deleted: the handle hides the platform.

All three loaders take the `blob:` URL (V1, V2). Open point 2 covers a package upgrade that changes a loader.

**Release timing.** The handle is released (URL revoked) as soon as the package call that loads the model has returned (the task or session exists), never earlier, because a fetch after revoke fails (V1).

**Removing the duplicate cached copy.** Remove the `openPhonon` pinned-model fallback and every `ModelStore.allowDownloads = true`. On the first web start after this change, a one-time step in the bootstrap's lazy model setup (not on the critical path) calls the package's `ModelStore().clear()` to delete the Phonon copy that an earlier build cached in `mediapipe-models-v1`, then stores the device preference flag `legacyPackageModelCacheCleared`. It runs again only if the call threw.

**No fallback.** The implementation is optimistic: Phonon, the embedder and onnxruntime-web receive a `blob:` URL (V1 read the loaders; the real 87 MB and 388 MB files were not loaded end to end here). There is no `modelBytes` path and no write into the package's cache. The user tests the real files and reports any failure; a failing load surfaces as `SelfTestFailure('open_failed')` with the exception type logged.

#### Part F: Hybrid

**Status.** Add `HybridUnknown` to `HybridStatus` (initial state of the web and channel bridges; `UnsupportedHybridBridge` keeps `HybridUnsupported` because that is known). `HybridUnsupported` gains `reason` (`no_prompt_api`, `device_not_eligible`, `no_sdk`, `unknown`) included in equality. `capabilities` returns `none` for `HybridUnknown`. All `switch` statements over the sealed class gain the case (`OnDeviceModelCard`, `inference_router.dart` treats it as not ready, `capability_providers._withHybrid`). The probe result becomes: `HybridUnsupported` is unavailable, `HybridFailed(availability_failed)` and `HybridUnknown` are inconclusive, anything else available.

**Web bridge.** `_readStatus`: a missing `LanguageModel` global gives `HybridUnsupported('no_prompt_api')`; `availability()` results `unavailable` gives `HybridUnsupported('device_not_eligible')`, `downloadable` gives downloadable, `downloading` gives downloading and `available` gives ready; an exception gives `HybridFailed('availability_failed', retryable)`. `HybridCodec.status` maps the same strings. `prepare()` is unchanged (initialises through `GenerativeModel.initializeDeviceModel(onProgress)`, which the Firebase reference documents as requiring a user gesture and reporting progress from 0 to 1) and must be called from the tap handler.

**Settings, Inference.** `InferenceSettings` becomes a `ConsumerStatefulWidget`: in a post-frame callback it calls `capabilityController.ensure(Feature.hybrid)`, which refreshes the bridge, whatever the preference, and again when the preference changes to on-device. The card renders from `ModelFeatureStatus`:
- `checking`: spinner and "Checking the on-device language model".
- `notSupported`: the reason text; on web `no_prompt_api` says that Chrome 139 or newer on desktop with on-device AI enabled in `chrome://settings/ai` or the browser flags is needed, and `device_not_eligible` says the device does not meet Chrome's requirements (storage, GPU or memory). No user-specific instructions.
- `needsDownload`/`downloading`/`failed`: a `DownloadCard`-style card: the Download button (the tap is the user gesture), a progress ring from `HybridDownloading.progress`, a retry on failure. No cancel (the Prompt API download cannot be cancelled through the SDK) and no size (Chrome does not report it).
- `ready`: "Ready".
The heading and body say: "On-device language model: used for study tools and summaries. It is separate from the voice models (voice activity and turn detection, on-device voice) and the search model." (key `settings.onDeviceModelDescription`). `settings.onDeviceUnsupported` becomes a reason-keyed family (`settings.onDeviceReason.noPromptApi`, `.deviceNotEligible`, `.noSdk`). Apple Intelligence and native messages stay.

Open point 1 (below) covers the options passed to `availability()`.

#### Part H: Main design text

`design.md` of `dwino-ai-platform` states `displayName` 1 to 80 characters in the rules sketch (create and update). Updated in the same pass as the other main-design edits (see Main design edits below).

#### Main design edits

`.kiro/specs/dwino-ai-platform/design.md` is updated to match: `UserProfile` model table and the onboarding screen (`birthYear` plus `birthMonth`, one screen); the Firestore field table and the rules sketch (`birthOk`, write-once month, completeness); the Minors and consent paragraph (one pure age function, UTC, one clock); Model_Pack text (Local_TTS `modelPath`, no package download, one copy with `blob:` handles, no `readFile`, one-time clearing of `mediapipe-models-v1`, no bytes or package-cache fallback); Verify (hash worker or isolate, determinate progress, move on commit, step timings); the capability section (`inconclusive` also means could not be verified, status order, Self_Test only with the model installed); Settings, Inference (checking, three states, wording separate from voice and search models); the web update check (`version.json` from the base-href root, parsed identity); the display name 1 to 80 in both rules sketches. Property 30 names `birthMonth`.

### Open points

1. **Hybrid availability options.** The options the SDK passes to `LanguageModel.create` (text input, image input, output language) must be the options passed to `availability()`, per Chrome's guide. The bridge passes none today. Verify against the Firebase JS SDK 12.5 or newer source during implementation.
2. **Package upgrades.** `mediapipe_*` 0.4.0 loads and the Google runtime 1.2.3 were read as described in V1. A new package or runtime version must be re-checked for `fetch` of `modelPath`; the integration test with the real files catches a change.
3. **Firefox and Safari.** Blob URL loads, `move()` and `createObjectURL` of OPFS files were measured only in Chrome 157.

### Decisions for the user

1. **TypeScript age module location.** `tools/operator/src/age.ts` (tested with the shared vectors) because no backend code exists yet. Alternative: wait and create it with the Privileged_Backend in Phase S. Recommended: now, so the shared vectors are checked on both languages.
2. **Rules enforce completeness.** The rules reject `onboardingComplete: true` without `birthYear` and `birthMonth`. Alternative: leave this to the client. Recommended: enforce, since the spec says such a profile is not valid.
3. **Year picker upper bound.** From `currentYear - minimumAge + 1` (first always-refused year), keeping the intent of the old "plus one". Alternative: start at `currentYear - minimumAge`, which hides the year of a 12-year-old born in the latest months.
4. **Could-not-verify reuses `FeatureState.inconclusive`** with a reason code, instead of a new enum value. Alternative: a new `FeatureState.couldNotVerify`. Recommended: reuse (the handling is identical: not blocked, not announced, retry shown).
5. **No main-thread hash fallback.** A missing worker file fails the verification with a retry. Alternative: fall back to the Dart hash (freezes the page).

## Testing Strategy

### Validation Approach

Two phases: surface counterexamples on the unfixed code, then verify the fix and preservation. Backend and rules tests run with the commands in the tech notes (`bun install`, `npm test` in `tests/firestore-rules/` and `tools/operator`). App tests run with `flutter test`; regenerate code first (`dart run build_runner build --delete-conflicting-outputs`), since `app/lib/generated/` is committed and CI checks it. Translation parity runs with `dart run tool/check_translations.dart`.

### Exploratory Bug Condition Checking

**Goal**: Surface counterexamples before the fix and confirm the root causes. If one is refuted, re-hypothesize.

**Test Plan**: Write the tests below against the current code and expect each to fail.

**Test Cases**:
1. **Age boundary** (A): `ageBand(2013, now: Nov 2026, minimum 13)` expects `adult` (for Consent_Age 13) or `minor`, gets `belowMinimum` (will fail on unfixed code).
2. **Version URL and fallback** (B): feed `deployedBuildChanged` two different HTML bodies, and resolve the URL on route `/a/b` (will fail on unfixed code).
3. **Evaluation order** (C): fake probes available, model file missing, Self_Test case that throws `embedding_model_not_installed`; expect `needsDownload`, get `unavailable` (will fail on unfixed code).
4. **Delegate** (C, V4): with a fake capability query that supports only GPU, `MediapipeTextEmbedder.open` without delegate throws `RuntimeUnavailableException` (will fail on unfixed code). Also run on Chrome with the real package once the model is available.
5. **Voice open** (E): store with the file installed and `pathOf` null; `localTtsOpener` throws `local_tts_not_installed` (will fail on unfixed code).
6. **Retry** (E): `retry` leaves no `checking` state and no report (will fail on unfixed code).
7. **Hybrid initial status** (F): a new `WebHybridBridge` reports `HybridUnsupported` before `refresh` (will fail on unfixed code; needs a JS-interop fake or the conformance suite).
8. **Hash blocks** (D): in a browser test (`flutter test --platform chrome` or a manual run), measure the longest main-thread task during verification of a 32 MB file (will fail on unfixed code); log `readMs`, `hashMs`, `commitMs`, `manifestMs` for the 2.3 MB file in `flutter run` and in `flutter run --release`.
9. **Copies** (G): count `Uint8List` allocations of the model size in `embedder_providers` with a fake store (will fail on unfixed code); in Chrome, check the heap does not grow by the file size when loading.

**Expected Counterexamples**:
- Age 12 for a user born in October 2013 in November 2026; reload banner on an HTML fallback; `unavailable` with the model missing; the embedder open throwing for the delegate; the voice open throwing for a missing path.
- Possible causes beyond the hypothesized ones: another consumer of `DateTime.now()` for age, a `HybridStatus` consumer that treats `unknown` as supported, or a Cache Storage store whose `commit` order differs from OPFS.

### Fix Checking

**Goal**: For all inputs where the bug condition holds, the fixed system gives the expected behavior.

**Pseudocode:**
```
FOR ALL input WHERE isBugCondition(input) DO
  result := fixedSystem(input)
  ASSERT expectedBehavior(result)   // Properties 1, 3, 5 to 15
END FOR
```

### Preservation Checking

**Goal**: For all inputs where the bug condition does not hold, the fixed system matches the original.

**Pseudocode:**
```
FOR ALL input WHERE NOT isBugCondition(input) DO
  ASSERT original(input) = fixed(input)
END FOR
```

**Testing Approach**: Property-based tests, because they cover many ages, read sequences, status combinations and chunk splits that example tests miss.

**Test Plan**: Observe the unfixed behavior first, then keep these as regression tests.

**Test Cases**:
1. **Age bands away from a threshold** (Property 4): generated years and months.
2. **Existing suites**: `download` property tests (resume, mismatch deletes) with the new `sha256OfPart` on `MemoryModelFileStore`; `fallback_model_store_test.dart` (OPFS then Cache Storage selection); the self-test runner cache tests (7 days, only `passed` and `failed` cached); `update_logic_test.dart` recommended-version tests; the semantic status tests for WebKit and keyword fallback; hybrid `inference_routing_property_test.dart` (status `HybridUnknown` added to the generated statuses, never ready); `string_literal` and `removed_capability_entries` static tests.
3. **Display name** (Property 15): the existing validation tests and the rules tests (`malformed.test.ts` oversize name).
4. **Native paths**: `pathOf` still returns the file path and `openModel` returns a path handle with a no-op release.

### Unit Tests

- `age_test.dart`: the formula, `isValidBirth`, `ageBand` with the shared vectors and the November/December/January examples; `selectableBirthYears`.
- `onboarding_logic_test.dart`: draft with year and month, `profileDone` needs both, `fromJson` tolerance, `OnboardingStep` order.
- `repositories_test.dart`: `birthMonth` sent only when set; `model_gen.dart` generates `birthMonth`.
- `update_logic_test.dart`: `parseBuildIdentity` (valid, integer build number, HTML, empty, missing fields, whitespace and key order), `deployedBuildChanged`; a web adapter test with an injected fetcher for the URL (`/version.json` from base href on route `/x/y`).
- `model_feature_status_test.dart`: the table of Property 8; `SemanticStatus` mapping.
- `capability_controller_test.dart`: Self_Test skipped without the model, run after the file turns ready, outcome dropped when it turns missing, `error` becomes `inconclusive` with a reason, `retry` busy flag and report, `reset` called.
- `local_speech_test.dart`: the opener uses the handle and releases it in `finally` (also when open throws); `PhononSpeech` does not keep a failed open.
- `model_store_test.dart`: `commit` moves (an OPFS fake that counts bytes written), marker commit on the Cache Storage fake, `openUrl` handle lifecycle, `delete` revokes, `readFile` absent from the interface.
- `hash_test.dart` (isolate): known vectors and chunk splits through `IoModelFileStore`; progress throttle with a fake clock.
- `hybrid_bridge_test.dart` and `hybrid_conformance.dart`: initial `HybridUnknown`, `availability()` mapping with a fake JS object, `no_prompt_api`.
- `feature_unavailable_notice_test.dart` (widget): busy disabled state, reason text, result toast; `inference_settings_test.dart`: checking, unsupported with reason, downloadable with a download button that calls `prepare`, downloading with progress, ready; the section opening calls `ensure` once.
- Rules (`tests/firestore-rules`): Property 6 cases, the display name minimum of 1 and maximum of 80.
- TypeScript: `age.test.ts` against the shared vectors.
- Hash worker (`app/test/web/hash_worker_test.dart` with `@TestOn('chrome')`, or a Node script run in CI against `hash_worker.js` with `Worker`-free harness): the digest of the sizes in Property 11 against `crypto.subtle.digest`.

### Property-Based Tests

- **Age** (Dart `kiri_check`, as in `model_download_property_test.dart`; TypeScript `fast-check`): Properties 3 and 4 over years 1900 to now, months 1 to 12, dates over 130 years.
- **Status decision** (Property 8): generate all combinations of the three verdict types, assert the order and that an error or timeout never yields `notSupported` or `failed`.
- **Capability event sequences** (Property 9): random sequences of use, install, remove, retry, restart with fakes; assert no Self_Test starts without the model and no non-verdict is cached.
- **Hash** (Property 11, 12): random bytes and chunk splits through the Dart reference and the JS worker (run in Chrome via the test above); progress monotone and at most 10 events per second with a fake clock.
- **Store lifecycle** (Property 13): random sequences of `openPart`, `add`, `commit`, `openUrl`, `release`, `delete` on `MemoryModelFileStore` with a handle model and, in Chrome, on the real OPFS store.
- **Update check** (Property 7): random sequences of valid and invalid reads.
- **Rules** (Property 6): `fast-check` over profile writes against the emulator, like `immutable.test.ts`.

### Integration Tests

- **Web, Chrome 157 (the user's browser), `flutter run -d chrome` and a release build:** full flow on the reference machine. Onboarding with month and year; Settings, models: semantic search shows the download card with the size, download, "Verifying" with progress and a responsive page, `verifyingModel`, then ready (this also exercises the delegate fix, the blob URL and the worker); the voice file downloads, verifies, shows "Checking the voice" then no fallback message; Settings, Inference shows checking and then a download card or ready. Check `chrome://on-device-internals` for the language model state used in the reasons.
- **Memory and copies:** in DevTools, confirm a single OPFS copy per file, the page heap does not grow by the file size when the embedding model loads, and the `mediapipe-models-v1` cache does not exist.
- **Browsers (user testing):** the blob URL load of the Phonon voice, the embedder and the ONNX models in Chrome with the real files, then in Firefox and Safari 26 (not verified here), and the Cache Storage store by forcing OPFS to throw. The user reports any issue.
- **Update check:** build with `flutter build web`, serve it with a Hosting-like rewrite, open a deep route, bump `build_number` in `version.json`, expect the banner only after the change; run `flutter run` and expect no banner.
- **Native (Android, iOS, macOS):** model download, hash progress through the isolate, file path loads for all models, one copy in application support, Apple Intelligence and Android on-device messages unchanged.
- **Rules and operator:** `npm test` in `tests/firestore-rules/` and `tools/operator/`; the CI job order of `.github/workflows/ci.yml` (codegen, `git diff --exit-code -- lib/generated`, translation check, analyze, test, rules tests, query-plan tests).
