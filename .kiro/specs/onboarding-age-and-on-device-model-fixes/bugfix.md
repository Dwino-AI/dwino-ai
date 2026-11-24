# Bugfix Requirements Document

## Introduction

Eight defects were found on the web build (Chrome 157 on Apple Silicon, dev flavor, run with `flutter run`) after the startup and capability rework. Each clause is tagged with its issue letter. The Expected Behavior clause with the same number answers the Current Behavior clause of that number. The app is not live: there are no existing users, so no clause asks for a migration, a backward-compatible read or a prompt for old profiles.

- **A. Age from birth year only (1.1 to 1.4).** Onboarding asks only for the birth year, so a user born in 2013 is refused in November 2026 although a user born in October 2013 is already 13. The fix adds the birth month and changes Requirement 4 criterion 4, Requirement 5 criteria 1 and 2, Requirement 44 criterion 8, the stored profile, the Firestore rules and tests, the shared test vectors and the onboarding texts.
- **B. False "new version" banner (1.5, 1.6).** "A new version of Dwino AI is ready. Reload to use it." appears although no newer build exists. The banner is about a newer deployed web build (Requirement 16 criterion 9), not about the version limits.
- **C. Semantic search shown as unavailable (1.7, 1.8).** Settings shows "Search by meaning isn't available on this device" on a machine whose WebGPU adapter is a hardware one (vendor `apple`, architecture `metal-3`).
- **D. Download verification freezes the page (1.9, 1.10).** The SHA-256 check blocks the page and is slow, even for the 2.3 MB VAD file.
- **E. On-device voice reported unavailable (1.11 to 1.13).** After the voice file is downloaded and verified, the voice is reported unavailable and "Try again" shows no effect.
- **F. Misleading on-device language model message (1.14, 1.15).** Settings, Inference says the device has no on-device model, although that section is about the on-device language model for study tools, which is not the voice or search model.
- **G. Model files stored or loaded twice on web (1.16).** The voice package keeps its own download, the embedding model is read fully into memory and the ONNX models are copied into blobs.
- **H. Display name limit stated twice (1.17).** The design says 60 characters in the rules sketch while Requirement 4 criterion 4 and `firestore.rules` say 80.

Three states apply to semantic search, the Local_TTS voice and the on-device language model, and are defined in Requirement 32 criteria 18 to 20: (a) not supported, (b) supported but the model is not downloaded, (c) installed, where the Self_Test runs and may fail. Clauses 1.7, 1.8, 1.11 to 1.15 and 2.7, 2.8, 2.11 to 2.15 apply them.

The user's `app/assets/config/config_default.json` edits (Consent_Age 13, hybrid inference flag on) are deliberate defaults, not defects.

## Bug Analysis

### Current Behavior (Defect)

1.1 (A) WHEN a user picks a birth year equal to the current year minus the Minimum_Age (for example 2013 in November 2026 with a Minimum_Age of 13) THEN the system treats the user as below the Minimum_Age and refuses the account, even when the user already turned 13 earlier in the year.

1.2 (A) WHEN the system decides the age band of a user (Minimum_Age check, parental-consent step, blocking of the Tutor and Companion_Tools, disabling of analytics and crash reports, credit requests) THEN the system uses the birth year alone and assumes the user has not had the birthday this year, so the user stays in the younger band for up to 12 months after the real birthday.

1.3 (A) WHEN onboarding asks for age information THEN the system asks and stores only the birth year, the helper text says that only the year is asked, and the Firestore rules know no birth month field, so no accurate age can be computed.

1.4 (A) WHEN another component needs the age (the invite redemption of Requirement 44 criterion 8 in the Privileged_Backend, the credit request check, operator tools) THEN there is no shared month-aware age computation or shared test vector, so each component can decide differently.

1.5 (B) WHEN the web app checks for a newer deployed build on a page whose address is not the site root (for example after the redirect to the onboarding page) THEN the system requests the version file relative to the current route, receives the app's start page or another wrong answer, and shows "A new version of Dwino AI is ready. Reload to use it." although no newer build was deployed.

1.6 (B) WHEN the check for a newer deployed build receives something that is not the version file (for example the app's own start page returned with a success status as a fallback, as the `flutter run` development server does for unknown paths) THEN the system compares the raw text with the earlier answer and treats any difference as a newer build.

1.7 (C) WHEN the user opens the models and downloads screen on a browser whose WebGPU adapter is a hardware adapter, with the semantic search flag on THEN the system shows "Search by meaning isn't available on this device. Search by words works everywhere.", hides the search toggle and, when the model is not downloaded, hides the download card, and gives no reason.

1.8 (C) WHEN the embedder Self_Test runs before the embedding model is installed, or ends in an error instead of a failed verdict (the missing-model error, a model that could not be opened, a timeout), or the semantic search status is evaluated in the wrong order (the Self_Test before the installed check) THEN the resolver maps the error to "unavailable", the result is cached, no re-evaluation happens when the model is installed, and "Try again" gives no loading state and no visible feedback when the result is unchanged.

1.9 (D) WHEN a model file finishes downloading on the web and its SHA-256 checksum is verified THEN the system hashes the file on the page's main thread and the page freezes (animations stop, input is blocked) for a time that grows with the file size.

1.10 (D) WHEN the verifying state is shown THEN the system shows no progress, the step is slow even for the 2.3 MB VAD file, the cost of each step (read, hash, commit, manifest write) is unknown, and the verified file is read and copied again after verification instead of being moved.

1.11 (E) WHEN "Use on-device voice" is on and the Local_TTS voice file has been downloaded and verified on web THEN the system opens the voice through the voice package's own pinned download into its own Cache Storage (`mediapipe-models-v1`), because the model store has no file path on web, so the file the app downloaded is not used and may be downloaded twice, the check ends with `local_tts_not_installed`, and "On-device voice isn't available here, so the tutor uses cloud voice, which costs credits." is shown and stays.

1.12 (E) WHEN the user presses "Try again" on a feature unavailable message (voice, search, hybrid inference, video encoder) THEN the system shows no loading state and no visible change, and the same message is shown again.

1.13 (E) WHEN the Local_TTS voice is stored but its check has not finished, timed out, or ended in an error because the stored file could not be opened THEN the system reports the voice as unavailable, the same as a voice whose output failed the quality check, gives no distinct message and no result code.

1.14 (F) WHEN the user opens Settings, Inference with "On this device first" selected, in a browser that offers Chrome's on-device model (Chrome 157 on a desktop) THEN the system shows "This device or browser has no on-device model, so the cloud is used." and offers no Download action, because the Hybrid_Bridge status starts as unsupported and nothing refreshes it when the section opens.

1.15 (F) WHEN the on-device language model is unavailable, or supported but not downloaded THEN the system gives no reason, does not say that the message is about the on-device language model for study tools (separate from the voice and search models), and does not distinguish "not supported" from "not downloaded".

1.16 (G) WHEN a model file is stored on web THEN the system keeps more than one copy or loads it fully into memory: the Local_TTS voice package keeps its own download besides the app's file, the embedding model (about 387 MB) is read into Dart memory with `readFile`, and the ONNX models (VAD, Turn_Detector) are read as bytes and copied into a blob.

1.17 (H) WHEN the design describes the profile rules THEN it limits the display name to 60 characters, while Requirement 4 criterion 4 and `firestore.rules` set a maximum of 80.

### Expected Behavior (Correct)

2.1 (A) WHEN a user supplies a birth year and a birth month THEN the system SHALL compute the age conservatively as the youngest age the month allows: the birthday is assumed to be the last day of the birth month, so a user born in month M of year Y counts as N years old from the first day of month M+1 of year Y+N, and a user born in the current month does not yet have that age. For example, in November 2026 a user born in October 2013 is 13 and a user born in November 2013 is 12 until 1 December 2026.

2.2 (A) WHEN the system decides the age band of a user, in the Minimum_Age check, the parental-consent step, the blocking of the Tutor, Companion_Tools, analytics and crash reports, and credit requests, THEN the system SHALL use one shared age computation based on birth year and month, with the current date from a single injectable clock on the client and from server time in the Privileged_Backend.

2.3 (A) WHEN onboarding asks for age information THEN the system SHALL ask for the birth month and the birth year, and never the day. The system SHALL store `birthMonth` (1 to 12) next to `birthYear` as write-once fields, SHALL show helper text that says month and year are asked only to apply the right privacy rules, and SHALL provide the new texts in every language file. The Firestore rules SHALL accept `birthMonth` only as an integer from 1 to 12 and only together with `birthYear`, SHALL keep both write-once, and SHALL have matching rules tests. The system SHALL NOT migrate existing profiles or prompt for a missing month: onboarding cannot complete without a birth month.

2.4 (A) WHEN the invite redemption of Requirement 44 criterion 8, the credit request check or any operator tool computes an age THEN the system SHALL use the same month-aware computation, and the Dart and TypeScript implementations SHALL pass the same test vectors in `shared/`, including month boundaries (birth month equal to, before and after the current month, and the December to January rollover).

2.5 (B) WHEN the web app checks for a newer deployed build, on any page address, THEN the system SHALL request the version file from the application base address (the base href root) and not from a path relative to the current route, and SHALL show the reload banner only when a newer deployed build exists.

2.6 (B) WHEN the check receives something that is not a valid version file (not a success status, not valid JSON, or without a build identity, such as the start page returned as a fallback) THEN the system SHALL treat the check as not readable and SHALL NOT prompt. WHEN two reads are valid THEN the system SHALL compare the parsed build identity (version and build number), not the raw text. WHEN the app runs under `flutter run`, THEN the system SHALL show no reload banner unless two valid reads differ.

2.7 (C) WHEN semantic search is evaluated THEN the system SHALL resolve it to one of three states (Requirement 32 criterion 18). (a) Not supported, when the browser is WebKit (Safari or any iOS browser) or has no hardware WebGPU adapter: the system SHALL show the unavailable message with the reason in plain language. (b) Supported but the embedding model is not downloaded: the system SHALL show the download card with the size, never an unavailable message. (c) Installed: the system SHALL show the toggle and model card as verifying and then ready, and SHALL show unavailable only when the Self_Test fails with the model present. On the reference machine (hardware adapter `apple` / `metal-3`) semantic search SHALL be supported.

2.8 (C) WHEN the embedder Self_Test would run THEN the system SHALL run it only after the embedding model is installed and verified, SHALL show a checking state while it runs, SHALL treat a Self_Test that ended in an error as "could not be verified" with its reason and not as "not supported", SHALL NOT cache a missing-model result or an error, and SHALL evaluate again when the model becomes installed. The "Try again" action SHALL follow clause 2.12.

2.9 (D) WHEN a model file has been downloaded on the web and its checksum is verified THEN the system SHALL compute the SHA-256 incrementally in a Web Worker (a small streaming wasm or JavaScript implementation, since WebCrypto cannot stream) that reads the stored file in chunks with no whole-file buffer, and SHALL keep the main thread free. On Android, iOS and macOS the system SHALL compute the hash in an isolate. A mismatch SHALL still delete the file and offer a retry.

2.10 (D) WHEN the verifying state is shown THEN the system SHALL show a determinate progress (bytes verified of total) that updates at most 10 times per second, SHALL NOT copy the verified file again where a move or rename exists (on web the Origin Private File System move), and SHALL log the duration of the read, hash, commit and manifest write steps in development builds. The design SHALL explain the cause of the slow 2.3 MB VAD verification from these timings and note that `flutter run` (DDC) is much slower than a release build, and verification SHALL NOT be the dominant part of the download in a release build.

2.11 (E) WHEN the Local_TTS voice file has been downloaded and verified THEN the system SHALL open the voice from the model store through the path that works on that platform (clause 2.16 on web), SHALL show a "checking the voice" state while the Self_Test runs, and SHALL show the fallback message only after the Self_Test or the engine has returned a failed verdict. WHEN the Self_Test passes THEN the system SHALL use the on-device voice and show no fallback message. A voice that is not downloaded SHALL show the download card, never the unavailable message.

2.12 (E) WHEN the user presses "Try again" on any feature unavailable or could-not-be-verified message THEN the system SHALL run the feature's probe and Self_Test again, drop the cached result, show a busy state (the action disabled with a progress indicator) until the run ends, and then show visible feedback with the new result, including "Checked just now" or the real reason when the result is unchanged.

2.13 (E) WHEN the stored Local_TTS voice cannot be opened for the engine, or its Self_Test ends in an error, THEN the system SHALL distinguish "could not be opened" (with its result code, logged) from "failed the quality check" in its state and message, and SHALL NOT show either as "not supported".

2.14 (F) WHEN the user opens Settings, Inference THEN the system SHALL call the real availability check (`ensure` of the hybrid feature, refreshing the Hybrid_Bridge status) before it shows the model card, SHALL start the Hybrid_Bridge status as unknown and not unsupported, SHALL show a checking state meanwhile, and SHALL then show one of three states: not supported (with the reason), supported but not downloaded (a download card with progress and failure through the Hybrid_Bridge, in the style of the voice model card), or ready.

2.15 (F) WHEN the Inference section describes the on-device model THEN the system SHALL state that it is the on-device language model (Chrome's built-in Prompt API with Gemini Nano through Firebase AI Logic hybrid mode) used for study tools and summaries, and that it is separate from the voice models (VAD, Smart-turn, Local_TTS) and the search (embedding) model. WHEN it is not supported THEN the system SHALL explain why (on web, for example, that Chrome 139 or newer on desktop with on-device AI enabled in `chrome://settings/ai` or in the browser flags is needed) without instructions specific to one user.

2.16 (G) WHEN a model file is stored on web THEN the system SHALL keep it once, in the model store (Origin Private File System, else Cache Storage), and SHALL expose it to packages as a `blob:` URL created from the stored file (`URL.createObjectURL`, disk-backed, not read into Dart memory), passed as the model path to the Local_TTS voice (Phonon), the embedding model and the ONNX models (VAD, Turn_Detector), and SHALL revoke the URL after the model is loaded. The system SHALL NOT enable the packages' own downloads or Cache Storage (`mediapipe-models-v1`), and on the first web start after this change SHALL delete the duplicate that an earlier build cached there. Android, iOS and macOS SHALL keep passing file paths.

2.17 (H) WHEN the design describes the profile rules THEN the design SHALL state a display name maximum of 80 characters, matching Requirement 4 criterion 4 and `firestore.rules`, with the minimum of 1 unchanged.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN a user's age is clearly on one side of a threshold whatever the month (for example a user who is 15 or older by year alone, or a user at least two years below the Minimum_Age) THEN the system SHALL CONTINUE TO classify the user in the same age band as before.

3.2 WHEN the computed age is below the Minimum_Age THEN the system SHALL CONTINUE TO refuse to create the account and show the age requirement. WHEN the computed age is at or above the Minimum_Age and below the Consent_Age and no parental consent is recorded THEN the system SHALL CONTINUE TO block the Tutor, Companion_Tools, analytics and crash reports and credit requests, and SHALL CONTINUE TO record parental consent as an append-only versioned record with guardian name and email.

3.3 WHEN the profile is read or written THEN the system SHALL CONTINUE TO keep `birthYear` with its name and meaning, SHALL CONTINUE TO send only the fields it changes, and SHALL CONTINUE TO treat an already stored birth year as immutable (Requirement 16 criterion 10).

3.4 WHEN a newer web build is really deployed (the version file changes between two valid reads) and the app checks on start or on foreground return THEN the system SHALL CONTINUE TO show the reload banner. WHEN the installed version is below the recommended version THEN the system SHALL CONTINUE TO show the dismissible update banner at most once per day, and WHEN it is below the minimum version THEN the system SHALL CONTINUE TO apply the minimum-version gate.

3.5 WHEN the version file cannot be read (network failure, timeout) THEN the system SHALL CONTINUE TO show no reload banner.

3.6 WHEN the browser is Safari or any browser on iOS THEN the system SHALL CONTINUE TO recommend the native app instead of semantic search. WHEN the browser has no hardware WebGPU adapter THEN the system SHALL CONTINUE TO use keyword search, SHALL CONTINUE TO show the warning once per device for a user-initiated search only, and SHALL CONTINUE TO stay silent for agent searches. The embedding model SHALL CONTINUE TO download only after an explicit user action.

3.7 WHEN a model download is interrupted, resumed, cancelled or finishes THEN the system SHALL CONTINUE TO resume from the last byte, show progress per file, write the manifest last, and, on a checksum mismatch, delete the file, never use it and offer a retry. The OPFS and Cache Storage selection by catching a failure SHALL CONTINUE TO apply.

3.8 WHEN the Local_TTS Self_Test really fails with the model installed, or the feature is demoted after 3 failures in a row at run time THEN the system SHALL CONTINUE TO use the cloud voice and show the fallback message once. A passed or failed Self_Test result obtained with the model installed SHALL CONTINUE TO be cached for 7 days per app version and platform.

3.9 WHEN the video encoder or hybrid inference has failed or was inconclusive THEN the system SHALL CONTINUE TO show its feature-specific message with a retry, now with the busy state of clause 2.12. Probes and Self_Tests SHALL CONTINUE TO run lazily, never at start-up.

3.10 WHEN the platform has no on-device model, or the preference is cloud only, or the hybrid flag is off THEN the system SHALL CONTINUE TO answer from the cloud with no user action, the Tutor SHALL CONTINUE TO run in the cloud whatever the preference, and the on-device model initialisation SHALL CONTINUE TO start from a user gesture. On Android, iOS and macOS the on-device status messages (including the Apple Intelligence message) SHALL CONTINUE TO appear as before.

3.11 WHEN a model is stored on Android, iOS or macOS THEN the system SHALL CONTINUE TO pass its file path to the packages and keep one copy in application storage.

3.12 WHEN the app starts THEN the system SHALL CONTINUE TO ship the deliberate defaults `consentAge` 13 and hybrid inference flag on in `app/assets/config/config_default.json`.

3.13 WHEN a user enters a display name THEN the system SHALL CONTINUE TO accept 1 to 80 characters, strip control characters and reject an empty name.
