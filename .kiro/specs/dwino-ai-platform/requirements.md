# Requirements Document

## Introduction

Dwino AI is an AI-powered e-learning platform whose core is a human-like AI STEM tutor. The tutor converses by voice with a student while both work on a shared interactive whiteboard. The student draws, speaks and uploads files. The tutor explains by speaking, writing, drawing, plotting and pointing on the same board.

Students sign up individually and bring exercises and homework to the tutor. Teachers sign up, supply instruction, exercises and programs that steer the tutor, onboard students through an invite code or link, group students, assign work, and review or replay every student session read-only.

The platform is a Flutter application (Android, iOS, macOS, web) built on Firebase Auth, Cloud Firestore and Firebase AI Logic. Firestore is the only data store, with its offline cache for resilience. Hybrid on-device inference powers companion tools. Voice activity detection, end-of-turn detection and text-to-speech run on-device. Semantic search runs on a local retrieval index synchronised incrementally from Firestore.

## Glossary

- **Platform**: The Dwino AI Flutter application together with its Firebase back end.
- **Student**: A signed-in user with the student role.
- **Teacher**: A signed-in user with the teacher role.
- **Tutor**: The AI STEM tutor agent that converses with a Student during a Tutor_Session.
- **Tutor_Session**: One tutoring conversation, stored as one Firestore document in `sessions`.
- **Session_Event**: One turn or event of a Tutor_Session, stored as its own document in `sessions/{id}/events`.
- **Whiteboard**: The shared drawing surface with a fixed logical size of 1600×1200 landscape units, used identically for Student ink, Tutor content, capture and Tutor coordinates.
- **Board_Action**: A Tutor instruction that changes the Whiteboard or camera (write text, write LaTeX, draw SVG, plot function, point or highlight, mark landmarks, focus viewport, edit or remove own element).
- **Student_Turn**: One captured segment of Student speech with synchronised 1 FPS Whiteboard frames, encoded as a video clip.
- **Turn_Video**: The encoded video bytes of a Student_Turn, stored in a Session_Event as a Firestore bytes field.
- **Cloud_Model**: The Firebase AI Logic hosted model `gemini-4-hydrogen` (LLM).
- **Cloud_TTS_Model**: The Firebase AI Logic hosted model `gemini-3.8-flash-lite-tts` (text-to-speech).
- **On_Device_Model**: A small model run locally through Firebase AI Logic hybrid inference, where the device supports one.
- **Hybrid_Bridge**: The native Android, Apple and web integration (platform channels and `js_interop`) that exposes Firebase AI Logic hybrid inference to Flutter, needed because the `firebase_ai` package does not support hybrid inference.
- **Inference_Preference**: The user setting with two values: `cloud_only` and `on_device_with_cloud_fallback`.
- **Companion_Tool**: One of Summarize, Translate, Quiz and True_False_Game.
- **True_False_Game**: The Companion_Tool challenge game with a Tutor-asks round and a Student-asks round.
- **VAD**: Voice activity detection using the Silero VAD v6 ONNX model (`silero_vad.onnx`) run through `flutter_onnxruntime`.
- **Turn_Detector**: The Smart Turn v3.2 int8 ONNX model (`smart-turn-v3.2-int8.onnx`) run through `flutter_onnxruntime`, which judges whether the Student has finished speaking.
- **Local_TTS**: Phonon text-to-speech through the `mediapipe_audio` package.
- **Retrieval_Index**: The local semantic index maintained through the `mediapipe_retrieval` package.
- **Link**: The relationship between one Teacher and one Student, created by redeeming an Invite.
- **Invite**: A Teacher-created code or link that a Student redeems to create a Link.
- **Group**: A named set of Students linked to one Teacher.
- **Assignment**: A Teacher-created task (instruction, exercise or program reference) targeted at one Student, one Group or all of the Teacher's Students.
- **Teacher_Guidance**: Instruction, exercises and programs a Teacher provides that the Tutor follows when tutoring that Teacher's linked Students.
- **Session_Observation**: A per-session note of at most two paragraphs, blank at start, that the Tutor updates with important observations only.
- **Student_Memory**: A single concise cross-session record of a Student's level, goals, preferences, learning patterns and confusions, revised by the Tutor.
- **Replay**: Read-only, video-like playback of a stored Tutor_Session by re-rendering its Session_Events.
- **Session_Summary**: An AI-generated summary of a Tutor_Session with observation highlights.
- **Model_Pack**: The two downloadable ONNX files (VAD and Turn_Detector) plus any Local_TTS assets.
- **Slang**: The `slang` Dart and Flutter internationalization package, which generates type-safe translation accessors from per-locale translation files.
- **Locale_Catalog**: The set of translation files managed with Slang, with one file per locale and English (`en`) as the base locale.
- **Security_Rules**: The Firestore Security Rules of the Platform.
- **Flavor**: A build configuration: dev, staging or production.

## Requirements

### Requirement 1: Authentication and account roles

**User Story:** As a new user, I want to sign up and sign in with email, Google or Apple, so that I can use the Platform as a Student or a Teacher.

#### Acceptance Criteria

1. THE Platform SHALL provide sign-up and sign-in through Firebase Auth with email and password, Google, and Apple.
2. WHEN a new user completes sign-up, THE Platform SHALL require the user to choose the Student role or the Teacher role before granting access to any other screen.
3. WHEN a user signs in, THE Platform SHALL route the user to the home screen that matches the stored role.
4. IF sign-in or sign-up fails, THEN THE Platform SHALL display a localized message that states the cause category (invalid credentials, network unavailable, account exists with another provider, cancelled) and allow retry.
5. WHEN a user requests account deletion, THE Platform SHALL delete the user's Firebase Auth account and all Firestore documents owned by that user after an explicit confirmation.
6. WHEN a user signs out, THE Platform SHALL stop all active listeners, clear in-memory user data and navigate to the sign-in screen.
7. WHERE Apple sign-in is available on the platform, THE Platform SHALL offer Apple sign-in on iOS and macOS.

### Requirement 2: Student onboarding and tutor access

**User Story:** As a Student, I want to start tutoring right after sign-up, so that I can get guidance on my own exercises and homework.

#### Acceptance Criteria

1. THE Platform SHALL let a Student start a Tutor_Session without belonging to any Teacher.
2. WHEN a Student creates a Tutor_Session, THE Platform SHALL create the session document and open the Whiteboard within 2 seconds on a connected device.
3. THE Platform SHALL list the Student's Tutor_Sessions ordered by most recent update, showing title, last-updated time and a Whiteboard thumbnail.
4. WHEN a Student selects a listed Tutor_Session, THE Platform SHALL resume the session with board contents and viewport restored.
5. WHEN a Student renames a Tutor_Session, THE Platform SHALL persist the new title.
6. WHEN a Student confirms deletion of a Tutor_Session, THE Platform SHALL delete the session document and its `events` subcollection.
7. WHILE the Student has no Tutor_Session, THE Platform SHALL display one primary New Session action.

### Requirement 3: Teacher invitations and student linking

**User Story:** As a Teacher, I want to invite students by code or link, so that I can assign work and review their sessions after they link with me.

#### Acceptance Criteria

1. WHEN a Teacher creates an Invite, THE Platform SHALL generate a unique code and a shareable link for that Invite.
2. THE Platform SHALL let a Teacher set an Invite expiry time and a maximum number of redemptions.
3. WHEN a Student redeems a valid Invite by code entry or by opening the link, THE Platform SHALL show the Teacher's display name and request the Student's explicit consent before creating the Link.
4. WHEN a Student gives consent, THE Platform SHALL create the Link and record the redemption count on the Invite in one atomic Firestore transaction.
5. IF an Invite is expired, revoked or has reached its redemption maximum, THEN THE Platform SHALL reject the redemption and display the reason.
6. WHEN a Teacher revokes an Invite, THE Platform SHALL reject all later redemptions of that Invite.
7. WHEN a Student removes a Link, THE Platform SHALL stop the Teacher's access to that Student's Tutor_Sessions and Assignments from that moment.
8. WHEN a Teacher removes a Link, THE Platform SHALL stop the Teacher's access to that Student's Tutor_Sessions from that moment and retain the Student's data.
9. THE Platform SHALL let a Student hold Links with more than one Teacher.
10. WHERE the application opens from an Invite link on a signed-out device, THE Platform SHALL preserve the Invite through sign-up or sign-in and then resume redemption.

### Requirement 4: Groups

**User Story:** As a Teacher, I want to group my linked students, so that I can assign work to a subset of them at once.

#### Acceptance Criteria

1. THE Platform SHALL let a Teacher create, rename and delete Groups.
2. WHEN a Teacher adds a Student to a Group, THE Platform SHALL require an existing Link between the Teacher and that Student.
3. WHEN a Teacher removes a Student from a Group, THE Platform SHALL stop including that Student in later Assignments to that Group and keep earlier Assignments unchanged.
4. WHEN a Link is removed, THE Platform SHALL remove the Student from all of that Teacher's Groups.
5. THE Platform SHALL allow a Student to belong to several Groups of the same Teacher.

### Requirement 5: Teacher guidance and assignments

**User Story:** As a Teacher, I want to give the Tutor my instruction, exercises and programs and assign tasks to students, so that tutoring follows what I teach.

#### Acceptance Criteria

1. THE Platform SHALL let a Teacher create, edit and delete Teacher_Guidance consisting of instruction text, exercises and programs, with optional file attachments.
2. WHEN a Teacher creates an Assignment, THE Platform SHALL require exactly one target type: a single Student, a Group, or all of the Teacher's Students.
3. WHEN a Teacher creates an Assignment, THE Platform SHALL accept an optional due date, instruction text, exercises and a reference to Teacher_Guidance.
4. WHEN an Assignment targets a Group or all Students, THE Platform SHALL resolve the target Students at creation time and store one per-Student assignment status record for each.
5. WHEN a Student opens an Assignment, THE Platform SHALL let the Student start a Tutor_Session linked to that Assignment.
6. WHILE a Tutor_Session is linked to an Assignment or to a Teacher with a Link, THE Tutor SHALL receive the applicable Teacher_Guidance as context.
7. THE Platform SHALL show each Student the Student's open Assignments ordered by due date, and show each Teacher per-Student completion status for each Assignment.
8. IF a Teacher edits an Assignment after creation, THEN THE Platform SHALL notify the targeted Students of the change in the Assignment list.

### Requirement 6: Teacher access to student sessions

**User Story:** As a Teacher, I want to see all sessions of my linked students, so that I can follow their progress and observations.

#### Acceptance Criteria

1. THE Platform SHALL let a Teacher list all Tutor_Sessions of each linked Student, including Session_Observations, Session_Summaries and Session_Events.
2. THE Platform SHALL deny a Teacher read access to Tutor_Sessions of any Student without an active Link to that Teacher.
3. THE Platform SHALL deny a Teacher any write access to Tutor_Session documents and Session_Event documents of Students.
4. WHEN a Teacher opens a Tutor_Session, THE Platform SHALL show the Session_Summary, the observation highlights and an action to start Replay.
5. WHERE a Teacher searches session content, THE Platform SHALL query the Retrieval_Index of the Teacher's linked Students' sessions and observations and return ranked results.
6. THE Platform SHALL display to each Student a clear statement that linked Teachers can review that Student's sessions, before the Student gives consent to a Link.

### Requirement 7: Whiteboard

**User Story:** As a Student, I want a shared whiteboard, so that I can draw my work while the Tutor draws its explanations.

#### Acceptance Criteria

1. THE Whiteboard SHALL use a fixed logical size of 1600×1200 units, shared by Student ink, Tutor content, capture and Tutor coordinates.
2. THE Whiteboard SHALL let the Student draw freehand with pen, finger or stylus, draw straight lines with drag preview and release commit, erase, undo, redo and clear.
3. WHEN the Student erases part of a stroke, THE Whiteboard SHALL split the stroke and leave a gap at the erased part, for both Student and Tutor content.
4. WHEN the Student requests clear, THE Whiteboard SHALL ask for confirmation before removing content.
5. THE Whiteboard SHALL render Tutor SVG, LaTeX, text and function plots on the same canvas layer as Student ink so that zoom, pan, layering and erasing behave identically.
6. THE Whiteboard SHALL provide a single pen colour picker.
7. THE Whiteboard SHALL autosave board state continuously to the Tutor_Session in Firestore with batched writes no more frequent than once every 5 seconds while the board changes.
8. WHILE a Tutor_Session screen is displayed, THE Platform SHALL lock the screen to landscape orientation on Android and iOS.
9. THE Whiteboard SHALL sustain at least 55 frames per second while the Student draws on a mid-range 2022 device.
10. THE Whiteboard SHALL provide a semantic description and a pointer-free alternative for every toolbar control, for screen readers.

### Requirement 8: Student voice turn capture

**User Story:** As a Student, I want to simply talk and draw, so that the Tutor hears and sees my work without buttons.

#### Acceptance Criteria

1. WHILE the microphone is unmuted, THE VAD SHALL detect speech start and end on audio frames processed on-device.
2. WHEN the VAD detects speech start, THE Platform SHALL begin a Student_Turn that records microphone audio and Whiteboard frames at 1 frame per second in sync.
3. WHEN the VAD detects 1 second of trailing silence, THE Turn_Detector SHALL judge whether the Student has finished speaking.
4. IF the Turn_Detector judges the Student unfinished, THEN THE Platform SHALL continue listening and keep the same Student_Turn open.
5. WHEN the Turn_Detector judges the Student finished, THE Platform SHALL encode the Student_Turn as a Turn_Video and send the turn to the Tutor.
6. WHEN a Student_Turn contains no detected speech and no Whiteboard change, THE Platform SHALL discard the turn silently and return to listening.
7. WHILE the microphone is muted, THE Platform SHALL perform no audio capture and display an unmistakable muted indicator.
8. THE Platform SHALL display the turn state (listening, capturing, sending, thinking) without covering Whiteboard content.
9. IF microphone permission is denied, THEN THE Platform SHALL continue in draw-only mode, display a dismissible hint and provide a path to re-enable permission.
10. THE Platform SHALL load VAD and Turn_Detector inference through `flutter_onnxruntime` on Android, iOS, macOS and web.
11. THE Turn_Detector SHALL receive audio through the Whisper feature extraction contained in the ONNX model, with only resampling to 16 kHz mono, 8-second windowing and padding performed in Dart, following the reference JavaScript implementations.
12. THE VAD SHALL process 16 kHz mono audio in the frame size and state handling that match the reference JavaScript implementation.

### Requirement 9: Tutor turns and Whiteboard playback

**User Story:** As a Student, I want the Tutor to explain by talking and drawing step by step, so that I understand my own work.

#### Acceptance Criteria

1. WHEN the Platform sends a Student_Turn, THE Tutor SHALL answer with plain spoken text, Board_Actions with optional accompanying speech, or both.
2. THE Platform SHALL play a Tutor reply as one ordered timeline of camera framing, action animation and that action's speech.
3. WHEN the Tutor draws a new element, THE Tutor SHALL assign the element an identifier and THE Platform SHALL allow the Tutor to later point at, edit or remove only elements it created.
4. THE Platform SHALL evaluate function plots on-device from an analytic expression and SHALL accept no plotted coordinates from the Tutor.
5. WHEN the Tutor requests landmark marks on its element, THE Platform SHALL compute landmark coordinates on-device from landmark names.
6. THE Platform SHALL prevent the Tutor from erasing or overwriting Student ink.
7. IF a single Board_Action is invalid, THEN THE Platform SHALL skip that action, continue the remaining actions and log the failure.
8. WHEN a Tutor Board_Action lies outside the Whiteboard bounds, THE Platform SHALL clamp the action to the bounds.
9. WHEN the Student manually pans or zooms during Tutor playback, THE Platform SHALL pause automatic camera tracking for the rest of that Tutor reply.
10. WHEN a Student speaks, draws or taps stop during Tutor playback, THE Platform SHALL halt speech within 200 ms and freeze drawing, leaving already-drawn content on the Whiteboard.
11. IF a halt trigger lasts less than 300 ms and contains no speech, THEN THE Platform SHALL resume playback from the start of the interrupted speech chunk.
12. WHEN the Tutor receives a Student_Turn, THE Tutor SHALL judge the turn as clear, unclear, not addressed to the Tutor, off-topic or incomplete, and respond with an answer, a specific clarifying question, silence, a brief redirect or a prompt to continue respectively.
13. WHEN a Tutor reply is interrupted, THE Tutor SHALL resume from the interrupted step, answer and offer to resume, or abandon the explanation if the Student changes topic.
14. WHEN a Student presents a new problem, THE Tutor SHALL invite an attempt or approach before offering a worked step.
15. WHILE a Student is stuck, THE Tutor SHALL escalate help in the order hint, guided step, worked step, and give a complete solution only after a genuine attempt or an explicit request after trying.
16. THE Tutor SHALL fix the Cloud_Model and its settings for a Tutor_Session at creation and the Platform SHALL not allow a change afterwards.

### Requirement 10: Context, video limits and transcription

**User Story:** As a Student, I want long sessions to keep working, so that the Tutor never stops because of request limits.

#### Acceptance Criteria

1. THE Platform SHALL send at most 7 Turn_Videos as video in one Cloud_Model request, which stays below the Cloud_Model limit of 10 video files per request.
2. WHEN a Tutor_Session holds more than 7 Student_Turns, THE Platform SHALL transcribe each older Student_Turn once in the background using the Cloud_Model, in parallel with the Tutor's reply, and persist the transcript in that turn's Session_Event.
3. WHEN a request includes a Student_Turn older than the 7 newest, THE Platform SHALL send the persisted transcript of that turn in place of its Turn_Video.
4. IF a transcript for an older Student_Turn is not yet available when a request is built, THEN THE Platform SHALL wait for that transcript up to 10 seconds and then send the request with a placeholder that marks the turn as untranscribed.
5. WHEN a Tutor_Session starts, THE Platform SHALL include in the Tutor context the Student_Memory, the Session_Observations of the Student's last 3 sessions and the applicable Teacher_Guidance.
6. WHEN the Tutor needs older history, THE Tutor SHALL search Session_Observations by date range, by content, or by both through the Retrieval_Index.
7. THE Platform SHALL limit each uploaded file to 45 MB and display a plain-language error for a file over the limit.
8. THE Platform SHALL stay below each Cloud_Model request size limit by compressing frames and audio in each Turn_Video, with a Turn_Video payload size of no more than 900 KiB per document.

### Requirement 11: Session Observation and Student Memory

**User Story:** As a Student, I want the Tutor to remember what helps me, so that guidance gets more personal over time.

#### Acceptance Criteria

1. THE Tutor SHALL maintain a Session_Observation for each Tutor_Session that starts blank, holds at most two paragraphs and holds only important observations.
2. THE Tutor SHALL update the Session_Observation with targeted text edits instead of full rewrites.
3. THE Tutor SHALL maintain one Student_Memory per Student that stays concise and is revised instead of appended without bound.
4. WHEN a Tutor_Session starts, THE Platform SHALL provide the Student_Memory to the Tutor.
5. THE Platform SHALL let a Student view and clear the Student's own Student_Memory.
6. THE Platform SHALL let a linked Teacher read the Session_Observations of that Teacher's Students and SHALL deny the Teacher access to the Student_Memory.

### Requirement 12: Session storage model

**User Story:** As a developer, I want each session and event stored as separate Firestore documents, so that sessions stay efficient to read, replay and secure.

#### Acceptance Criteria

1. THE Platform SHALL store each Tutor_Session as one document in the `sessions` collection.
2. THE Platform SHALL store each Session_Event as one document in `sessions/{id}/events` with a monotonically increasing sequence number and a timestamp.
3. THE Platform SHALL store each Turn_Video as a Firestore bytes field and SHALL not use base64 text encoding.
4. THE Platform SHALL keep each Firestore document below 1 MiB, splitting board snapshots across Session_Event documents when a snapshot exceeds 900 KiB.
5. THE Platform SHALL write Session_Events with idempotent document identifiers derived from session and sequence number so that retried writes create no duplicates.
6. THE Platform SHALL read the `events` subcollection through paged queries ordered by sequence number and SHALL not load Turn_Video bytes when the screen needs only event metadata.
7. THE Platform SHALL use no local database other than the Firestore offline cache and the Retrieval_Index.
8. THE Platform SHALL declare all required composite indexes in a version-controlled `firestore.indexes.json`.

### Requirement 13: Session replay

**User Story:** As a Teacher, I want to replay a student's session like a recording, so that I can see how the student worked and what the Tutor did.

#### Acceptance Criteria

1. WHEN a Teacher or the owning Student starts Replay, THE Platform SHALL re-render the Whiteboard, Tutor speech and Student_Turns from the stored Session_Events on an event timeline.
2. THE Platform SHALL provide play, pause, seek and playback speeds of 0.5×, 1×, 1.5× and 2× in Replay.
3. WHEN the user seeks to a time, THE Platform SHALL show the Whiteboard state at that time within 500 ms for a session of up to 500 events.
4. THE Platform SHALL provide Replay as read-only and SHALL expose no control that changes session data.
5. WHILE Replay plays, THE Platform SHALL page Session_Events ahead of the playhead and release events behind a configurable window to bound memory use.
6. THE Platform SHALL show the Session_Summary and observation highlights alongside Replay.
7. WHEN a Tutor_Session ends or a Teacher opens a session without a Session_Summary, THE Platform SHALL generate the Session_Summary with the Cloud_Model once and store the result in the session document.
8. IF a Session_Event cannot be loaded, THEN THE Platform SHALL show a placeholder at that position and continue Replay.
9. THE Platform SHALL provide captions of Tutor speech in Replay.

### Requirement 14: Inference preference and model routing

**User Story:** As a user, I want to choose cloud-only or on-device-first inference, so that I can balance power, privacy and cost.

#### Acceptance Criteria

1. THE Platform SHALL provide a setting for Inference_Preference with the options `cloud_only` and `on_device_with_cloud_fallback`, each with a visible description, where the on-device description states that on-device models are less powerful.
2. THE Platform SHALL store Inference_Preference per user in Firestore and cache the value for offline use.
3. THE Platform SHALL use the Cloud_Model for every Tutor turn regardless of Inference_Preference.
4. WHERE Inference_Preference is `on_device_with_cloud_fallback` and the device supports an On_Device_Model, THE Platform SHALL run Companion_Tools on the On_Device_Model first.
5. IF the On_Device_Model is unavailable, is downloading, or fails, THEN THE Platform SHALL run the Companion_Tool on the Cloud_Model without user action.
6. WHERE Inference_Preference is `cloud_only`, THE Platform SHALL run Companion_Tools on the Cloud_Model.
7. THE Hybrid_Bridge SHALL expose hybrid inference from the native Android SDK, the native Apple SDK and the web SDK to Flutter through platform channels on Android, iOS and macOS and through `js_interop` on web.
8. THE Hybrid_Bridge SHALL report availability, download progress and failure of On_Device_Models to Dart through a typed interface.
9. THE Platform SHALL run all Tutor turns, transcription and Session_Summary generation on the Cloud_Model only.
10. THE Platform SHALL use the Cloud_TTS_Model for Tutor speech when Local_TTS is unavailable or the user disables Local_TTS.

### Requirement 15: Companion tools

**User Story:** As a Student, I want quick study tools, so that I can summarize, translate, practise and play between tutor sessions.

#### Acceptance Criteria

1. WHEN a Student submits text or a file to Summarize, THE Platform SHALL produce a text summary.
2. WHEN a Student submits text or an image to Translate with a target language, THE Platform SHALL produce a text translation.
3. WHEN a Student requests a Quiz on a topic, text or Assignment, THE Platform SHALL generate quiz questions with answers and show the Student a score after completion.
4. WHEN a Student starts True_False_Game, THE Platform SHALL run a Tutor-asks round in which the AI asks a question, the Student answers and the AI scores the answer.
5. WHEN a Student starts a Student-asks round, THE AI SHALL answer the Student's question truthfully or intentionally falsely, choosing at random per question, and SHALL record the true or false choice before showing the answer.
6. WHEN the Student flags an AI answer as false and the AI answer was false, THE Platform SHALL add points to the Student's score, and add more points when the Student also gives a valid reason and the actual answer.
7. WHEN the Student confirms an AI answer as true and the AI answer was true, THE Platform SHALL add points to the Student's score.
8. WHEN the Student judges an AI answer wrongly, or answers a Tutor-asks question wrongly, THE Platform SHALL subtract points from the Student's score.
9. THE Platform SHALL keep the True_False_Game score at or above zero.
10. WHEN a Companion_Tool completes, THE Platform SHALL store the result for the Student in Firestore for later review.
11. WHILE a Companion_Tool runs on the On_Device_Model, THE Platform SHALL show which model class (on-device or cloud) produced the result.
12. IF the input of a Companion_Tool exceeds the On_Device_Model input limit, THEN THE Platform SHALL use the Cloud_Model for that request.

### Requirement 16: Model provisioning

**User Story:** As a Student, I want clear progress when models download, so that I know when voice features are ready.

#### Acceptance Criteria

1. WHEN the Platform first needs the Model_Pack, THE Platform SHALL download `smart-turn-v3.2-int8.onnx` from `https://huggingface.co/sitatech/Smart-Turn-v3.2-ONNX/resolve/main/smart-turn-v3.2-int8.onnx` and `silero_vad.onnx` from `https://huggingface.co/sitatech/Smart-Turn-v3.2-ONNX/resolve/main/silero_vad.onnx`.
2. WHILE the Model_Pack downloads, THE Platform SHALL display progress per file with downloaded bytes, total bytes and a cancel action.
3. IF a download is interrupted, THEN THE Platform SHALL resume the download from the last received byte on retry where the server supports range requests.
4. WHEN a download completes, THE Platform SHALL verify the file against a stored SHA-256 checksum before first use.
5. IF a checksum verification fails, THEN THE Platform SHALL delete the file and offer a retry.
6. WHERE the model URLs are overridden through build-time defines, THE Platform SHALL use the overridden URLs.
7. WHILE the Model_Pack is unavailable, THE Platform SHALL keep the Whiteboard drawing features usable and show a setup prompt for voice features.
8. THE Platform SHALL cache downloaded models in application storage on Android, iOS and macOS, and in the browser's Origin Private File System or Cache Storage on web.
9. WHEN the download runs over a metered connection on a mobile device, THE Platform SHALL ask the user to confirm before it begins.

### Requirement 17: Speech output and captions

**User Story:** As a Student, I want to hear the Tutor with natural speech and optional captions, so that I can follow explanations.

#### Acceptance Criteria

1. THE Platform SHALL split Tutor speech into chunks at the sentence punctuation marks `.`, `!` and `?` and synthesise the chunks in order.
2. THE Platform SHALL synthesise the next chunk while the current chunk plays.
3. THE Platform SHALL play chunks sequentially without overlap.
4. WHERE Local_TTS is available, THE Platform SHALL synthesise Tutor speech with Phonon TTS through `mediapipe_audio`.
5. WHERE captions are enabled, THE Platform SHALL display exactly the chunk currently playing.
6. THE Platform SHALL provide a setting for default captions state and a mic mute, captions and fullscreen control in the session screen, collapsed under a More control on compact layouts.
7. IF speech synthesis of one chunk fails, THEN THE Platform SHALL show the chunk as a caption and continue with the next chunk.

### Requirement 18: Semantic search and Retrieval_Index sync

**User Story:** As a Teacher or Student, I want to search sessions and observations by meaning, so that I can find relevant history quickly.

#### Acceptance Criteria

1. THE Platform SHALL maintain a Retrieval_Index through `mediapipe_retrieval` that covers the signed-in user's Session_Observations, Session_Summaries, Teacher_Guidance, Assignments and Companion_Tool results.
2. WHERE the user is a Teacher, THE Platform SHALL extend the Retrieval_Index to the Session_Observations and Session_Summaries of that Teacher's linked Students.
3. WHEN the Platform starts after sign-in, THE Platform SHALL run an incremental sync that queries each indexed Firestore collection for documents whose `updatedAt` is greater than the stored per-collection sync checkpoint.
4. WHEN a document appears in the sync result, THE Platform SHALL re-embed and upsert only that document into the Retrieval_Index.
5. WHEN a document is deleted or access is revoked, THE Platform SHALL remove the document from the Retrieval_Index using a tombstone record or a Link change.
6. THE Platform SHALL advance a sync checkpoint only after all documents of that sync batch are upserted.
7. IF a sync fails, THEN THE Platform SHALL keep the previous checkpoint, serve search from the existing index and retry with exponential backoff.
8. THE Platform SHALL page sync queries with a page size of at most 100 documents.
9. WHILE the Platform is connected, THE Platform SHALL keep the Retrieval_Index current through snapshot listeners limited to documents changed after the checkpoint.
10. WHEN the Retrieval_Index schema or embedding model version changes, THE Platform SHALL rebuild the index from Firestore.
11. WHEN the user signs out, THE Platform SHALL delete the Retrieval_Index and its checkpoints from the device.
12. THE Platform SHALL index session content in chunks of text, not Turn_Video bytes.

### Requirement 19: Localization

**User Story:** As a maintainer, I want all text managed with the Slang package, so that new languages can be added without feature-code changes.

#### Acceptance Criteria

1. THE Platform SHALL read every user-visible string through type-safe accessors generated by Slang from the Locale_Catalog.
2. THE Locale_Catalog SHALL contain one translation file per locale, with English (`en`) as the base locale.
3. THE Locale_Catalog SHALL ship with English (`en`) as the only locale.
4. THE Platform SHALL add a new locale by adding one translation file to the Locale_Catalog and one locale registration entry, with no change to feature code.
5. WHEN the application starts, THE Platform SHALL detect the device locale and select the matching locale from the Locale_Catalog.
6. IF the device locale has no matching translation file, THEN THE Platform SHALL select English (`en`).
7. THE Platform SHALL express plurals and parameterised strings through Slang plural and parameter features.
8. IF a translation key is missing in a non-base locale, THEN THE Platform SHALL display the English string for that key.
9. WHERE the Flavor is dev or staging, THE Platform SHALL report each missing translation key through a Slang missing-translation check and a log entry.
10. THE Tutor SHALL receive the selected locale as context so that spoken replies use the selected language.

### Requirement 20: Security and privacy

**User Story:** As a user, I want my data to be private and accessible only to authorized people, so that I can trust the Platform with student work.

#### Acceptance Criteria

1. THE Security_Rules SHALL deny all reads and writes to unauthenticated clients.
2. THE Security_Rules SHALL permit a Student to read and write only the Student's own Tutor_Sessions, Session_Events, Student_Memory, settings and Companion_Tool results.
3. THE Security_Rules SHALL permit a Teacher to read a Student's Tutor_Sessions, Session_Events and Session_Observations only while an active Link exists, and SHALL deny Teacher writes to those documents.
4. THE Security_Rules SHALL permit only the owning Teacher to create, edit and delete that Teacher's Invites, Groups, Assignments and Teacher_Guidance.
5. THE Security_Rules SHALL validate document shape, field types, size limits and role claims on every write.
6. THE Security_Rules SHALL prevent a user from changing the user's own role after sign-up.
7. THE Platform SHALL include automated Security_Rules tests against the Firebase emulator for each allow and deny rule in this requirement.
8. THE Platform SHALL keep API credentials out of source code and use Firebase App Check on Android, iOS and web to protect Firebase AI Logic and Firestore.
9. THE Platform SHALL use a separate Firebase project for each Flavor.
10. WHEN a Student is under the age set by the Flavor's configured minimum age, THE Platform SHALL require parental consent confirmation before enabling Teacher Links.
11. THE Platform SHALL not log Student speech, video, board content or personal data in client logs.

### Requirement 21: Offline behaviour and error handling

**User Story:** As a Student, I want my work to survive connection loss, so that I do not lose progress.

#### Acceptance Criteria

1. THE Platform SHALL enable the Firestore offline cache on Android, iOS and macOS, and persistent multi-tab cache on web where the browser supports the cache.
2. WHILE the device is offline, THE Platform SHALL let the Student view cached sessions and draw on the Whiteboard and queue writes for upload on reconnection.
3. WHILE the device is offline, THE Platform SHALL disable Tutor turns and Cloud_Model Companion_Tools and show an offline banner with a retry action.
4. IF a Tutor request fails by timeout, rate limit, or server error, THEN THE Platform SHALL keep the Whiteboard unchanged, show a non-destructive banner and provide a one-tap Retry turn action.
5. IF the Student_Turn video exceeds the document limit, THEN THE Platform SHALL re-encode the video at lower quality before sending and storing.
6. WHEN a rate limit response occurs, THE Platform SHALL retry with exponential backoff and jitter up to 3 attempts before showing the error.
7. WHEN the application is backgrounded or terminated, THE Platform SHALL preserve all Session_Events and board state written before that moment and restore them on relaunch.
8. THE Platform SHALL report unhandled errors to Firebase Crashlytics on Android and iOS without Student content.

### Requirement 22: Cost and performance

**User Story:** As the Platform operator, I want resource-efficient usage, so that costs and device load remain low.

#### Acceptance Criteria

1. THE Platform SHALL use paged queries with a page size of at most 50 documents for lists.
2. THE Platform SHALL attach snapshot listeners only to screens that are visible and detach them when the screen closes.
3. THE Platform SHALL cap the number of Cloud_Model requests per Student per day through a Firestore-stored quota configuration, and display remaining quota status when the cap is within 10 percent.
4. IF a Student reaches the daily quota, THEN THE Platform SHALL display the reset time and keep Whiteboard and review features available.
5. THE Platform SHALL downscale Whiteboard capture frames to a maximum of 800 pixels on the long side before encoding.
6. THE Platform SHALL load VAD and Turn_Detector models once per application run and release them when the session screen closes and no voice session is active within 60 seconds.
7. THE Platform SHALL start to the sign-in or home screen within 3 seconds on a mid-range 2022 device in a release build with a cached session.
8. THE Platform SHALL run inference, video encoding and Retrieval_Index embedding off the UI thread.

### Requirement 23: Accessibility

**User Story:** As a user with accessibility needs, I want to use the Platform with assistive technologies, so that learning is open to all.

#### Acceptance Criteria

1. THE Platform SHALL provide semantic labels for all interactive controls.
2. THE Platform SHALL support text scaling up to 200 percent without clipped or overlapping content outside the Whiteboard.
3. THE Platform SHALL provide a colour contrast ratio of at least 4.5:1 for text.
4. THE Platform SHALL provide captions for Tutor speech.
5. WHERE the device setting for reduced motion is enabled, THE Platform SHALL replace animated camera and drawing transitions with immediate updates.
6. THE Platform SHALL provide touch targets of at least 48×48 logical pixels for controls.
7. THE Platform SHALL support keyboard navigation and visible focus on web and macOS for all non-drawing controls.

### Requirement 24: Application architecture and platforms

**User Story:** As a developer, I want a consistent, testable architecture, so that the team can extend the Platform safely.

#### Acceptance Criteria

1. THE Platform SHALL organise code feature-first with the features auth, tutor, teacher, student and companion tools, plus shared core modules.
2. THE Platform SHALL use Riverpod with code generation for state management and dependency injection.
3. THE Platform SHALL access Firestore only through repository interfaces, with one repository per aggregate, and feature code SHALL depend on the interfaces.
4. THE Platform SHALL run on Android, iOS, macOS and web for the initial release.
5. THE Platform SHALL keep the existing Flavors dev, staging and production, each bound to its own Firebase configuration.
6. THE Platform SHALL isolate platform-specific code behind interfaces so that unsupported capabilities degrade to a defined fallback instead of failing.
7. THE Platform SHALL provide unit tests for repositories and tutor playback logic, widget tests for main screens and Security_Rules tests against the Firebase emulator.
8. THE Platform SHALL pass `flutter analyze` with no errors or warnings in continuous integration.
