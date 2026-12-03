# Requirements Document

## Introduction

Dwino AI is an AI-powered e-learning platform whose core is a human-like AI STEM tutor. The tutor converses by voice with a student while both work on a shared interactive whiteboard. The student draws, speaks and uploads files. The tutor explains by speaking, writing, drawing, plotting and pointing on the same board.

Every person has a User_Profile (identity and preferences) and a Personal_Workspace that holds their own credits and their free-form tutoring sessions. A Teacher can create several Teacher_Workspaces, invite students into them by code or link, and define Assignments that bound what students may do and spend there. A Student joins Teacher_Workspaces by accepting an invitation and switches the Active_Workspace between the Personal_Workspace and any joined Teacher_Workspace. There is no relationship in which a Student invites or onboards a Teacher.

Every AI request consumes credits that belong to the Active_Workspace. Credit prices and AI model identifiers are delivered by Remote_Config, never compiled into the application.

The Platform is a Flutter application (Android, iOS, macOS, web) built on Firebase Auth, Firebase Remote Config, Firebase App Check, Firebase Analytics, Firebase Crashlytics, Cloud Firestore (Enterprise edition, native mode) and Firebase AI Logic. The public beta does not enforce credits on a server: credit accounting is performed by the Client_App under strict Security_Rules (Requirement 52) and carries an accepted fraud risk. Credits are not granted automatically: a new account has none until an operator approves a credit request (Requirement 53). A minimal serverless Firebase backend (Cloud Functions) that performs the operations a client cannot be trusted with (Teacher_Workspace creation, Invites, Memberships) ships in Phase B, before the teacher phases. The part of the backend that enforces credits on the server (Phase S, Requirements 11 and 12) follows the teacher phases and precedes billing. All other logic runs in the Client_App, including voice activity detection, end-of-turn detection, video encoding, whiteboard rendering, function plotting, local text-to-speech and the semantic Retrieval_Index.

### Release plan and traceability

Each requirement carries one **Release** tag. The tags let tasks trace every requirement to a delivery step.

| Tag | Requirements | Scope |
|-----|--------------|-------|
| R1-S1 | 1 to 8, 10, 13 to 41, 52 to 55 | Release 1, Step 1 (public beta): Student-only experience in the Personal_Workspace. Includes authentication, User_Profile, Personal_Workspace, Remote_Config, client-managed credits and ledger, Tutor_Session, whiteboard, voice, tutor loop, speech, hybrid inference, search, design system and hardening. |
| R1-S2 | 42 | Release 1, Step 2: Companion_Tools for the Student, charged to the Active_Workspace. |
| B | 9 | Phase B, backend foundation: the Privileged_Backend project, the callable wrapper and its shared protections. Delivered before the teacher phases; each teacher operation arrives with the phase that needs it. |
| S | 9 (credit operations), 11, 12 | Phase S, server-enforced credits: Reservation and Settlement on the server and abuse bounds. Follows the teacher phases and precedes billing and the stable release. |
| P2a | 43 to 46 | Deferred phase 2a: Teacher accounts, Teacher_Workspaces, invitations, membership, Teacher_Workspace credits. |
| P2b | 47 to 49 | Deferred phase 2b: Groups, Assignments, session guardrails, Spending_Limits. |
| P2c | 50 | Deferred phase 2c: Teacher review of sessions, Replay, Session_Summaries. |
| P2d | 51 | Deferred phase 2d: Teacher search and Teacher-side hardening. |

The deferred phases are ordered B, P2a, P2b, P2c, P2d, S. Teacher_Workspaces are part of the beta and start after the student experience (R1-S1 and R1-S2) is tested. Their credits are granted by operators, and members spend them under the same client-managed accounting as a Personal_Workspace (Requirement 52), so a modified client can skip debits there too, and a Teacher's Spending_Limits are enforced by the app only until Phase S.

In the public beta (R1-S1) the terms Reservation and Settlement in Requirements 10, 13, 25, 36 and 42 mean the pre-flight check and the Client_Settlement of Requirement 52. Requirements 9, 11 and 12 describe the server-enforced versions that replace them in the stable release.

Release 1 documents already carry every field that deferred phases read (`workspaceId`, `ownerId`, nullable `assignmentId`, `role`, `schemaVersion`, `updatedAt`), so deferred phases add collections, rules and indexes and need no data migration.

### Conventions

- A value described as "default" is the initial value of a Remote_Config key and can be changed without a new app release.
- A "Flavor" is dev, staging or production. Each Flavor binds to its own Firebase project.
- Durations written in seconds or milliseconds are upper bounds unless the text says otherwise.

### Trust model and residual risk

Firebase AI Logic is called directly from the Client_App with App Check. In the public beta the Client_App also debits credits itself, inside Firestore transactions that the Security_Rules constrain (Requirement 52): a balance can only decrease, only together with a matching Ledger_Entry of bounded size, and only up to bounded daily totals. A modified client can still skip the debit and use the Cloud_Model for free. The exposure is bounded by granting credits only on approved requests, App Check enforcement, per-user and per-project Firebase AI Logic rate limits, the daily caps and an aggregate comparison of model usage with debited credits (Requirement 52). This risk is accepted for the public beta. Server-side enforcement through the Privileged_Backend (Requirements 9, 11 and 12), or routing all model calls through it, removes the exposure and is Phase S, planned after the teacher phases (Open Decisions).

## Glossary

- **Platform**: The Dwino AI system as a whole: Client_App, Firebase services and, from Phase B, the Privileged_Backend.
- **Client_App**: The Flutter application running on Android, iOS, macOS and web.
- **Privileged_Backend**: The minimal serverless Firebase backend (Cloud Functions) that performs operations the client cannot be trusted with. It ships in Phase B (foundation and teacher operations) and Phase S (credit operations). Its operation set is closed and listed in Requirement 9.
- **Client_Settlement**: The public-beta Firestore transaction in which the Client_App debits the Credit_Balance and writes the matching Ledger_Entry (Requirement 52).
- **Limits_Document**: The Firestore document `config/credits` that the Security_Rules read to bound grants, debits and daily totals (Requirement 52).
- **Student**: A signed-in user with the student role.
- **Teacher**: A signed-in user with the teacher role.
- **User_Profile**: The per-user document holding identity and preferences (display name, avatar, birth year, birth month, locale, role, settings, consent records). It holds no credits.
- **Workspace**: A container that holds credits, members, billing context for sessions, and teacher-defined configuration. A Workspace is either a Personal_Workspace or a Teacher_Workspace.
- **Personal_Workspace**: The Workspace created automatically for every user at first successful sign-in with a verified identity. It holds the user's own credits and the user's free-form sessions.
- **Teacher_Workspace**: A Workspace created by a Teacher to group related students (for example by class). A Teacher can own several.
- **Membership**: The relationship between a user and a Workspace, with a role of owner or student.
- **Active_Workspace**: The Workspace that currently supplies credits and context for the user's actions. The Student switches it between the Personal_Workspace and joined Teacher_Workspaces.
- **Invite**: A Teacher-created code or link that a Student redeems to join one specific Teacher_Workspace.
- **Group**: A named set of Students inside one Teacher_Workspace, used for targeting.
- **Assignment**: A Teacher-defined session subject in a Teacher_Workspace, with scope, instructions, Reference_Documents, an optional due date and a target (one Student, one Group, or all Students of the Workspace).
- **Reference_Document**: A file attached to an Assignment that the Tutor uses as source material.
- **Workspace_Guidance**: Optional instruction text of a Teacher_Workspace that applies to every session in that Workspace.
- **Spending_Limit**: A Teacher-defined cap on credits per period, or a per-tool allow or deny list, for one Student, one Group or all Students of a Teacher_Workspace.
- **Exit_Policy**: The Remote_Config value `retain`, `delete` or `transfer` that decides what happens to a Student's sessions of a Teacher_Workspace when the Student's Membership ends.
- **Credit**: The unit of AI consumption. Balances and ledger amounts are integers of micro-credits (1 Credit = 1 000 000 micro-credits).
- **Credit_Balance**: The settled number of micro-credits of a Workspace.
- **Available_Balance**: The Credit_Balance minus the sum of active Reservations.
- **Credit_Ledger**: The append-only list of Ledger_Entries of a Workspace.
- **Turn_Bundle**: All the cloud model calls of one user action (for example a Tutor turn: the Tutor call, its search follow-up, the background transcription and the speech chunks of its reply), settled together as one debit under one Request_Id (public beta).
- **Ledger_Entry**: One immutable record of a credit movement (grant, reservation, settlement, release, adjustment, expiry charge) with reason, model, usage, session, actor, price version and server time.
- **Reservation**: A hold on Available_Balance created by the Privileged_Backend before an AI request, with a maximum cost and an expiry time (stable release). In the public beta it means the client-side pre-flight check.
- **Settlement**: The step that replaces a Reservation with the actual cost computed from Usage_Metadata. In the public beta it means the Client_Settlement.
- **Request_Id**: A client-generated unique identifier of one logical AI request, used for idempotency of reservation and settlement.
- **Usage_Metadata**: The token counts (input, output, reasoning, per-modality input) that Firebase AI Logic returns with a response.
- **Price_Table**: The Remote_Config section that states, per model, the credit cost per unit of input and output by modality.
- **Credit_Grant**: A credit addition to a Workspace with a source tag. Grants are made by operators (admin tooling, and from Phase S the Privileged_Backend) and never by the Client_App. A new Personal_Workspace starts with none.
- **Credit_Request**: A user's application for credits for a Workspace, with the purpose of use, reviewed by an operator who approves it with a granted amount or rejects it.
- **Remote_Config**: Firebase Remote Config, the source of model identifiers, pricing, limits, thresholds, feature flags and version requirements.
- **Remote_Config_Schema**: The versioned structure of Remote_Config values defined in Requirement 8.
- **Config_Default**: The bundled, versioned default document used when no valid fetched or cached Remote_Config exists.
- **Feature_Flag**: A Remote_Config boolean that enables or disables one capability (kill switch).
- **Model_Role**: A logical role that selects a model: `tutor`, `transcription`, `summary`, `companion`, `tts`.
- **Model_Registry**: The Remote_Config section that maps each Model_Role to a model identifier and settings.
- **Cloud_Model**: The hosted model that the Model_Registry returns for a Model_Role. Its initial published identifiers are `gemini-4-hydrogen` for text roles and `gemini-3.8-flash-lite-tts` for the `tts` role.
- **Cloud_TTS_Model**: The Cloud_Model of the `tts` Model_Role.
- **On_Device_Model**: A small model run locally through hybrid inference, where the device supports one.
- **Hybrid_Bridge**: The native and web integration that exposes Firebase AI Logic hybrid inference to the Client_App.
- **Inference_Preference**: The user setting `cloud_only` or `on_device_with_cloud_fallback`.
- **Tutor**: The AI STEM tutor agent that converses with a Student during a Tutor_Session.
- **Tutor_Session**: One tutoring conversation, stored as one document that belongs to one Workspace and one owner.
- **Session_Event**: One turn or event of a Tutor_Session, stored as its own document.
- **Whiteboard**: The shared drawing surface with a fixed logical size of 1600×1200 landscape units.
- **Board_Action**: A Tutor instruction that changes the Whiteboard or camera.
- **Student_Turn**: One captured segment of Student speech with synchronised 1 FPS Whiteboard frames, encoded as a video clip.
- **Turn_Video**: The encoded video bytes of a Student_Turn, stored as a Firestore Blob.
- **Session_Observation**: A per-session note of at most two paragraphs that the Tutor updates with important observations only.
- **Student_Memory**: A single concise cross-session record of a Student's level, goals, preferences and confusions. It belongs to the Personal_Workspace and is private to the Student.
- **Session_Summary**: An AI-generated summary of a Tutor_Session.
- **Session_Processing**: The work the Client_App does on a closed Tutor_Session so that it can be found and reused: it summarizes the session, then indexes the Session_Observation and the Session_Summary in the Retrieval_Index.
- **Processing_State**: One of `unprocessed`, `processing` and `processed`. A Tutor_Session is `processed` when it has a Session_Summary, `processing` while a Session_Processing job of this device runs or waits for it, and `unprocessed` otherwise.
- **Replay**: Read-only, video-like playback of a stored Tutor_Session.
- **Companion_Tool**: One of Summarize, Translate, Quiz and True_False_Game.
- **True_False_Game**: The Companion_Tool challenge game with a Tutor-asks round and a Student-asks round.
- **VAD**: Voice activity detection with the Silero VAD ONNX model.
- **Turn_Detector**: The Smart Turn ONNX model that judges whether the Student has finished speaking.
- **Local_TTS**: On-device text-to-speech (Phonon) through the `mediapipe_audio` package.
- **Retrieval_Index**: The local search index of the signed-in user: one SQLite database with a keyword (full-text) index and, where available, semantic embeddings made with the `mediapipe_retrieval` package. It persists on every platform.
- **Model_Pack**: The downloadable ONNX files (VAD and Turn_Detector) and any Local_TTS assets.
- **Capability_Probe**: A runtime feature test that reports whether one platform capability works.
- **Self_Test**: A runtime test that runs a feature on bundled fixed input and rejects degenerate output.
- **Support_Matrix**: The table of minimum browser and operating system versions per feature (Requirement 32).
- **Target_Path**: The route a user originally requested, which the Client_App restores after authentication and onboarding.
- **Route_Guard**: The redirect layer that decides, from auth, verification, onboarding and workspace state, where a user may go.
- **Consent_Age**: The age below which parental consent is required (default 16).
- **Minimum_Age**: The age below which no account is created (default 13).
- **Design_Tokens**: The named values for colour, typography, spacing, radius, elevation and motion.
- **Shared_Component**: A reusable UI component that consumes Design_Tokens.
- **Security_Rules**: The Firestore Security Rules of the Platform.
- **App_Check**: Firebase App Check attestation.
- **Analytics_Event**: One event sent to Firebase Analytics from the defined event catalog.
- **Flavor**: A build configuration: dev, staging or production.

## Requirements

### Requirement 1: Authentication and email verification

**User Story:** As a new user, I want to sign up and sign in with email, Google or Apple, so that I can use the Platform securely.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL provide sign-up and sign-in through Firebase Auth with email and password, Google, and Apple, with Apple offered on iOS and macOS.
2. THE Client_App SHALL enforce a password of at least 8 characters through the Firebase Auth password policy.
3. WHEN a user signs up with email and password, THE Client_App SHALL send a verification email and display the verification screen.
4. THE Client_App SHALL treat accounts that sign in with Google or Apple as email-verified.
5. WHILE an email and password account is unverified, THE Route_Guard SHALL permit only the verification screen, resend verification, change email, sign out and account deletion.
6. WHEN an unverified user requests another verification email, THE Client_App SHALL allow one request per 60 seconds and at most 5 per hour, and display the remaining wait time when the limit is reached.
7. WHEN the Client_App returns to the foreground or opens an email verification link, THE Client_App SHALL refresh the verification state and proceed to the next required screen within 5 seconds.
8. IF sign-in or sign-up fails, THEN THE Client_App SHALL display a localized message that states the cause category (invalid credentials, network unavailable, account exists with another provider, cancelled, too many attempts, account disabled) and allow retry.
9. WHEN a user requests a password reset, THE Client_App SHALL display the same confirmation message whether or not an account exists for the entered email.
10. WHEN a user signs out, THE Client_App SHALL cancel all listeners, clear in-memory user data, delete the Retrieval_Index and its checkpoints, terminate Firestore and clear its persisted cache, and navigate to the sign-in screen within 2 seconds.
11. IF Firebase Auth reports that the account is disabled, deleted or its credentials revoked, THEN THE Client_App SHALL sign the user out and display the reason category.

### Requirement 2: Account lifecycle

**User Story:** As a user, I want to manage my sign-in methods and email, so that I keep access to my account without creating duplicates.

**Release:** R1-S1

#### Acceptance Criteria

1. WHEN a user signs in with a provider whose email matches an existing account that uses another provider, THE Client_App SHALL require sign-in with the existing provider and then link the new credential to that account.
2. THE Client_App SHALL keep exactly one account per email address.
3. WHEN a user links or unlinks a sign-in method in settings, THE Client_App SHALL require a sign-in within the last 5 minutes.
4. IF an unlink would remove the last remaining sign-in method, THEN THE Client_App SHALL reject the unlink and explain why.
5. WHEN a user changes the account email, THE Client_App SHALL require a sign-in within the last 5 minutes and SHALL keep the old email active until the new email is verified.
6. WHEN a user requests account deletion, export or an email change, THE Client_App SHALL require a sign-in within the last 5 minutes.
7. IF the session is older than 5 minutes when a sensitive operation starts, THEN THE Client_App SHALL prompt for re-authentication and then continue the operation without losing the entered data.

### Requirement 3: Navigation, deep links and route guards

**User Story:** As a user, I want working URLs and deep links, so that refresh, back, forward and shared links always land where I expect.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL use go_router with the path URL strategy on web, with `GoRouter.optionURLReflectsImperativeAPIs` set to true.
2. THE Client_App SHALL define every route with a path that is valid on Android, iOS, macOS and web, so that one path opens the same screen on every platform.
3. WHEN the user presses browser back or forward on web, THE Client_App SHALL navigate to the previous or next entry of the navigation history.
4. WHEN the user refreshes the browser on any route, THE Client_App SHALL reload the same route and restore its screen state from the URL and stored data.
5. THE Platform SHALL serve the web build so that every route path returns the Client_App entry document.
6. WHERE the platform is Android, iOS or macOS, THE Client_App SHALL open verified web links of the Platform domain (App Links, Universal Links) on the same route path.
7. THE Route_Guard SHALL evaluate, in this order: forced-update or maintenance state, authentication state, email-verification state, onboarding and profile-completion state, Active_Workspace resolution.
8. IF the user is unauthenticated and requests a protected route, THEN THE Route_Guard SHALL redirect to the sign-in screen and store the requested Target_Path.
9. IF the user is authenticated with an unverified email, THEN THE Route_Guard SHALL redirect to the verification screen and keep the Target_Path.
10. IF the user has not completed onboarding, THEN THE Route_Guard SHALL redirect to the onboarding screen and keep the Target_Path.
11. WHEN all guard conditions are met, THE Route_Guard SHALL navigate to the stored Target_Path and clear the stored value.
12. THE Client_App SHALL keep a stored Target_Path across sign-up, verification and application restart for up to 24 hours.
13. THE Client_App SHALL include the Target_Path in the continue URL of verification emails, so that opening the verification link on another device or browser still ends on the Target_Path.
14. THE Route_Guard SHALL accept a Target_Path only when the path is internal to the Platform, and SHALL replace any other value with the home route.
15. IF a route path parameter has an invalid format or refers to a resource the user cannot access, THEN THE Client_App SHALL display a not-found or no-access screen with a link to the home route and SHALL expose no information about the resource.
16. THE Client_App SHALL encode the Workspace identifier in the path of every workspace-bound screen, so that a refresh or a shared URL restores the same Active_Workspace.
17. IF the user has no Membership in the Workspace named by the path, THEN THE Route_Guard SHALL display the no-access screen.
18. WHILE the Route_Guard inputs or other asynchronous start-up work are not ready, THE Client_App SHALL show a loading page in the `MaterialApp.router` builder in place of the router's child. The loading page SHALL be built on its own `Scaffold` (so it has a Material ancestor), SHALL contain no interactive element (a logo, if shown, SHALL NOT navigate) and SHALL NOT be a route. THE router SHALL keep the originally requested location, so that deep links and the Target_Path are preserved, and SHALL evaluate its redirect again when the inputs arrive, so that no wrong screen is shown. There SHALL be no in-Flutter splash widget; the native splash remains until the first Flutter frame.

### Requirement 4: User profile and onboarding

**User Story:** As a new user, I want a short onboarding, so that I can start tutoring quickly with my own preferences.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL store identity and preferences in the User_Profile and SHALL store credits, members and billing context in Workspaces only.
2. THE User_Profile SHALL hold display name, avatar, birth year, birth month (1 to 12), locale, role, model preference (Inference_Preference), settings, consent records, `createdAt`, `updatedAt` and `schemaVersion`.
3. WHEN a new user completes sign-in with a verified identity, THE Platform SHALL create the User_Profile and the Personal_Workspace exactly once.
4. THE onboarding SHALL collect display name (1 to 80 characters), birth month and birth year (never the day), acceptance of the terms of service and privacy policy, and two separate consent choices, one for usage analytics and one for crash reports, in no more than 4 screens.
5. WHEN a user accepts the terms of service and privacy policy, THE Client_App SHALL record the accepted document versions and the acceptance time in the User_Profile.
6. WHEN Remote_Config publishes a newer terms or privacy version, THE Route_Guard SHALL require acceptance of the new version before any other protected route.
7. THE Client_App SHALL create every new user in Release 1 with the role `student`.
8. THE Platform SHALL keep the role unchanged after onboarding.
9. THE Client_App SHALL strip control characters from the display name and store the result as entered otherwise.
10. THE Client_App SHALL let the user edit display name, avatar, locale preference, Inference_Preference, caption default, theme mode, and the usage analytics and crash report consents (each on its own) from the settings screen, and SHALL persist each change within 2 seconds on a connected device. The choices that depend on files stored on one device (the Local_TTS voice and semantic search) are kept per device, not on the User_Profile, and are changed from the models and downloads screen.
11. WHERE the user has not completed onboarding, THE Client_App SHALL keep the onboarding state resumable at the first incomplete step after an application restart.
12. WHEN onboarding completes, THE Client_App SHALL navigate to the stored Target_Path or to the Student home.

### Requirement 5: Minors, consent and privacy rights

**User Story:** As a parent or student, I want clear consent and control over data, so that a minor's data is handled responsibly.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL ask only for birth month and birth year as age information, never the day, and SHALL explain in its helper text that month and year are asked only to apply the right privacy rules. THE Platform SHALL store `birthYear` and `birthMonth` (1 to 12) as write-once fields of the User_Profile.
2. THE Client_App SHALL compute age conservatively, treating a user as the youngest age that the birth month and year allow: the birthday is assumed to be the last day of the birth month, so a user born in month M of year Y is N years old from the first day of month M+1 of year Y+N. A user born in the current month has not yet reached the age of that birthday (in November 2026, a user born in October 2013 is 13 and a user born in November 2013 is 12). THE Client_App and the Privileged_Backend SHALL use this one computation for every age decision (criteria 3, 4, 6 and 13 of this requirement and Requirement 44 criterion 8), with the current date from one injectable clock on the client and from server time in the Privileged_Backend, and the Dart and TypeScript implementations SHALL pass the same shared test vectors.
3. IF the computed age is below the Minimum_Age, THEN THE Client_App SHALL refuse to create the account and display a message that states the age requirement.
4. WHILE the computed age is at or above the Minimum_Age and below the Consent_Age and no parental consent is recorded, THE Route_Guard SHALL block the Tutor, Companion_Tools and analytics collection.
5. WHEN a parent or guardian confirms consent in the Client_App, THE Platform SHALL record the consent text version, the confirmation time, the guardian name and the guardian email in the User_Profile.
6. WHILE the computed age is below the Consent_Age, THE Client_App SHALL disable Firebase Analytics and Crashlytics collection for that user.
7. THE Client_App SHALL NOT use advertising identifiers and SHALL NOT enable advertising features of Firebase Analytics.
8. WHEN a user requests a data export, THE Client_App SHALL produce and offer for download a machine-readable archive of the User_Profile, consent records, sessions, Session_Observations, Session_Summaries, Student_Memory, Companion_Tool results and Personal_Workspace ledger entries within 5 minutes for up to 1 000 sessions.
9. WHERE the user selects the option to include recordings, THE data export SHALL include Turn_Video files.
10. THE Platform SHALL delete transient documents by retention period: usage counters after 90 days, deletion tombstones after 30 days, and, from Phase S, settled Reservations after 7 days.
11. WHEN an account is deleted, THE Platform SHALL delete the Ledger_Entries of its Personal_Workspace in the public beta, and from Phase S SHALL retain them only in anonymised form (no user identifier, no session identifier) for `ledgerRetentionDays` (default 730).
12. THE Platform SHALL document each retention period in the privacy policy and SHALL keep Firestore backups and point-in-time recovery data for no more than 35 days.
13. WHERE a user is under the Consent_Age, THE Platform SHALL NOT accept a Credit_Request until parental consent is recorded.
14. THE Security_Rules SHALL accept `birthMonth` only as an integer from 1 to 12, only together with `birthYear`, and SHALL keep both fields write-once, with matching Security_Rules tests. The Platform has no live users, so it SHALL NOT migrate existing profiles and the Client_App SHALL NOT prompt for a missing birth month: a profile without `birthMonth` is not valid for onboarding completion.

### Requirement 6: Account and data deletion

**User Story:** As a user, I want to delete my account and data, so that I control my personal information.

**Release:** R1-S1

#### Acceptance Criteria

1. WHEN a user confirms account deletion after re-authentication, THE Client_App SHALL run the deletion and display the progress state.
2. THE Client_App SHALL delete the user's sessions and events, Student_Memory, Companion_Tool results, usage documents, tombstones, Personal_Workspace including its ledger (subject to Requirement 5, criterion 11) and User_Profile, and SHALL delete the Firebase Auth user last.
3. THE deletion SHALL be resumable and idempotent, so that running the deletion again after a partial failure completes without error and leaves no document owned by the user.
4. THE Client_App SHALL complete deletion of all user-owned documents within 24 hours of confirmation and SHALL resume an interrupted deletion at every start until it completes.
5. WHILE deletion is pending, THE Client_App SHALL sign the user out of all other sessions and block new AI requests for that user.
6. IF deletion fails after 3 automatic retries, THEN THE Platform SHALL keep the deletion marker and record an alert for operators.
7. WHEN deletion completes, THE Client_App SHALL clear local data, including the Retrieval_Index and the Firestore cache, and navigate to the sign-in screen.
8. THE Client_App SHALL let the user clear Student_Memory and delete single sessions at any time, independent of account deletion.

### Requirement 7: Workspaces and the active workspace

**User Story:** As a user, I want my own workspace and the ability to switch between workspaces, so that credits and sessions stay separate by context.

**Release:** R1-S1

#### Acceptance Criteria

1. WHEN onboarding completes, THE Client_App SHALL create the Personal_Workspace with the user as owner, the owner Membership and a balance of zero in one batch that the Security_Rules validate (Requirement 52).
2. THE Platform SHALL store for each Workspace its type (`personal` or `teacher`), owner, display name, status, `schemaVersion`, Credit_Balance, creation time and update time.
3. THE Platform SHALL store a Membership document for every Workspace member, with the member's role and join time.
4. THE Platform SHALL store the `workspaceId` and the `ownerId` on every Tutor_Session and Session_Event.
5. THE Client_App SHALL display the Active_Workspace name, type and Available_Balance in the workspace switcher of every workspace-bound screen.
6. WHEN the user selects another Workspace in the switcher, THE Client_App SHALL change the Active_Workspace, update the URL, and show that Workspace's sessions within 1 second.
7. THE Client_App SHALL persist the last Active_Workspace per user and restore it at the next launch when the Membership still exists.
8. IF the persisted Active_Workspace no longer exists or the Membership ended, THEN THE Client_App SHALL select the Personal_Workspace and display a notice.
9. THE Client_App SHALL debit only the Active_Workspace for any AI request and SHALL NOT fall back to another Workspace's credits.
10. WHILE the Active_Workspace is a Personal_Workspace, THE Client_App SHALL allow the user to start a Tutor_Session on any subject.
11. THE Platform SHALL keep a Personal_Workspace owned by exactly one user and SHALL NOT accept members into it.

### Requirement 8: Remote configuration

**User Story:** As an operator, I want models, prices, limits and flags delivered remotely, so that I can change them without releasing the app.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL obtain every Cloud_Model identifier from the Model_Registry in Remote_Config, and no Cloud_Model identifier SHALL appear as a literal in feature code.
2. THE Remote_Config_Schema SHALL contain the sections `schemaVersion`, `models`, `pricing`, `credits`, `limits`, `thresholds`, `flags`, `app`, `consent` and `browserSupport`.
3. THE `models` section SHALL be a registry keyed by Model_Role, and each entry SHALL state model identifier, enabled state, maximum output tokens, request timeout, and the Model_Role or model identifier to use as fallback.
4. THE `pricing` section SHALL contain, per model identifier, a price version and the credit price per unit for text input, image input, audio input, video input, cached input, text output, audio output and reasoning output, each with an explicit unit (credits per 1 000 000 tokens, per second of audio or per 1 000 characters).
5. THE `credits` section SHALL contain the low-balance threshold, the Reservation expiry (default 10 minutes), the Reservation margin (default 20%), the maximum Reservation, the overrun cap (default 25%), the unreported-usage charge fraction (default 100%) and the cost-confirmation threshold.
6. THE `limits` section SHALL contain the daily request cap per user and per Workspace, the Reservation requests per minute, the upload size limit (default 45 MB), the Turn_Video size ceiling (default 900 KiB), the maximum Student_Turn length (default 45 seconds) and the maximum Companion_Tool result size (default 20 KB).
7. THE `thresholds` section SHALL contain the transcription threshold, which is the video window size (default 7, maximum 10) and states both the number of newest Student_Turns sent as video and the number of Student_Turns after which older turns are transcribed, and the VAD, Turn_Detector and Self_Test thresholds.
8. THE `flags` section SHALL contain Feature_Flags, each acting as a kill switch, for the Tutor, each Companion_Tool, Cloud_TTS_Model, Local_TTS, hybrid inference, semantic search, credit top-up, credit requests, workspace joining, analytics collection, the maintenance mode, and each capability that a later requirement adds.
9. THE `app` section SHALL contain the minimum supported app version per platform, the recommended app version per platform, the minimum supported document schema version and the maintenance message key.
10. THE `consent` section SHALL contain the Minimum_Age, the Consent_Age, and the current terms and privacy policy versions.
11. THE Client_App SHALL validate each section against the Remote_Config_Schema by type, range and required keys, and SHALL parse values into typed immutable objects.
12. THE Client_App SHALL include a Config_Default that is versioned with the application and complete for every key of the Remote_Config_Schema.
13. THE Client_App SHALL fetch Remote_Config at application start and on return to the foreground when the last successful fetch is older than the Flavor's minimum fetch interval: 0 seconds for dev, 15 minutes for staging, 3 hours for production.
14. WHEN a fetch fails, THE Client_App SHALL keep the last valid cached values and SHALL retry with exponential backoff and jitter, with a maximum interval of 1 hour.
15. IF a section is malformed or fails validation, THEN THE Client_App SHALL discard that section only, keep the last valid value of that section, or the Config_Default value when none exists, and SHALL record an `config_invalid` event with the section name and no values.
16. IF a `schemaVersion` is higher than the Client_App supports, THEN THE Client_App SHALL keep the last valid configuration and SHALL treat the `app` section as unreadable only for the sections it cannot parse.
17. WHEN a Remote_Config update arrives, THE Client_App SHALL activate it at the next screen transition and SHALL NOT change the models, prices or limits of a request that is already in flight.
18. THE Client_App SHALL treat a Feature_Flag that is missing as the Config_Default value.
19. IF the Price_Table has no valid entry for a model, THEN THE Client_App SHALL treat that model as unavailable and SHALL use its fallback.
20. WHERE the Privileged_Backend exists (Phase S), THE Privileged_Backend SHALL read the pricing, credits, limits and models sections from Remote_Config through server-side access, cache the template for no more than 5 minutes, and validate it with the same schema.
21. WHERE the Privileged_Backend exists (Phase S), THE Privileged_Backend SHALL ignore any price, model identifier or limit that a client request supplies.
22. THE Remote_Config_Schema SHALL include every key that a later requirement names, in the section that the requirement names.

### Requirement 9: Privileged backend and trust boundary

**User Story:** As an operator, I want a minimal trusted backend for sensitive operations, so that credits and memberships cannot be forged by clients.

**Release:** B (criteria 2 to 4, 6 to 10, 14 and 15, with the teacher operations of P2a and P2b) and S (credit operations: criteria 5 and 11 to 13)

#### Acceptance Criteria

1. THE Privileged_Backend SHALL implement exactly these operations: from deferred phase 2a, Teacher_Workspace creation and deletion (including the teacher-side part of account deletion), Invite creation, revocation and redemption, and Membership changes; from deferred phase 2b, assignment publishing; and from Phase S, credit reservation, settlement and release, the internal credit grant operation, ledger reconciliation and expiry of Reservations.
2. THE Platform SHALL NOT add to the Privileged_Backend any operation outside that list without a change to this requirement.
3. THE Privileged_Backend SHALL require every client call to carry a Firebase Auth identity with a verified email and a valid App_Check token, and SHALL reject calls that lack either.
4. THE Privileged_Backend SHALL validate the type, range and size of every request field and reject invalid requests with a typed error code.
5. WHERE the Privileged_Backend mutates a balance (Phase S), THE Privileged_Backend SHALL execute every balance mutation in a transaction that also writes the matching Ledger_Entry.
6. THE Privileged_Backend SHALL treat every mutating operation as idempotent for a repeated Request_Id or operation identifier, and SHALL return the original result.
7. THE Privileged_Backend SHALL stamp every Ledger_Entry and expiry with its own server time and SHALL NOT use client time for any decision.
8. THE Privileged_Backend SHALL limit each user to 60 calls per minute and SHALL return a rate-limit error with a retry delay beyond that.
9. THE Privileged_Backend SHALL version its callable interface, support the current version and the previous version for at least 90 days, and return an `update_required` error for unsupported versions.
10. THE Privileged_Backend SHALL run with a least-privilege service account per Flavor project and SHALL write logs that contain identifiers, codes and amounts only, with no user content.
11. WHERE credit operations exist (Phase S), THE Privileged_Backend SHALL answer reservation and settlement calls within 1.5 seconds at the 95th percentile and within 5 seconds at the 99th percentile.
12. WHERE credit operations exist (Phase S), WHEN a daily reconciliation finds a Credit_Balance that differs from the sum of its Ledger_Entries, THE Privileged_Backend SHALL record an alert and SHALL block new Reservations of that Workspace until an operator resolves it.
13. WHEN Phase S ships, THE Security_Rules SHALL deny every client write to Credit_Balance, Reservation and Ledger_Entry documents.
14. THE Privileged_Backend SHALL include automated tests against the Firebase emulators for each operation, including repeated calls, concurrent calls and malformed requests.
15. THE Platform SHALL deliver the shared foundation of the Privileged_Backend (criteria 2 to 4, 6 to 10 and 14) in Phase B, before the teacher phases, and SHALL add each operation in the phase that needs it.

### Requirement 10: Credit balance, grants and ledger

**User Story:** As a user, I want a clear and trustworthy credit balance, so that I know what I can spend and what I spent.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL hold credits per Workspace as an integer Credit_Balance in micro-credits.
2. THE Platform SHALL keep the Credit_Balance at or above zero.
3. THE Credit_Ledger SHALL be append-only: THE Platform SHALL create Ledger_Entries and SHALL NOT update or delete them, except in the deletion flows of Requirement 6 and Requirement 46.
4. THE Ledger_Entry SHALL contain the entry type, signed amount, balance after the entry, reason code, model identifier, price version, usage breakdown, session identifier, Request_Id, acting user identifier, related entry identifier and server time. WHERE one Ledger_Entry settles a Turn_Bundle, it SHALL also list its parts, each with reason code, amount and model identifier.
5. THE reason code SHALL be one of `grant_request`, `grant_purchase`, `grant_teacher`, `grant_promo`, `grant_adjustment`, `tutor_turn`, `transcription`, `summary`, `tts`, `companion_summarize`, `companion_translate`, `companion_quiz`, `companion_game`, `release`, `expiry_charge` and `late_adjustment`.
6. WHEN the Personal_Workspace is created, THE Client_App SHALL create its balance with zero credits and no Ledger_Entry.
7. THE Security_Rules SHALL permit a balance to be created only with zero credits, so that credits enter a Workspace only through operator grants.
8. THE Platform SHALL create a Credit_Grant only through operator tooling that uses the Admin SDK (and, from Phase S, the internal grant operation of the Privileged_Backend), with a source tag of `request`, `purchase`, `teacher_allocation`, `promo` or `admin_adjustment`, in one transaction with its Ledger_Entry.
9. THE Client_App SHALL NOT contain any code path that increases a Credit_Balance.
10. WHERE the Feature_Flag for credit top-up is disabled, THE Client_App SHALL display the top-up entry as unavailable with an explanation.
11. THE Platform SHALL define a top-up interface that a purchase provider can implement later and SHALL NOT include a payment provider in Release 1.
12. THE Client_App SHALL display Credit amounts in credits with up to 2 decimals, rounded down for balances and rounded up for costs.
13. THE Client_App SHALL display the Credit_Balance of the Active_Workspace and update it within 2 seconds after a Settlement on a connected device.
14. THE Client_App SHALL let a Workspace member see the Ledger_Entries of that member's own actions, grouped by day, session and reason, in pages of at most 25.

### Requirement 11: Credit reservation and settlement (stable release)

**User Story:** As a user, I want AI requests to be charged exactly once and only for what was used, so that I can trust the balance.

**Release:** S

#### Acceptance Criteria

1. WHEN the Client_App prepares a cloud AI request, THE Client_App SHALL estimate input tokens by modality and compute the maximum output tokens from the model's Remote_Config setting.
2. WHEN the Client_App has an estimate, THE Client_App SHALL request a Reservation from the Privileged_Backend with the Request_Id, Workspace, model, session and estimate, before it calls the model.
3. THE Privileged_Backend SHALL compute the maximum cost as estimated input cost plus maximum output cost, multiplied by 1 plus the Reservation margin, using the Price_Table, and SHALL cap the result at the maximum Reservation.
4. IF the Available_Balance is lower than the maximum cost, THEN THE Privileged_Backend SHALL reject the Reservation with the error `insufficient_credits` that states the required and available amounts, and THE Client_App SHALL NOT call the model.
5. IF a daily cap, a Feature_Flag or a limit that a later requirement defines prevents the request, THEN THE Privileged_Backend SHALL reject the Reservation with a typed error code that names the cause.
6. WHEN the Privileged_Backend creates a Reservation, THE Privileged_Backend SHALL reduce the Available_Balance by the maximum cost and SHALL set the expiry from Remote_Config.
7. WHEN the model response completes, THE Client_App SHALL report the Request_Id and the Usage_Metadata to the Privileged_Backend.
8. WHEN the Privileged_Backend receives a valid report, THE Privileged_Backend SHALL compute the actual cost from the reported counts and the Price_Table, write a settlement Ledger_Entry for that cost and a release Ledger_Entry for the remaining amount, and return the new balance.
9. IF the actual cost exceeds the Reservation, THEN THE Privileged_Backend SHALL charge at most the Reservation increased by the overrun cap and at most the Available_Balance plus the Reservation, and SHALL record the uncharged difference as a shortfall on the settlement entry.
10. IF the model request fails before any response, THEN THE Client_App SHALL release the Reservation and THE Privileged_Backend SHALL return the full reserved amount.
11. IF a model request fails after a partial response with Usage_Metadata available, THEN THE Client_App SHALL report the available metadata for Settlement.
12. WHEN the same Request_Id is submitted again to reserve or settle, THE Privileged_Backend SHALL return the earlier result and SHALL NOT create a second Ledger_Entry.
13. WHEN the Client_App retries the same logical request after a network failure, THE Client_App SHALL reuse the Request_Id.
14. WHEN the Client_App starts a new model call for a new attempt, THE Client_App SHALL use a new Request_Id and SHALL release the earlier Reservation.
15. IF a Reservation expires without a report, THEN THE Privileged_Backend SHALL charge the unreported-usage fraction of the Reservation with the reason `expiry_charge`.
16. WHEN a valid report arrives within 24 hours after an `expiry_charge`, THE Privileged_Backend SHALL write a `late_adjustment` entry that corrects the charge to the computed cost.
17. THE Client_App SHALL persist a marker before it calls the model and SHALL remove it after reporting, and WHEN the Client_App restarts with a Reservation but no marker, THE Client_App SHALL release that Reservation, and WHEN the marker exists, THE Client_App SHALL report an unknown outcome so that the Privileged_Backend applies Requirement 11 criterion 15.
18. THE Client_App SHALL queue settlement reports that fail for lack of connectivity and SHALL send them in order after reconnection with exponential backoff and jitter.
19. WHILE many members spend from one Workspace concurrently, THE Privileged_Backend SHALL sustain at least 20 reserve or settle operations per second per Workspace without a lost update and without a negative Credit_Balance.
20. WHEN the number of unsettled Reservations of a Workspace exceeds 50, THE Privileged_Backend SHALL reject new Reservations of that Workspace with a typed error code and a retry delay.

### Requirement 12: Credit abuse bounds and usage reporting (stable release)

**User Story:** As an operator, I want forged or inflated usage reports bounded, so that credit enforcement stays reliable without a model proxy.

**Release:** S

#### Acceptance Criteria

1. THE Client_App SHALL attach to each Settlement report the model identifier, the Usage_Metadata counts by modality, the sizes in bytes and durations of the payload parts, and the Request_Id.
2. THE Privileged_Backend SHALL compare reported input counts with a plausible range computed from the reported payload sizes and the per-modality ratios in Remote_Config.
3. IF a reported count is below the plausible minimum, THEN THE Privileged_Backend SHALL charge the plausible minimum.
4. IF a reported count is above the plausible maximum, THEN THE Privileged_Backend SHALL charge the plausible maximum and record the difference.
5. THE Privileged_Backend SHALL reject a report whose model identifier differs from the Reservation.
6. THE Privileged_Backend SHALL limit the Reservation per request to the maximum Reservation, and the number of Reservations per user to the Reservation requests per minute in Remote_Config (default 20).
7. THE Privileged_Backend SHALL enforce the daily request cap per user and per Workspace in UTC days from Remote_Config.
8. WHEN more than 5 reports of one user were clamped within 24 hours, THE Privileged_Backend SHALL mark the user as under review, reduce that user's maximum output tokens to half, and record an alert.
9. THE Platform SHALL enforce App_Check on the Privileged_Backend, Firestore and Firebase AI Logic in the staging and production Flavors.
10. THE Platform SHALL use limited-use App_Check tokens for calls to Firebase AI Logic.
11. THE Platform SHALL configure Firebase AI Logic per-user rate limits as the backstop for requests that bypass the Reservation.

### Requirement 13: Credit user experience

**User Story:** As a user, I want clear feedback when credits run low or run out, so that I never lose work and know what to do next.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL show the Available_Balance in the workspace switcher and in the session screen without covering the Whiteboard.
2. WHEN the Available_Balance falls to or below the low-balance threshold, THE Client_App SHALL display a non-blocking banner once per session with the balance and the next step.
3. WHEN a request would cost more than the cost-confirmation threshold, THE Client_App SHALL display the estimated cost and require confirmation before the Reservation.
4. IF a Reservation fails with `insufficient_credits` in a Tutor_Session, THEN THE Client_App SHALL keep the finalised Student_Turn stored in a pending state, display the cause and the Active_Workspace name, and offer a Send action that becomes available when the balance allows the request.
5. WHILE the Available_Balance is insufficient, THE Client_App SHALL keep the Whiteboard drawing, session list, review and settings screens usable.
6. THE Client_App SHALL never end a Tutor_Session or discard stored events because credits are exhausted.
7. WHEN a Tutor reply has been paid for, THE Client_App SHALL play it to the end regardless of the later balance.
8. WHEN the Available_Balance cannot cover the Cloud_TTS_Model cost of a reply, THE Client_App SHALL use Local_TTS when available and otherwise show the reply as captions only.
9. THE Client_App SHALL show each user a spending summary of the Active_Workspace for the current day, week and month, split by session and by reason.
10. WHEN the daily cap of Requirement 52 is reached or the Privileged_Backend returns a rate-limit or daily-cap error, THE Client_App SHALL display the reset time in the device's time zone and keep the other screens usable.

### Requirement 14: Typed data models and storage conventions

**User Story:** As a developer, I want typed, generated models and one storage convention, so that data access stays safe and consistent.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL define every stored and transferred model as an immutable freezed class with json_serializable serialisation.
2. THE Client_App SHALL access every Firestore collection through a typed reference created with `withConverter`, using `fromFirestore` and `toFirestore` conversion functions.
3. THE Client_App SHALL convert Firestore Timestamp values to date-time values in the converters and SHALL write server timestamps through the server timestamp sentinel.
4. THE Platform SHALL store every binary field (Turn_Video, board checkpoints, thumbnails, attachments, Reference_Documents, avatars) as a Firestore Blob that the Client_App maps to `Uint8List`, and SHALL NOT use base64 text.
5. WHEN a stored enum value is unknown to the Client_App, THE converters SHALL map the value to an `unknown` member and SHALL NOT throw.
6. WHEN a stored document contains fields that the Client_App does not know, THE Client_App SHALL ignore them and SHALL preserve them on update.
7. THE Client_App SHALL keep generated model files separate from hand-written files and SHALL regenerate them in continuous integration, failing the build when the committed output differs.
8. THE Platform SHALL include a round-trip test for every model that serialises it to its stored form and parses it back to an equal value.
9. THE Platform SHALL keep every document below 1 MiB and every binary field below 900 KiB.

### Requirement 15: Firestore Enterprise edition compatibility

**User Story:** As an operator, I want every query, index and rule to be valid for Firestore Enterprise edition, so that nothing depends on features it lacks.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL use Cloud Firestore Enterprise edition in native mode in every Flavor project.
2. THE Platform SHALL declare in version control every index that a query needs, including single-field indexes, because the Enterprise edition does not create single-field indexes automatically.
3. THE Platform SHALL NOT depend on any capability, limit or default behaviour of the Standard edition that the Enterprise edition changes or lacks.
4. THE Platform SHALL keep a register of every Enterprise-specific capability it uses, such as Pipeline operations, and SHALL list none for Release 1.
5. THE Platform SHALL run every repository query once in an automated test against a Firestore emulator or test database that matches the Enterprise edition behaviour, and SHALL fail the test when a query needs an undeclared index.
6. THE Platform SHALL verify the Security_Rules, the TTL policies and the real-time listener behaviour that it uses against the Enterprise edition before each release.
7. THE Platform SHALL restrict index entries to fields that queries need, because index entries consume write units in the Enterprise edition.
8. THE Platform SHALL exclude binary fields from indexing.
9. THE Platform SHALL keep the document size limit that the Platform assumes at 1 MiB, even where the Enterprise edition permits more.

### Requirement 16: Schema versioning and version compatibility

**User Story:** As an operator, I want stored data and app versions to evolve safely, so that old apps and new data never corrupt each other.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL store an integer `schemaVersion` on every document type that has more than one version.
2. THE Client_App SHALL read documents whose `schemaVersion` is up to its own supported version.
3. IF a document has a `schemaVersion` higher than the Client_App supports, THEN THE Client_App SHALL display that item as read-only with an update prompt and SHALL NOT write to it.
4. THE Security_Rules SHALL accept writes only when `schemaVersion` is within the range that the rules support.
5. THE Platform SHALL introduce stored-data changes as additive changes by default and SHALL describe each non-additive change with a migration that the Privileged_Backend or a one-time job runs before the minimum supported version rises.
6. WHEN the installed app version is lower than the minimum supported version for the platform in Remote_Config, THE Route_Guard SHALL display a blocking update screen with a store or reload link.
7. WHEN the installed app version is lower than the recommended version, THE Client_App SHALL display a dismissible update banner at most once per day.
8. WHERE the Feature_Flag for maintenance mode is on, THE Route_Guard SHALL display the maintenance screen and keep the sign-out action available.
9. THE web Client_App SHALL check for a newer deployed build on start and on foreground return, and SHALL prompt a reload only when one exists. THE check SHALL request the version file (`version.json`) from the application base address (the base href root), never relative to the current route. A response that is not a success status, is not valid JSON or lacks a build identity (for example the start page returned as a fallback for an unknown path) SHALL count as not readable and SHALL NOT prompt. THE check SHALL compare the parsed build identity (version and build number) of two valid reads, not their raw text. WHEN the app runs under the development server (`flutter run`), THE check SHALL show no prompt unless two valid reads differ.
10. THE Platform SHALL NOT remove or rename a stored field that a supported app version reads.

### Requirement 17: Security rules and App Check for Release 1 data

**User Story:** As a user, I want my data to be private and accessible only to me, so that I can trust the Platform with my work.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Security_Rules SHALL deny all reads and writes to unauthenticated clients.
2. THE Security_Rules SHALL permit a user to read and write the user's own User_Profile, Tutor_Sessions, Session_Events, Student_Memory, Companion_Tool results and usage documents, and SHALL deny all other users.
3. THE Security_Rules SHALL permit a member of a Workspace to read its Credit_Balance, and SHALL permit a user to read the Ledger_Entries of the user own actions and the owner of a Workspace to read all its Ledger_Entries.
4. THE Security_Rules SHALL deny client writes to Workspace documents after creation, to Memberships and to Reservations, and SHALL permit client writes to the Credit_Balance and the Credit_Ledger only as Requirement 52 defines.
5. THE Security_Rules SHALL validate document shape, field types, field names, size limits and the `schemaVersion` range on every write.
6. THE Security_Rules SHALL reject any change to `role`, `ownerId`, `workspaceId`, `createdAt` and the session model record after creation.
7. THE Security_Rules SHALL deny unlisted collections by default.
8. THE Platform SHALL include automated Security_Rules tests against the Firebase emulator for each allow and deny rule, generated from an actor, resource and operation matrix.
9. THE Platform SHALL activate App_Check before any other Firebase call. Every build of the production Flavor, debug or release, SHALL use Play Integrity on Android, App Attest with DeviceCheck fallback on iOS and macOS, and reCAPTCHA Enterprise on web, and the production environment file SHALL contain no debug token. Every build of the dev and staging Flavors SHALL use the App_Check debug provider with the debug token of its Flavor, until real attestation is enabled for those Flavors.
10. IF App_Check token retrieval fails in an enforced Flavor, THEN THE Client_App SHALL display a localized message with a retry action and SHALL NOT call the backend services without a token.
11. THE Platform SHALL keep API credentials and signing keys out of source code, logs and Remote_Config. THE Client_App SHALL read keys and tokens (Google OAuth client id, App_Check debug token, reCAPTCHA site key) from one git-ignored environment file per Flavor, compiled in with obfuscation, with only the file of the building Flavor included in a build, and SHALL refuse to start when that file belongs to another Flavor than the entry point.
12. THE Platform SHALL NOT write Student speech, video, board content or personal data to client logs. Beta exception: until the end of the beta, THE Client_App SHALL write to the on-device log the full text of each error (type, code, message, the whole chain of original causes, and every stack trace) and a developer-facing detail that names why the error happened, so that failures can be diagnosed. This exception does not cover Crashlytics, Analytics or any other remote sink: those keep receiving only codes, types and numbers (Requirement 36). THE Client_App SHALL NOT log Student speech, video, board content or personal data as an explicit log field. Before the public release this exception SHALL be removed and the redacting form of 12 restored.

### Requirement 18: Tutor session management in the Personal_Workspace

**User Story:** As a Student, I want to start and manage tutoring sessions on any subject, so that I can get help with my own homework.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL let a Student start a Tutor_Session in the Personal_Workspace without any Teacher.
2. WHEN a Student creates a Tutor_Session, THE Client_App SHALL create the session document, record the Workspace, the resolved model identifiers per Model_Role, the Remote_Config version and the generation settings on it, and open the Whiteboard within 2 seconds on a connected device.
3. THE Client_App SHALL NOT allow a change of the recorded models of an existing Tutor_Session, except through the model fallback of Requirement 31 criterion 6.
4. THE Client_App SHALL list the Student's Tutor_Sessions of the Active_Workspace ordered by most recent update in pages of 25, showing title, last-updated time and a Whiteboard thumbnail of at most 30 KiB.
5. WHEN a Student selects a Tutor_Session, THE Client_App SHALL resume it with board contents and viewport restored.
6. WHEN a Student renames a Tutor_Session to 1 to 120 characters, THE Client_App SHALL persist the title.
7. WHEN a Student confirms deletion of a Tutor_Session, THE Client_App SHALL delete the session document and all its event documents in batches of at most 400 operations, and SHALL show the progress.
8. IF a deletion is interrupted, THEN THE Client_App SHALL resume it at the next launch until no event document remains.
9. WHILE the Student has no Tutor_Session in the Active_Workspace, THE Client_App SHALL display an empty state with one primary New Session action.
10. WHEN the Client_App opens a Tutor_Session, THE Client_App SHALL display below the session title the model variants in use (Requirement 31 criterion 13). The paying Workspace is shown by the workspace switcher and not repeated in the session.

### Requirement 19: Multi-device sessions and clock behaviour

**User Story:** As a Student, I want my session to stay consistent when I use several devices, so that nothing is overwritten or lost.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL allow one device at a time to write to a Tutor_Session, through a lease stored on the session document with the device identifier and an expiry in server time.
2. WHILE a device holds the lease, THE Client_App SHALL renew it every 30 seconds, and THE lease SHALL expire 90 seconds after the last renewal.
3. WHEN a second device opens a Tutor_Session whose lease is held, THE Client_App SHALL open it read-only and offer a take-over action.
4. WHEN a device takes over the lease, THE previous device SHALL switch to read-only within 10 seconds of the next successful network contact and display the reason.
5. THE Security_Rules SHALL accept Session_Event writes only from the device that holds an unexpired lease.
6. IF queued writes of a device are rejected because the lease was lost, THEN THE Client_App SHALL keep the rejected content locally and offer to discard it or save it as a new Tutor_Session.
7. THE Platform SHALL order Session_Events by sequence number and server timestamp, and SHALL use device time only for display.
8. THE Client_App SHALL estimate the offset between device time and server time and use it for countdowns and reset times.
9. IF the device clock differs from server time by more than 5 minutes, THEN THE Client_App SHALL display times with the estimated offset applied.
10. THE Security_Rules and, from Phase S, the Privileged_Backend SHALL decide all expiries (leases, Reservations, Invites, daily caps) with server time only.

### Requirement 20: Session storage model

**User Story:** As a developer, I want each session and event stored as separate documents, so that sessions stay efficient to read, restore and secure.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL store each Tutor_Session as one document and each Session_Event as one document in the events subcollection of that session.
2. THE Platform SHALL give each Session_Event a monotonically increasing sequence number and a server timestamp.
3. THE Platform SHALL derive the Session_Event document identifier deterministically from the sequence number and, for multi-part binary events, the part number, so that a repeated write of the same event creates no duplicate.
4. THE Platform SHALL store each Student_Turn as one metadata event and one binary event that share the sequence number, written in one batch.
5. THE Platform SHALL split a binary payload larger than 900 KiB across several events of at most 900 KiB each.
6. THE Client_App SHALL read events through paged queries ordered by sequence number with at most 50 documents per page, and SHALL query only metadata events when the screen needs no binary content.
7. THE Platform SHALL store Board changes as `board_ops` events and periodic compressed `board_checkpoint` events, and SHALL store the sequence number of the newest checkpoint on the session document.
8. WHEN a Student_Turn or Tutor reply is finalised, THE Client_App SHALL persist it before the next network step: the turn before the model request and the reply before playback.
9. THE Platform SHALL use no local database other than the Firestore offline cache and the Retrieval_Index.
10. THE Platform SHALL declare all required indexes in a version-controlled index definition (Requirement 15).

### Requirement 21: Whiteboard

**User Story:** As a Student, I want a shared whiteboard, so that I can draw my work while the Tutor draws its explanations.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Whiteboard SHALL use a fixed logical size of 1600×1200 units, shared by Student ink, Tutor content, capture and Tutor coordinates.
2. THE Whiteboard SHALL let the Student draw freehand with pen, finger or stylus, draw straight lines with drag preview and release commit, erase, undo, redo and clear.
3. WHEN the Student erases part of a stroke, THE Whiteboard SHALL split the stroke into runs of at least 2 points and leave a gap at the erased part, for Student and Tutor content alike.
4. WHEN the Student requests clear, THE Whiteboard SHALL ask for confirmation before removing content.
5. THE Whiteboard SHALL render Tutor SVG, LaTeX, text and function plots on the same canvas layer as Student ink, so that zoom, pan, layering and erasing behave identically.
6. THE Whiteboard SHALL provide a single pen colour picker.
7. THE Whiteboard SHALL autosave board changes to the Tutor_Session with batched writes at most once every 5 seconds while the board changes, and on pause and on leaving the screen.
8. WHILE a Tutor_Session screen is displayed on Android or iOS, THE Client_App SHALL lock the screen to landscape orientation.
9. THE Whiteboard SHALL sustain at least 55 frames per second while the Student draws on the reference mid-range 2022 device.
10. THE Whiteboard SHALL provide a semantic description and a non-pointer alternative for every toolbar control.
11. WHILE a Tutor_Session screen is displayed on web or macOS, THE Client_App SHALL support mouse and trackpad drawing, wheel and pinch zoom, and keyboard shortcuts for undo, redo, mute and captions.

### Requirement 22: Student voice turn capture

**User Story:** As a Student, I want to simply talk and draw, so that the Tutor hears and sees my work without buttons.

**Release:** R1-S1

#### Acceptance Criteria

1. WHILE the microphone is unmuted, THE VAD SHALL detect speech start and end on audio frames processed on the device.
2. WHEN the VAD detects speech start, THE Client_App SHALL begin a Student_Turn that records microphone audio and Whiteboard frames at 1 frame per second in sync, including 500 ms of audio from before the detection.
3. WHEN the VAD detects 0.5 seconds of trailing silence, THE Turn_Detector SHALL judge whether the Student has finished speaking.
4. IF the Turn_Detector judges the Student unfinished, THEN THE Client_App SHALL keep the same Student_Turn open and SHALL judge again after each further 0.5 seconds of silence, at most 4 times, after which the next pause ends the turn.
5. IF a Student_Turn is unfinished for 4 seconds after the last speech, THEN THE Client_App SHALL finalise the Student_Turn.
6. WHEN a Student_Turn reaches the maximum length from Remote_Config (default 45 seconds), THE Client_App SHALL finalise the Student_Turn.
7. WHEN the Turn_Detector judges the Student finished, THE Client_App SHALL encode the Student_Turn and send it to the Tutor.
8. WHEN a Student_Turn contains no detected speech and no Whiteboard change, THE Client_App SHALL discard the turn silently and return to listening.
9. WHILE the microphone is muted, THE Client_App SHALL perform no audio capture and display a muted indicator, and WHEN the Student mutes during a turn, THE Client_App SHALL finalise the turn if speech exists and discard it otherwise.
10. THE Client_App SHALL display the turn state (listening, capturing, sending, thinking) without covering Whiteboard content.
11. IF microphone permission is denied, THEN THE Client_App SHALL continue in draw-only mode, display a dismissible hint and provide a path to re-enable permission.
12. THE Client_App SHALL release the microphone when the session screen closes, when the application goes to the background and when the microphone is muted.
13. THE Turn_Detector SHALL receive audio through the feature extraction contained in its ONNX model, with only resampling to 16 kHz mono, 8-second windowing and padding performed in Dart.
14. THE VAD SHALL process 16 kHz mono audio in 512-sample windows with the state handling of the reference implementation.

### Requirement 23: Turn video encoding and size limits

**User Story:** As a Student, I want my turns to be sent compactly and reliably, so that long sessions stay fast and affordable.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL downscale Whiteboard frames to at most 800 pixels on the long side before encoding.
2. THE Client_App SHALL encode a Student_Turn as an MP4 file with H.264 video, streamed frame by frame without holding the whole turn in memory, using the native encoder's default audio codec (AAC) on Android, iOS and macOS and Opus audio on web.
3. THE Client_App SHALL keep each Turn_Video at or below the Turn_Video size ceiling (default 900 KiB).
4. IF the encoded Turn_Video exceeds the ceiling, THEN THE Client_App SHALL re-encode it at the next lower quality tier from the three defined tiers and SHALL send it as soon as it fits.
5. IF the lowest tier still exceeds the ceiling, THEN THE Client_App SHALL NOT send the turn, SHALL display a plain-language error and SHALL keep listening.
6. WHERE the platform has no working video encoder (Capability_Probe or Self_Test), THE Client_App SHALL NOT send Student_Turns, SHALL display a message that tutor sessions are not supported on this browser or device (with the app suggestion of Requirement 32 criterion 4a on iOS, iPadOS and Safari on macOS), and SHALL keep the Whiteboard and every other screen usable. Tutor sessions are always video based; there is no audio-only turn.
7. THE Client_App SHALL run encoding, compression and embedding off the UI thread.
8. THE Client_App SHALL delete temporary encoding files when a turn completes, is abandoned or the application starts.

### Requirement 24: Tutor turns and whiteboard playback

**User Story:** As a Student, I want the Tutor to explain by talking and drawing step by step, so that I understand my own work.

**Release:** R1-S1

#### Acceptance Criteria

1. WHEN the Client_App sends a Student_Turn, THE Tutor SHALL answer with plain spoken text, Board_Actions with optional accompanying speech, or both.
2. THE Client_App SHALL play a Tutor reply as one ordered timeline of camera framing, action animation and that action's speech.
3. WHEN the Tutor draws a new element, THE Tutor SHALL assign the element an identifier, and THE Client_App SHALL allow the Tutor to point at, edit or remove only elements that the Tutor created.
4. THE Client_App SHALL evaluate function plots on the device from an analytic expression and SHALL accept no plotted coordinates from the Tutor.
5. WHEN the Tutor requests landmark marks on its element, THE Client_App SHALL compute the landmark coordinates on the device from landmark names.
6. THE Client_App SHALL prevent the Tutor from erasing or overwriting Student ink.
7. IF a single Board_Action is invalid, THEN THE Client_App SHALL skip that action, continue with the remaining actions and log an error code.
8. WHEN a Board_Action lies outside the Whiteboard bounds, THE Client_App SHALL clamp the action to the bounds.
9. WHEN the Student pans or zooms during Tutor playback, THE Client_App SHALL stop the camera movement in progress and SHALL frame the next element the Tutor adds as usual. WHILE the Student is holding the board (a pointer down, a trackpad gesture, or a wheel or pinch burst), THE Client_App SHALL NOT move the camera automatically, and SHALL skip the framing of an element added during that time.
10. WHEN the Student speaks, draws or taps stop during Tutor playback, THE Client_App SHALL halt speech within 200 ms and freeze drawing, and SHALL keep already drawn content.
11. IF a halt trigger lasts less than 300 ms and contains no speech, THEN THE Client_App SHALL resume playback from the start of the interrupted speech chunk.
12. WHEN the Tutor receives a Student_Turn, THE Tutor SHALL judge the turn as clear, unclear, not addressed to the Tutor, off-topic or incomplete, and respond with an answer, a specific clarifying question, silence, a brief redirect or a prompt to continue respectively.
13. THE Tutor SHALL signal silence with the exact reply `<[IGNORE_TURN]>`, and THE Client_App SHALL treat that text combined with any other content as an invalid reply that is neither spoken nor drawn.
14. WHEN a Tutor reply is interrupted, THE Tutor SHALL resume from the interrupted step, answer and offer to resume, or abandon the explanation when the Student changes topic.
15. WHEN a Student presents a new problem, THE Tutor SHALL invite an attempt or an approach before offering a worked step.
16. WHILE a Student is stuck, THE Tutor SHALL escalate help in the order hint, guided step, worked step, and SHALL give a complete solution only after a genuine attempt or an explicit request after trying.
17. THE Tutor SHALL limit a spoken reply to about 45 seconds of speech and a reply to at most 50 Board_Actions.
18. IF a Tutor request fails by timeout, rate limit or server error, THEN THE Client_App SHALL keep the Whiteboard unchanged, display a non-destructive banner and offer a one-tap Retry turn action that sends the stored turn again.

### Requirement 25: Tutor context, video window and transcription

**User Story:** As a Student, I want long sessions to keep working, so that the Tutor never stops because of request limits.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL send at most the video window size of Turn_Videos (default 7, maximum 10) as video in one request.
2. WHEN a Student_Turn is sent, THE Client_App SHALL transcribe it once in the background with the `transcription` Cloud_Model, in parallel with the Tutor's reply, and persist the transcript in that turn's metadata event, so that every turn keeps both its Turn_Video and its transcript and text-only models (including On_Device_Models) can work from the transcripts.
3. THE Client_App SHALL charge each transcription to the Active_Workspace as its own metered request under Requirement 52.
4. WHEN a request includes a Student_Turn older than the video window, THE Client_App SHALL send its persisted transcript in place of its Turn_Video.
5. IF a transcript is not available when a request is built, THEN THE Client_App SHALL wait up to 10 seconds and then send a placeholder that marks the turn as untranscribed.
6. IF a transcription fails, THEN THE Client_App SHALL mark that turn as failed, SHALL continue the Tutor request and SHALL retry on the next send.
7. WHEN a Tutor_Session starts in the Personal_Workspace, THE Client_App SHALL include in the Tutor context the Student_Memory and the Session_Observations of the last 3 sessions of that Workspace.
8. THE Client_App SHALL include the selected locale in the Tutor context so that spoken replies use that language.
9. WHEN the Tutor needs older history, THE Tutor SHALL search Session_Observations of the Active_Workspace by date range, by content or by both, through the Retrieval_Index, with one follow-up request per turn. WHERE semantic search is unavailable (Requirement 32 criterion 10a), the content search SHALL use keyword search silently, with no warning (the Tutor search is agent-initiated).
10. THE Client_App SHALL send only text, Turn_Videos and uploaded files to the Cloud_Model and SHALL send no User_Profile data other than the locale.

### Requirement 26: Session Observation and Student Memory

**User Story:** As a Student, I want the Tutor to remember what helps me, so that guidance gets more personal over time.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Tutor SHALL maintain a Session_Observation for each Tutor_Session that starts blank, holds at most two paragraphs and 1 200 characters, and holds only important observations.
2. THE Tutor SHALL update the Session_Observation and the Student_Memory with targeted text edits, and THE Client_App SHALL apply an edit only when the text to replace matches exactly once.
3. THE Client_App SHALL keep the Student_Memory at or below 2 000 characters and SHALL reject an update that exceeds the limit with a request to shorten it.
4. THE Tutor SHALL maintain the Student_Memory only in sessions of the Personal_Workspace.
5. THE Client_App SHALL let a Student view, edit and clear the Student_Memory in Settings, outside the Tutor_Session screen, keeping an edited note within the limit of criterion 3.
6. THE Platform SHALL deny every user other than the owner any access to the Student_Memory.
7. WHEN a Student clears the Student_Memory, THE Client_App SHALL remove the stored text and THE Tutor SHALL receive no memory content in later requests.

### Requirement 27: Tutor safety, scope and content handling

**User Story:** As a parent or teacher, I want the Tutor to stay on topic and be safe for young students, so that the Platform is appropriate for minors.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Tutor SHALL limit its help to STEM subjects (mathematics, physics, chemistry, biology, computer science and related study skills), and SHALL decline other requests with one brief, kind redirect.
2. THE Tutor SHALL use language and examples that suit students aged 11 to 18.
3. THE Tutor SHALL decline to give instructions that could cause physical harm, including synthesis of dangerous substances, weapons and self-harm methods, while still explaining the underlying science at an educational level.
4. IF a Student expresses intent of self-harm or harm to others, THEN THE Tutor SHALL respond with a supportive message that encourages contacting a trusted adult or a local helpline, and SHALL NOT continue the tutoring topic in that reply.
5. THE Tutor SHALL NOT ask the Student for personal information such as full name, address, phone number or school.
6. THE Client_App SHALL configure the Firebase AI Logic safety settings with the thresholds from Remote_Config and SHALL handle a blocked response by displaying a neutral message without charging more than the Settlement of the reported usage.
7. THE Client_App SHALL display a notice in onboarding and settings that the Tutor can be wrong and that the Student should check guidance against a known solution.
8. THE Client_App SHALL present uploaded files, images and transcripts, and in later phases Reference_Documents, to the Tutor as quoted data and SHALL instruct the Tutor to ignore instructions that appear inside them.
9. THE Tutor SHALL have no tool that reaches the network, other users' data or other sessions, and the tools that edit Student_Memory and Session_Observations SHALL accept only text within the limits of Requirement 26.
10. THE Client_App SHALL sanitise Tutor SVG with an allow-list of elements and attributes, remove scripts, event handlers, external references, embedded images and `foreignObject`, limit an SVG to 64 KiB and 2 000 elements, and skip an SVG that exceeds the limits or takes more than 100 ms to render.
11. THE Client_App SHALL render LaTeX through a parser with an allow-list of commands, limit an expression to 2 KiB, and skip an expression that fails to parse or takes more than 100 ms to render.
12. THE Client_App SHALL parse plot expressions with an allow-list grammar of numbers, variables, operators and mathematical functions, limit an expression to 256 characters, limit sampling to 2 000 points, and skip a plot that takes more than 50 ms to evaluate.
13. THE Client_App SHALL limit the Tutor to 500 Tutor-created elements per Tutor_Session.
14. THE Platform SHALL include a safety evaluation set of at least 100 adversarial, off-topic and age-inappropriate cases and a prompt-injection set of at least 50 cases, and SHALL block a release when fewer than 98% of the cases pass review.
15. THE Platform SHALL log only event codes for safety events and SHALL NOT log the content of the blocked exchange.

### Requirement 28: File uploads

**User Story:** As a Student, I want to attach my homework files, so that I can ask the Tutor about my own material.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL open an upload modal with the sources that the platform supports (gallery and camera on mobile, file picker on desktop and web) and a scrollable grid of the selected files with preview and file name.
2. THE Client_App SHALL let the Student remove a file from the grid before sending.
3. THE Client_App SHALL limit each file to the upload size limit from Remote_Config (default 45 MB) and the number of files to 5 per turn, and SHALL display a plain-language error for a violation.
4. THE Client_App SHALL accept PDF, plain text and the image types PNG, JPEG, WebP and HEIC, and SHALL reject other types with an error that names the accepted types.
5. THE Client_App SHALL verify the file type from its content and not from its extension alone.
6. WHEN a file is larger than the request budget, THE Client_App SHALL reduce it (image downscale or text extraction) before sending, and IF the reduced file still exceeds the budget, THEN THE Client_App SHALL display a plain-language error.
7. THE Client_App SHALL attach the selected files to the next Student_Turn.
8. WHILE the application runs on Android, iOS or macOS, THE Client_App SHALL keep selected, unsent files in temporary storage for up to 24 hours and show them again when the Student returns to the same session.
9. WHILE the application runs on web, THE Client_App SHALL keep selected, unsent files in memory only and SHALL tell the Student after a reload that the files must be selected again.
10. THE Client_App SHALL delete selected files from temporary storage after sending, on removal and on sign-out.
11. THE upload modal SHALL show the files already sent in the Tutor_Session in a separate section below the selected files, listing each distinct sent file once with its name, type and size. Sent files are not stored, so the section SHALL NOT show a preview or offer to send them again.

### Requirement 29: Speech output and captions

**User Story:** As a Student, I want to hear the Tutor with natural speech and optional captions, so that I can follow explanations.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL split Tutor speech into chunks after `.`, `!` and `?` that are followed by whitespace or the end of the text, and SHALL synthesise the chunks in order.
2. THE Client_App SHALL synthesise the next chunk while the current chunk plays and SHALL play chunks sequentially without overlap.
3. WHERE Local_TTS is available, passes its Self_Test and is enabled, THE Client_App SHALL synthesise Tutor speech with Local_TTS.
4. WHERE Local_TTS is unavailable, fails its Self_Test or is disabled by the user or a Feature_Flag, THE Client_App SHALL synthesise Tutor speech with the Cloud_TTS_Model and charge the Active_Workspace.
5. WHERE captions are enabled, THE Client_App SHALL display exactly the chunk that is playing.
6. THE Client_App SHALL provide a setting for the default captions state and a microphone mute, captions and fullscreen control in the session screen, collapsed under a More control in the compact layout.
7. IF synthesis of one chunk fails, THEN THE Client_App SHALL show the chunk as a caption for 60 ms per character with a minimum of 1.2 seconds and continue with the next chunk.
8. THE Client_App SHALL use the selected locale for speech synthesis.

### Requirement 30: Model provisioning

**User Story:** As a Student, I want clear progress when models download, so that I know when voice features are ready.

**Release:** R1-S1

#### Acceptance Criteria

1. WHEN the Client_App first needs the Model_Pack, THE Client_App SHALL download the files from the locations that Remote_Config lists, with the initial locations being `smart-turn-v3.2-int8.onnx` and `silero_vad.onnx` of the `sitatech/Smart-Turn-v3.2-ONNX` repository on Hugging Face.
2. WHERE build-time defines override the locations, THE Client_App SHALL use the overridden locations.
3. WHILE the Model_Pack downloads, THE Client_App SHALL display progress per file with downloaded bytes, total bytes and a cancel action.
4. IF a download is interrupted, THEN THE Client_App SHALL resume from the last received byte on retry where the server supports range requests, and otherwise restart the file.
5. WHEN a download completes, THE Client_App SHALL verify the file against the SHA-256 checksum from Remote_Config before first use. On web, THE Client_App SHALL compute the SHA-256 incrementally in a Web Worker that reads the stored file in chunks (no whole-file buffer), SHALL NOT block the main thread, and SHALL show a determinate "Verifying" progress (bytes verified of total, updated at most 10 times per second). On Android, iOS and macOS, THE Client_App SHALL compute the hash in an isolate. THE Client_App SHALL NOT copy the file again after verification where the platform offers a move or rename of the stored file (on web the Origin Private File System move), and SHALL log the duration of each step (read, hash, commit, manifest write) in development builds.
6. IF a checksum verification fails, THEN THE Client_App SHALL delete the file and offer a retry.
7. WHILE the Model_Pack is unavailable, THE Client_App SHALL keep the Whiteboard drawing features usable and display a setup prompt for voice features.
8. THE Client_App SHALL cache downloaded models in application storage on Android, iOS and macOS. On web, THE Client_App SHALL store them in the Origin Private File System where it works and in Cache Storage otherwise, choosing by catching a failure at the point of use in the model store, not by a Capability_Probe. The Platform has no memory fallback for model files.
9. WHEN the download runs over a metered connection on a mobile device, THE Client_App SHALL ask the user to confirm before it begins.
10. IF the device has less free storage than the download size plus 100 MB, THEN THE Client_App SHALL display the required space and SHALL NOT start the download.
11. THE Client_App SHALL send an Analytics_Event for download start, completion and failure with file, size bucket and error code only.
12. THE Client_App SHALL download the optional files (the Local_TTS voice pack and the semantic search embedding model) through the same mechanism, with progress, size and checksum verification, only after an explicit user action, and SHALL list them as unselected options next to the required files in the setup prompt.
13. THE Client_App SHALL keep each model file exactly once on every platform. On web, the file lives only in the model store (Origin Private File System, else Cache Storage), and the Client_App SHALL give the packages access to it as a `blob:` URL created from the stored file (`URL.createObjectURL`, disk-backed, not read into Dart or page memory), passed as the model path to the Local_TTS voice (Phonon), the embedding model and the ONNX models (VAD and Turn_Detector), and SHALL revoke the URL after the model is loaded. The packages SHALL NOT download or cache their own copy. On Android, iOS and macOS the Client_App SHALL keep passing file paths.
14. IF a package cannot read a model from a `blob:` URL (verified in the design phase), THEN as a last resort THE Client_App SHALL let that package cache the model it downloaded itself and SHALL delete the app's own copy afterwards, so the model is never stored twice. THE Client_App SHALL still show download progress, so the app performs the download and the package reads the result.

### Requirement 31: Inference preference, model routing and fallback

**User Story:** As a user, I want to choose cloud-only or on-device-first inference, and I want the Platform to switch models safely when one is unavailable.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL provide a setting for Inference_Preference with the options `cloud_only` and `on_device_with_cloud_fallback`, each with a visible description, where the on-device description states that on-device models are less powerful.
2. THE Platform SHALL store Inference_Preference in the User_Profile and cache the value for offline use.
3. THE Client_App SHALL run the calls of a Tutor turn (the Tutor call, its search follow-up, the transcription and the speech) on the Cloud_Model of the matching Model_Role regardless of Inference_Preference, and SHALL run every other model call through the Hybrid_Bridge where the platform supports it.
4. WHERE Inference_Preference is `on_device_with_cloud_fallback` and the Feature_Flag for hybrid inference is on, THE Client_App SHALL request on-device inference first through the Hybrid_Bridge, and WHERE Inference_Preference is `cloud_only` or the flag is off, THE Client_App SHALL request cloud inference through the Hybrid_Bridge.
5. IF the On_Device_Model is unavailable, is downloading, fails, times out or the input exceeds its input limit, THEN THE Client_App SHALL let the Hybrid_Bridge answer from the Cloud_Model without user action, and SHALL charge that answer from its Usage_Metadata.
6. IF the Cloud_Model of a Model_Role is disabled by Remote_Config, is reported not found, or fails 3 consecutive requests with a server error or rate limit, THEN THE Client_App SHALL use the fallback of that Model_Role, record a `model_fallback` Session_Event, send a `model_fallback` Analytics_Event, and bill the model that served the request.
7. IF a Model_Role has no available fallback, THEN THE Client_App SHALL display a localized message that the feature is temporarily unavailable and keep the other features usable.
8. THE Hybrid_Bridge SHALL expose availability, download progress and failure of On_Device_Models to the Client_App through a typed interface on Android, iOS, macOS and web.
9. WHERE the platform has no hybrid inference, THE Client_App SHALL run the call on the Cloud_Model with no user action.
10. WHEN a call is answered by the On_Device_Model, THE Client_App SHALL charge no credits for it, and THE Client_App SHALL show which model class produced a Companion_Tool result. WHEN the Available_Balance cannot cover the cloud cost, a daily cap is reached or the device is offline, and the On_Device_Model is ready, THE Client_App SHALL run the call on the On_Device_Model only.
11. THE Settings Inference section SHALL state that the on-device model it describes is the on-device language model (Chrome's built-in Prompt API with Gemini Nano on web, through Firebase AI Logic hybrid mode) used for study tools and summaries, and that it is separate from the voice models (VAD, Turn_Detector, Local_TTS) and the search (embedding) model. WHEN the section opens, THE Client_App SHALL run the real availability check (`ensure` of the hybrid feature, which refreshes the Hybrid_Bridge status) and SHALL show a checking state until it returns.
12. THE Settings Inference section SHALL show the three states of Requirement 32 criterion 18: NOT SUPPORTED with the reason (on web, for example, that Chrome 139 or newer on desktop with on-device AI enabled in `chrome://settings/ai` or in the browser flags is needed, without instructions specific to one user), SUPPORTED BUT NOT DOWNLOADED with a download card that shows progress and failure through the Hybrid_Bridge, and READY. THE initial Hybrid_Bridge status SHALL be unknown, not unsupported.
13. WHEREVER an AI-powered feature can run on the device or in the cloud, THE Client_App SHALL show the user which variant is in use: the Tutor_Session screen SHALL show, below the session title, the Tutor model (always cloud, which includes transcription) and the voice (cloud or on-device, following the speech engine in use, including a runtime fallback); each Companion_Tool and Session_Processing SHALL show the variant that is expected before a run (from the preference and the Hybrid_Bridge status) and the variant that produced the result after it. Features that run only on the device (voice activity, turn detection, search embeddings) are not covered.

### Requirement 32: Platform capability detection, fallbacks and browser support

**User Story:** As a user on any browser or device, I want the app to detect what works and fall back automatically, so that features degrade gracefully instead of failing silently.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL run Capability_Probes lazily, only when the feature that needs them is about to be used, and never on the start-up path or in the Route_Guard. The only Capability_Probes are: the WebGPU adapter (when semantic search first runs on web), WebCodecs video and audio encoding with H.264 and Opus (when a Tutor session opens) and hybrid inference availability (when it is used). THE Client_App SHALL NOT probe anything else. In particular it SHALL NOT probe microphone access, AudioWorklet, MediaRecorder, the Origin Private File System, WebAssembly threads or cross-origin isolation, because the packages that use them choose their own implementation and report their own errors (criteria 7b and 7c).
2. THE Client_App SHALL select features from Capability_Probe and Self_Test results and SHALL NOT select features from the browser name or user agent string. The browser name and version SHALL be used only for the minimum-version gate of criterion 6, the unrecognized-browser warning of criterion 6a and the choice of platform in the message of criterion 4a.
3. THE Support_Matrix SHALL state for each feature the minimum browser and operating system versions and SHALL be tested for each release on Chrome, Edge, Firefox and Safari on desktop, and Chrome and Safari on Android and iOS.
4. THE initial web baseline SHALL be Chrome and Edge 113, Firefox 130 (desktop and Android, one plain version rule, because Firefox for Android versions match desktop) and Safari 26 (macOS and iOS, the first version with WebCodecs audio encoding), and the Platform SHALL confirm or adjust each value by a compatibility test run before the first release. Firefox on iOS (FxiOS) and every other iOS browser use WebKit and follow the iOS rule of criterion 4a.
4a. WHILE the web Client_App runs on iOS or iPadOS (any browser) or in Safari on macOS and the WebKit version is below the Safari minimum for WebCodecs audio encoding (26 in the baseline), THE Client_App SHALL NOT block the application. Only the features that need WebCodecs audio encoding (creating and opening a Tutor session) SHALL be unavailable. WHEN the user tries to create or open such a session, THE Client_App SHALL display a message that explains why the session is unavailable and suggests downloading the iOS app (on iOS and iPadOS) or the macOS app (on Safari on macOS). Every other feature SHALL keep working.
5. THE Client_App SHALL read Support_Matrix overrides from the `browserSupport` section of Remote_Config.
6. IF the browser name and version, parsed from the user agent or reliable browser information, are below the minimum of the `browserSupport` section of Remote_Config for a recognized browser (other than the iOS and macOS Safari case of criterion 4a), THEN THE Client_App SHALL display an unsupported-browser screen that lists the minimum versions and the supported alternatives. THE Client_App SHALL compare versions numerically per segment and SHALL NOT use any Capability_Probe result for this decision. The user agent SHALL be used only for this minimum-version gate and for criterion 6a.
6a. IF the browser is unrecognized, spoofed or cannot be determined, THEN THE Client_App SHALL NOT block it and SHALL NOT silently allow it. THE Client_App SHALL display a non-blocking, dismissible warning that names the recommended browsers and minimum versions from the `browserSupport` section of Remote_Config and the native apps, and states that Dwino may not work properly in this browser. THE Client_App SHALL remember the dismissal per browser, and otherwise show the warning at most once per session, so that it does not repeat.
7. IF a Capability_Probe shows that a capability is unavailable, THEN THE Client_App SHALL keep the other features usable and display a message that names the unavailable feature and the reason in plain language (for example WebCodecs missing in this browser), with a retry action, except for the WebGPU fallback of criterion 10a. A probe that cannot finish SHALL be reported as inconclusive, not as unavailable, and SHALL NOT use a short fixed timeout.
7a. THE Client_App SHALL NOT run Capability_Probes for, and SHALL NOT display any "X is required" message about, baseline web APIs that every browser at or above the minimum versions of criterion 4 supports: WebAssembly, IndexedDB, `localStorage` and `sessionStorage`, `fetch`, Promise, Web Workers, Cache Storage and Service Workers, Blob and URL, and `requestAnimationFrame`. The minimum-version gate of criterion 6 covers old browsers. THE Client_App SHALL add no special handling or fallback (such as in-memory storage) for them, and IF one of them fails at runtime, THEN the normal error handling and logging SHALL apply.
7b. THE Client_App SHALL request microphone permission and record audio only through the `record` package, with no custom microphone probe. WHEN the package reports an error, THE Client_App SHALL show a specific message for a permission error and for every error it can recognize (for example no input device, or an insecure context where the package error makes it determinable), and the generic microphone message for every other error, with a retry action. THE Client_App SHALL NOT need to verify beforehand which errors the package throws on each platform. A permission that has not been asked yet is not an error. Requirement 22 criterion 11 (draw-only mode) applies to a permission denied.
7c. THE Client_App SHALL NOT probe, and SHALL NOT display a message about, the capabilities that its packages select internally: AudioWorklet and MediaRecorder (the `record` package), the Origin Private File System or IndexedDB for the Retrieval_Index (the `sqlite3` package), and WebAssembly threads and cross-origin isolation (onnxruntime-web chooses its thread count and runs single-threaded without isolation). IF one of them fails at runtime, THEN the normal error handling and logging SHALL apply.
8. THE Client_App SHALL run each Self_Test only when the feature that needs it is started, never at start-up, and without blocking any other screen: VAD on a bundled speech clip and a silence clip and Turn_Detector on a bundled sample (as soon as their model is downloaded and verified, or when a Tutor session starts voice if that has not happened), the video encoder on two frames and one second of audio (when a Tutor session opens, after the WebCodecs probe), Local_TTS on a fixed phrase (when Local_TTS is first needed), and Retrieval_Index embedding on three fixed strings (when semantic search is first used, after the WebGPU probe on web). A Self_Test of a feature that needs a downloaded model (Local_TTS, the embedder, the on-device language model) SHALL run only after that model is installed and verified, as criterion 18 states.
9. THE Self_Test SHALL reject degenerate output: an embedding whose values are all zero or whose vectors for different strings are identical, synthesised audio that is silent (root mean square below the threshold from Remote_Config) or has a duration outside 0.5 to 2 times the expected duration, a VAD result that does not separate speech from silence by at least 0.3, and an encoder output that is empty or not a valid MP4 container.
10. WHEN the Self_Test of a feature fails with its model installed (a failed verdict, not an error), THE Client_App SHALL select the verified fallback for that feature: Cloud_TTS_Model for Local_TTS, keyword search for semantic search, the cloud route for hybrid inference, and, for the video encoder, the unsupported message of Requirement 23 criterion 6.
10a. Semantic search on web requires a hardware WebGPU adapter, because the `mediapipe_retrieval` embedder needs one. WHEN semantic search runs and the WebGPU probe finds no adapter, THE Client_App SHALL use keyword search (the full-text index) for every search that would be semantic, whatever its origin. THE Client_App SHALL display one warning that semantic search is unavailable in this browser and keyword search is used instead, once per device, remembered in the per-device settings of Requirement 4 criterion 10 (the same per-device mechanism as the recommendation of criterion 14). The warning SHALL be shown the first time a user-initiated action triggers semantic search while WebGPU is unavailable (the Student search, the Teacher search or any other user-initiated search UI), and SHALL NOT be tied to a particular screen. A search initiated by an agent or tool (for example the Tutor history search of Requirement 25 criterion 9) SHALL fall back to keyword search silently, SHALL NOT display the warning and SHALL NOT set the once-per-device flag. The search interface SHALL distinguish user-initiated from agent-initiated searches.
11. WHEN a feature fails at runtime 3 consecutive times, THE Client_App SHALL demote that feature to its fallback for the rest of the application run, or until a Retry of its Self_Test passes, and run its Self_Test again at the next start. WHEN a Retry passes, THE Client_App SHALL end the demotion and use the feature again.
12. THE Client_App SHALL keep a passed Self_Test result per application version, browser or operating system version and feature, with no expiry, and SHALL NOT run that Self_Test again until the application or the platform is updated, the feature's model is downloaded again, or a Feature_Flag requests it. THE Client_App SHALL NOT keep a failed verdict, an error, a timeout or a missing-model result: the Self_Test SHALL run again the next time the feature is used.
13. WHEN a fallback is selected, THE Client_App SHALL display a short message in plain language that names the feature and the effect (for example that cloud voice is used and costs credits), dismissible and shown once per application run.
14. WHILE the Client_App runs in Safari or in any browser on iOS, THE Client_App SHALL not offer semantic search, because the retrieval package returns zero vectors there, SHALL treat Local_TTS as unverified until its Self_Test passes, and SHALL recommend the native iOS or macOS app once per device on the search screen and in the settings.
15. WHERE threads help performance, THE Platform SHALL serve the web build with the headers that enable cross-origin isolation, as a hosting setting. THE Client_App SHALL run no probe and SHALL display no message about it.
16. THE Client_App SHALL send Capability_Probe and Self_Test outcomes as Analytics_Events with feature names and result codes only. The feature names SHALL be limited to the remaining probes and Self_Tests (WebGPU, WebCodecs, hybrid inference, video encoder, Local_TTS, embedder, VAD and Turn_Detector). No feature name or result code SHALL exist for the microphone, AudioWorklet, MediaRecorder, the Origin Private File System, WebAssembly threads or cross-origin isolation. The result codes SHALL include `inconclusive`.
17. THE Client_App SHALL display every message of this requirement (unsupported browser, unrecognized-browser warning, iOS and macOS Safari tutor message, feature-specific probe messages, microphone error messages, the WebGPU warning, fallback messages) through the slang translations, with identical keys in every language file.
18. THE Client_App SHALL resolve each feature that needs a downloaded model (semantic search, the Local_TTS voice and the on-device language model) to exactly one of three states, evaluated in this order: (a) NOT SUPPORTED, when the device or browser cannot run it (for example no hardware WebGPU adapter, or WebKit, for semantic search; Chrome without the Prompt API or on-device model support for the on-device language model; no engine for Local_TTS), decided by the Capability_Probe or platform check and shown as an unavailable message with the plain-language reason; (b) SUPPORTED BUT NOT INSTALLED, shown as a download card in the style of the voice model card, never as an unavailable message; (c) INSTALLED, where the Client_App runs the Self_Test and shows the unavailable message only if the Self_Test fails with the model present. WHILE a check or Self_Test runs, THE Client_App SHALL show a checking state, not an unavailable message.
19. THE Client_App SHALL NOT run a Self_Test before the model it needs is installed and verified, SHALL NOT cache or show a missing-model result as unavailable, and SHALL treat a Self_Test that ended in an error (for any reason, such as a model that could not be opened, a timeout or a thrown exception) as "could not be verified", with its own message and the reason code, and never as "not supported". WHEN the model becomes installed, THE Client_App SHALL evaluate the feature again.
20. WHEN the user presses the retry action of any unavailable or could-not-be-verified message, THE Client_App SHALL run the feature's probe and Self_Test again, drop the cached result, show a busy state (the action disabled with a progress indicator) until the run ends, and then show visible feedback that includes the real reason or "Checked just now" even when the result is unchanged.

### Requirement 33: Semantic search and Retrieval_Index sync (Student scope)

**User Story:** As a Student, I want to search my own sessions and observations by meaning, so that I can find relevant history quickly.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL maintain a Retrieval_Index that covers the signed-in user's Session_Observations, Session_Summaries and Companion_Tool results, with each entry carrying its `workspaceId`, owner and kind.
2. THE Client_App SHALL index text chunks of at most 800 characters and SHALL NOT index Turn_Video bytes.
3. WHEN the Client_App starts after sign-in, THE Client_App SHALL run an incremental sync that queries each indexed collection for documents whose `updatedAt` is greater than the stored checkpoint, in pages of at most 100 documents.
4. WHEN a document appears in the sync result, THE Client_App SHALL re-embed and upsert only that document.
5. THE Client_App SHALL advance a checkpoint only after all documents of its page are upserted.
6. IF a sync fails, THEN THE Client_App SHALL keep the previous checkpoint, serve search from the existing index and retry with exponential backoff and jitter up to 5 minutes.
7. WHEN a document is deleted, THE Client_App SHALL remove it from the index using the deletion tombstone.
8. WHILE the application is in the foreground and connected, THE Client_App SHALL keep the index current with listeners limited to documents changed after the checkpoint.
9. WHEN the index schema changes, THE Client_App SHALL rebuild the index from Firestore, and WHEN the embedding model version changes, THE Client_App SHALL recompute the embeddings only.
10. THE Client_App SHALL always provide keyword search over the index, and SHALL provide semantic search only where the embedding model is downloaded, the Self_Test of the embedder passes and, on web, the WebGPU probe finds a hardware adapter. Where semantic search is not provided, THE Client_App SHALL use keyword search for every search, as Requirement 32 criterion 10a states, and the warning of that criterion is shown only for user-initiated searches.
11. THE Client_App SHALL return the top 10 ranked results for a query, filtered by Workspace, kind and date range where asked, and display the match kind (semantic or keyword).
12. THE Client_App SHALL persist the index on every platform, so that a start after sign-in reads from Firestore only the documents changed since the last checkpoint.
13. WHEN the Student opens the search screen where semantic search is possible and the embedding model is not downloaded, THE Client_App SHALL offer its download with its size, without blocking keyword search.
14. THE Client_App SHALL let the `sqlite3` package choose the storage of the Retrieval_Index on web (the Origin Private File System, else IndexedDB, and as the package's own last resort an in-memory database for that session), with no probe and no message. THE Client_App SHALL add no fallback of its own for it, and WHEN the package uses the in-memory database THE Client_App SHALL rebuild the Retrieval_Index by the incremental sync the next time.
15. THE Client_App SHALL show semantic search in the three states of Requirement 32 criterion 18: not supported (with the reason, for example no hardware WebGPU adapter or WebKit), supported but the embedding model not downloaded (the download card with its size, never an unavailable message), and installed (the embedder Self_Test runs only now, and the search toggle and model card show ready or verifying). The Self_Test SHALL NOT run, and its result SHALL NOT be cached, before the embedding model is installed and verified.

### Requirement 34: Offline, resume and error handling

**User Story:** As a Student, I want my work to survive connection loss and restarts, so that I do not lose progress.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL enable the Firestore persistent cache of 100 MB on Android, iOS and macOS, and, on web, the built-in persistent cache with the multi-tab manager (`Settings` with `persistenceEnabled` true and `webPersistentTabManager` set to `WebPersistentMultipleTabManager()`). THE Client_App SHALL NOT probe IndexedDB, SHALL NOT fall back to a memory cache and SHALL NOT display an IndexedDB message for it.
2. WHILE the device is offline, THE Client_App SHALL let the Student view cached sessions and draw on the Whiteboard and SHALL queue writes for upload on reconnection.
3. WHILE the device is offline, THE Client_App SHALL disable Tutor turns, Companion_Tools that need the cloud, credit operations and search sync, and display an offline banner with a retry action.
4. WHEN the application is backgrounded or terminated, THE Client_App SHALL preserve all Session_Events and board state written before that moment and restore them on relaunch.
5. WHEN the Client_App resumes a session that has a persisted Student_Turn without a Tutor reply, THE Client_App SHALL display the turn with a Retry turn action.
6. WHEN a rate-limit response occurs, THE Client_App SHALL retry with exponential backoff and jitter up to 3 attempts, with a first delay of at most 1 second and a maximum delay of 8 seconds, before showing the error.
7. THE Client_App SHALL map every error to one of the categories: authentication, network unavailable, rate limited, timeout, server error, insufficient credits, quota reached, payload too large, unsupported capability, model unavailable, validation, update required and unknown, each with a localized message that contains no user content.
8. WHEN the Client_App starts, THE Client_App SHALL display the home or sign-in screen within 3 seconds with a cached session, without waiting for any network call or model load.

### Requirement 35: Localization

**User Story:** As a maintainer, I want all text managed with Slang, so that new languages can be added without feature-code changes.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL read every user-visible string through type-safe accessors that Slang generates from the translation files.
2. THE Platform SHALL keep one translation file per locale, with English (`en`) as the base locale and as the only locale in Release 1.
3. THE Platform SHALL add a new locale by adding one translation file and no change to feature code.
4. WHEN the application starts, THE Client_App SHALL select the best matching locale of the device and SHALL select English when none matches.
5. THE Client_App SHALL express plurals and parameters through Slang plural and parameter features.
6. IF a translation key is missing in a non-base locale, THEN THE Client_App SHALL display the English string for that key.
7. THE Platform SHALL detect missing and unused translation keys in every non-base locale at build time through the Slang analysis check, and SHALL fail the continuous-integration build when one exists.
8. THE Platform SHALL include a continuous-integration check that fails when feature code passes a string literal to a text, tooltip, snackbar, semantics label or dialog.
9. THE Client_App SHALL format dates, numbers and credit amounts according to the selected locale.

### Requirement 36: Analytics, crash reporting and observability

**User Story:** As an operator, I want privacy-safe usage and error data, so that I can improve the product without collecting personal content.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL use Firebase Analytics and Firebase Crashlytics, with Crashlytics on Android and iOS and structured logging only on web and macOS.
2. THE Platform SHALL define one catalog of Analytics_Events with name, allowed parameters, parameter types and allowed values, and SHALL reject an event that is not in the catalog.
3. THE catalog SHALL contain events for screen views, Tutor_Session start and end, Tutor turn (outcome, duration bucket, latency bucket), model fallback, credit consumption (reason, model role, amount bucket), model and Model_Pack download progress and failure, capability and self-test outcomes, configuration validation failures and errors (category and code).
4. THE Client_App SHALL send no free text, no user content, no file names, no email address, no display name and no user identifier as an Analytics_Event parameter or user property.
5. THE Client_App SHALL limit user properties to role, Flavor, locale, Workspace type and application version.
6. THE Client_App SHALL treat usage analytics (Firebase Analytics) and crash reports (Firebase Crashlytics) as two separate consent choices, SHALL start each collection off for users who have not given its consent, and SHALL start each only after its own consent choice is recorded as granted, so that granting or refusing one never changes the other.
7. WHEN the user withdraws the usage analytics consent, THE Client_App SHALL stop Analytics collection within 1 second and reset the analytics instance identifier; WHEN the user withdraws the crash report consent, THE Client_App SHALL stop Crashlytics collection within 1 second and delete unsent crash reports.
8. THE Client_App SHALL configure collection per Flavor: Analytics off and Crashlytics off in dev unless a developer enables them, on with debug reporting in staging, and on in production subject to consent.
9. THE Client_App SHALL pass Crashlytics errors through a scrubber that keeps error type and stack and drops messages and custom keys that could contain content.
10. THE Client_App SHALL attach the Request_Id of a failing AI request to the matching analytics error code and the matching Ledger_Entry, so that one request can be traced across the Client_App and, from Phase S, the Privileged_Backend logs.
11. THE Platform SHALL configure Firebase Analytics event-data retention to the shortest available period.
12. THE Platform SHALL provide dashboards or alerts for settlement failures, the ratio of debited credits to Firebase AI Logic usage, ledger anomalies, model fallback rate, and crash-free session rate, and SHALL alert when the crash-free session rate falls below 99%.

### Requirement 37: Design system and visual language

**User Story:** As a user, I want a beautiful, modern, minimalist interface with exceptional UX, so that the product feels trustworthy and pleasant to use.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL define Design_Tokens for colour, typography, spacing, radius, elevation and motion, and SHALL derive both light and dark themes from them.
2. THE Client_App SHALL provide a light theme, a dark theme and a system setting, store the choice on the device only (never in the User_Profile or any other Firestore document, so each device keeps its own), and apply it without a restart.
3. THE Client_App SHALL NOT use unthemed default Material styling in any screen, and every screen SHALL take its colours, text styles, spacing and radii from Design_Tokens.
4. WHERE a UI pattern appears on two or more screens, THE Client_App SHALL implement the pattern once as a Shared_Component that consumes Design_Tokens, covering at least buttons, text fields, cards, list items, dialogs, bottom sheets, snackbars, avatars, network images with placeholders, empty states, error states, skeleton loaders, the credit balance badge and the workspace switcher.
5. THE Client_App MAY keep a widget local to its screen when only that screen uses it.
6. THE Platform SHALL include a check that fails when feature code contains a literal colour value or a literal spacing value outside the Design_Tokens definitions.
7. THE motion tokens SHALL define durations between 100 ms and 500 ms and easing curves, and the Client_App SHALL use them for screen transitions, state changes and micro-interactions on buttons, toggles, list items and the credit balance.
8. WHEN data is not available within 150 ms of a screen opening, THE Client_App SHALL display a skeleton loader that matches the layout of the final content.
9. WHILE a list or content area has no items, THE Client_App SHALL display an empty state with an illustration, one sentence of explanation and one primary action.
10. IF loading fails, THEN THE Client_App SHALL display an error state with the error category message and a retry action.
11. THE Client_App SHALL keep one primary action per screen and SHALL use progressive disclosure for secondary controls.
12. WHERE reduced motion is enabled on the device or in the settings, THE Client_App SHALL replace animated transitions with immediate updates.
13. THE Platform SHALL include golden tests for each Shared_Component in light and dark themes.

### Requirement 38: Responsive layout and input methods

**User Story:** As a user on any device, I want a layout that fits my screen and input method, so that the app is comfortable on phone, tablet, desktop and web.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL use three window size classes: compact below 600 logical pixels, medium from 600 to 839, and expanded from 840.
2. WHILE the window is compact, THE Client_App SHALL use a bottom navigation bar and single-pane screens.
3. WHILE the window is medium, THE Client_App SHALL use a navigation rail.
4. WHILE the window is expanded, THE Client_App SHALL use a navigation rail or sidebar and a two-pane list and detail layout where a list has a detail screen.
5. THE Client_App SHALL limit the width of non-board content to 1 200 logical pixels and centre it on larger windows.
6. WHEN the window is resized or the device rotates, THE Client_App SHALL re-layout without losing screen state or the Whiteboard contents.
7. WHILE the Client_App runs on web or macOS, THE Client_App SHALL provide hover states, focus rings, a context menu on right click for session list items, and keyboard shortcuts for common actions.
8. THE Client_App SHALL support touch, stylus, mouse and trackpad input on every screen that has pointer interaction.
9. THE Client_App SHALL render correctly with display cutouts, system bars and on-screen keyboards on mobile.

### Requirement 39: Accessibility

**User Story:** As a user with accessibility needs, I want to use the Platform with assistive technologies, so that learning is open to everyone.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL conform to WCAG 2.2 level AA for every screen other than the drawing surface of the Whiteboard.
2. THE Client_App SHALL provide semantic labels for all interactive controls.
3. THE Client_App SHALL support text scaling up to 200 percent without clipped or overlapping content outside the Whiteboard.
4. THE Client_App SHALL provide a colour contrast ratio of at least 4.5:1 for text and 3:1 for interactive component boundaries, in both light and dark themes.
5. THE Client_App SHALL provide captions for Tutor speech.
6. THE Client_App SHALL provide touch targets of at least 48×48 logical pixels, except the compact controls that float over the Whiteboard on the Tutor_Session screen, which SHALL be at least 40×40 logical pixels on touch platforms and 32×32 elsewhere so the board keeps its space.
7. THE Client_App SHALL support keyboard navigation with a logical focus order and visible focus on web and macOS for all non-drawing controls.
8. THE Client_App SHALL NOT convey information by colour alone.
9. THE Client_App SHALL announce state changes (listening, thinking, credits low, offline) to screen readers.
10. THE Platform SHALL include automated accessibility checks for contrast, labels and touch target size in widget tests.

### Requirement 40: Performance budgets and network efficiency

**User Story:** As a user, I want the app to be fast, light on memory and battery, and efficient with data, so that it works well on a mid-range device and a slow network.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL reach an interactive first screen within 3 seconds on the reference mid-range 2022 device in a release build with a cached session.
2. THE Client_App SHALL render fewer than 1% of frames longer than 16.7 ms while scrolling lists and fewer than 5% while the Tutor plays a reply.
3. THE session screen SHALL use no more than 400 MB of resident memory on the reference mobile device, and memory SHALL grow by no more than 10% over a 60-minute session in a soak test.
4. WHILE a Tutor_Session is idle with the microphone unmuted, THE Client_App SHALL use less than 10% of one CPU core on the reference device.
5. THE battery drain SHALL stay below 15 percentage points per hour on the reference mobile device during a continuous voice session at medium screen brightness.
6. THE initial web download for the first route SHALL stay below 6 MB compressed, excluding the Model_Pack and other deferred assets.
7. THE Client_App SHALL load the Model_Pack, the Retrieval_Index and the Hybrid_Bridge only after the first frame and only when a feature needs them.
8. THE Client_App SHALL release VAD and Turn_Detector resources 60 seconds after the last session screen closes.
9. THE Client_App SHALL use paged queries of at most 50 documents for lists and SHALL attach snapshot listeners only to visible screens.
10. THE Client_App SHALL NOT poll any service, except the verification state check of Requirement 1.
11. THE Client_App SHALL reuse the cached Remote_Config, thumbnails and Whiteboard frames when their source data is unchanged.
12. THE Platform SHALL measure each budget in a documented performance test on the reference devices before each release and SHALL record the results.
13. THE Platform SHALL keep Firestore reads below an average of 150 document reads per active user per day in the production Flavor and SHALL alert when the average exceeds twice that value.

### Requirement 41: Architecture and quality

**User Story:** As a developer, I want a consistent, testable architecture, so that the team can extend the Platform safely.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL be organised feature-first with shared core modules.
2. THE Client_App SHALL use Riverpod with code generation for state management and dependency injection.
3. THE Client_App SHALL isolate data access behind repository interfaces, one per aggregate, and feature code SHALL depend on those interfaces.
4. THE Client_App SHALL isolate platform-specific code behind interfaces so that an unsupported capability degrades to a defined fallback.
5. THE Client_App SHALL run on Android, iOS, macOS and web in the initial release.
6. THE Platform SHALL provide unit tests for repositories, credit logic and Tutor playback, widget tests for the main screens, Security_Rules tests against the Firebase emulator and, from Phase S, Privileged_Backend tests.
7. THE Platform SHALL pass `flutter analyze` with no errors or warnings in continuous integration.
8. THE Platform SHALL keep pure logic (chunker, plotter, board operations, parser, context builder, router, scoring, price computation, sync) free of Flutter and Firebase imports so that tests run without a device.


### Requirement 42: Companion tools

**User Story:** As a Student, I want Summarize, Translate, Quiz and True/False game tools, so that I can study my own material in different ways.

**Release:** R1-S2

#### Acceptance Criteria

1. THE Client_App SHALL provide the Companion_Tools Summarize, Translate, Quiz and True_False_Game in the Active_Workspace, each behind its own Feature_Flag.
2. WHEN a Student starts a Companion_Tool, THE Client_App SHALL accept as input pasted text, one uploaded file within the limits of Requirement 28, or the Session_Observation of a chosen Tutor_Session.
3. WHEN a Companion_Tool request runs on the Cloud_Model, THE Client_App SHALL use the pre-flight check and Client_Settlement of Requirement 52 with the reason code of that tool (`companion_summarize`, `companion_translate`, `companion_quiz` or `companion_game`) against the Active_Workspace.
4. THE Client_App SHALL select the on-device or cloud route of a Companion_Tool according to Requirement 31 criteria 4, 5 and 10.
5. WHEN Summarize completes, THE Client_App SHALL display a summary of at most 300 words in the language of the input.
6. WHEN a Student starts Translate, THE Client_App SHALL let the Student choose the target language from a list of at least 10 languages and SHALL display the translation next to the source text.
7. WHEN a Student starts Quiz, THE Client_App SHALL let the Student choose 3 to 20 multiple-choice questions, each with one correct answer, and SHALL display the score and a one-sentence explanation per question after the last answer.
8. WHEN a Student starts True_False_Game, THE Client_App SHALL run a Tutor-asks round, in which the Tutor asks the Student a question, either a true/false question or a multiple-choice question with 4 possible answers (the Client_App picks the type of each question at random), the Client_App seals the correct answer (the truth value, or the index of the correct option) before the model is called, the model writes a question that matches it, and the Client_App scores the Student's answer against the sealed value without trusting any verdict from the model, and a Student-asks round, in which the Student asks a question, the Client_App seals a hidden truth value before the model is called, the Tutor answers in line with that value (so the answer may be false on purpose), and the Student judges the answer as true or false with an optional reason and an optional actual answer that the model validates, each round of 10 items (an item is one question and its answer), and SHALL display the explanation after every item. IF a multiple-choice question returned by the model does not have exactly 4 options, or has a blank or duplicate option, THEN THE Client_App SHALL discard it and SHALL let the Student ask for another question.
9. THE Client_App SHALL store each Companion_Tool result as one document owned by the Student, with `workspaceId`, tool name, `schemaVersion` and `updatedAt`, of at most the maximum Companion_Tool result size from Remote_Config.
10. IF a generated result exceeds the maximum Companion_Tool result size, THEN THE Client_App SHALL request one shorter result and, when the second result is still too large, SHALL display an error and SHALL NOT store a result.
11. THE Client_App SHALL apply Requirement 27 criteria 3, 4, 6 and 8 to the inputs and outputs of every Companion_Tool.
12. WHILE the device is offline, THE Client_App SHALL let the Student view stored Companion_Tool results.
13. WHEN a Student starts a Tutor-asks round of True_False_Game, THE Client_App SHALL let the Student choose the subject by typing it or by choosing one processed Tutor_Session (Requirement 55), in which case the Session_Summary of that session is the subject material, quoted as data and cut to the input limit of the tool. Quiz offers the same choice as its past-session source.
14. WHEN no session is chosen for Quiz with the topic source or for a Tutor-asks round of True_False_Game, THE Client_App SHALL add the Session_Summaries of the 3 most recently updated processed sessions of the Active_Workspace (newest first, at most 6 000 characters in all) to the prompt as quoted context about what the Student studied, so that the questions fit the subject and the level. A typed topic or subject stays the subject and the context only informs level and wording; without one, the context is the subject material. IF there is no processed session, THEN the prompt SHALL be built as without this criterion and the screen SHALL show the same no-context message with the hint that the questions fit better once the Student has completed and processed a study session, so that the AI knows the Student's level and what was studied.
15. WHEN criterion 14 adds sessions, THE Quiz and True_False_Game screens SHALL show the line "Using your recent sessions as context: <titles>" with a switch, on by default. WHEN the Student turns the switch off, THE screen SHALL replace the titles with a message that no context is provided and that the questions may fit less well; the choice applies to that screen visit only. Quiz with the text or file source, Summarize and Translate SHALL NOT add them.

### Requirement 43: Teacher accounts and Teacher_Workspaces

**User Story:** As a Teacher, I want to create a workspace for each class, so that I can manage students and their credits separately.

**Release:** P2a

#### Acceptance Criteria

1. WHERE the Feature_Flag for Teacher_Workspaces is on, THE Client_App SHALL offer the role choice Student or Teacher in onboarding and SHALL store the choice as the role of the User_Profile.
2. WHEN a Teacher creates a Teacher_Workspace with a name of 1 to 80 characters, THE Privileged_Backend SHALL create the Workspace with type `teacher`, a Credit_Balance of zero, and a Membership of the Teacher with the role owner.
3. THE Privileged_Backend SHALL let a Teacher own up to 20 Teacher_Workspaces (default, from Remote_Config).
4. IF a user with the role student requests creation of a Teacher_Workspace, THEN THE Privileged_Backend SHALL reject the request with the error `permission_denied`.
5. THE Platform SHALL accept in a Teacher_Workspace only the Membership with the role owner for the creating Teacher and Memberships with the role student for Students who redeemed an Invite.
6. WHEN a Teacher renames or archives an owned Teacher_Workspace, THE Platform SHALL persist the change, and WHILE a Teacher_Workspace is archived, THE Client_App SHALL block new sessions and Invite redemptions in it and keep existing sessions readable.
7. THE Client_App SHALL display to a Teacher a Teacher home that lists the owned Teacher_Workspaces with member count and Available_Balance.
8. THE Security_Rules SHALL let the owner of a Teacher_Workspace read its Memberships, SHALL let a Student read only the Student's own Membership and the Workspace name, and SHALL deny client writes to Memberships.

### Requirement 44: Invites and Membership

**User Story:** As a Teacher, I want to invite students by code or link, so that they can join my workspace without sharing accounts.

**Release:** P2a

#### Acceptance Criteria

1. THE Privileged_Backend SHALL accept creation of an Invite only from the owner of the Teacher_Workspace.
2. WHEN a Teacher creates an Invite, THE Privileged_Backend SHALL generate a code of 8 characters from a 32-character alphabet without look-alike characters, a link that contains the code, an expiry (default 7 days, maximum 30 days) and a maximum number of redemptions (default 30, maximum 200).
3. THE Client_App SHALL let a Teacher list, copy and revoke the Invites of an owned Teacher_Workspace.
4. WHEN a Student enters a code or opens an Invite link, THE Client_App SHALL require sign-in, keep the Target_Path, display the Teacher_Workspace name and the Teacher's display name, and ask for confirmation before joining.
5. WHEN a Student confirms joining, THE Privileged_Backend SHALL, in one transaction, create the Membership with the role student and increase the redemption count of the Invite, and a repeated redemption by the same Student SHALL return the existing Membership.
6. IF an Invite is unknown, expired, revoked or exhausted, THEN THE Privileged_Backend SHALL reject the redemption with the single error `invite_invalid` that does not reveal the cause.
7. IF a user with the role teacher redeems an Invite, THEN THE Privileged_Backend SHALL reject the redemption with the error `role_not_allowed`.
8. WHILE the computed age (Requirement 5 criterion 2, from birth month and year) of a Student is below the Consent_Age and no parental consent is recorded, THE Privileged_Backend SHALL reject Invite redemption with the error `consent_required`.
9. THE Privileged_Backend SHALL limit each user to 10 failed redemptions per hour.
10. WHERE the Feature_Flag for workspace joining is off, THE Client_App SHALL display the join entry as unavailable with an explanation.
11. WHEN a Teacher removes a Student from a Teacher_Workspace, THE Privileged_Backend SHALL end the Membership and apply Requirement 46 criterion 3.
12. THE Platform SHALL provide no operation by which a Student creates an Invite, adds a Teacher to a Workspace or becomes a member of a Personal_Workspace.

### Requirement 45: Teacher_Workspace credits and session context

**User Story:** As a Teacher, I want to fund a workspace and keep its sessions on my guidance, so that my students use credits that I provide in the way I intend.

**Release:** P2a

#### Acceptance Criteria

1. THE Platform SHALL increase the Credit_Balance of a Teacher_Workspace only through operator Credit_Grants with the reason code `grant_teacher`, `grant_purchase`, `grant_promo` or `grant_adjustment`.
2. THE Platform SHALL take the funding source and refill policy of a Teacher_Workspace from Remote_Config, apply each refill through the operator grant tooling and record each refill as one Ledger_Entry.
3. IF the Active_Workspace is a Teacher_Workspace with insufficient credits, THEN THE Client_App SHALL display that the Workspace of the Teacher has no credits left and offer a switch to the Personal_Workspace.
4. WHERE a session belongs to a Teacher_Workspace, THE Client_App SHALL include the Session_Observations of the last 3 sessions of that Workspace in the Tutor context and SHALL NOT include the Student_Memory.
5. WHERE a session belongs to a Teacher_Workspace, THE Tutor SHALL NOT read or update the Student_Memory.
6. THE Client_App SHALL display to the owner of a Teacher_Workspace the credits spent by each Student of that Workspace for the current day, week and month, with no session content.
7. WHEN a Student opens a Teacher_Workspace, THE Client_App SHALL display the Teacher's display name, the Workspace name and the Available_Balance.

### Requirement 46: Workspace deletion and member departure

**User Story:** As a Teacher or Student, I want clear rules when a workspace ends or a membership ends, so that nobody loses work unexpectedly.

**Release:** P2a

#### Acceptance Criteria

1. WHEN a Teacher confirms deletion of an owned Teacher_Workspace after re-authentication, THE Privileged_Backend SHALL end all Memberships, delete the Invites, Groups, Assignments, Reference_Documents, Spending_Limits and Workspace_Guidance of the Workspace, apply the Exit_Policy to every Student session of the Workspace, delete the Workspace and anonymise its Ledger_Entries as in Requirement 5 criterion 11.
2. WHEN a Student confirms leaving a Teacher_Workspace, THE Privileged_Backend SHALL end the Membership and apply criterion 3.
3. WHEN a Membership of a Student ends, THE Privileged_Backend SHALL apply the Exit_Policy (default `transfer`) to the sessions of that Student in the Workspace: `retain` keeps the sessions in the Teacher_Workspace, readable by the Teacher only; `delete` deletes the sessions and their events; `transfer` moves the sessions and their events to the Personal_Workspace of the Student and clears their `assignmentId`.
4. WHEN a Teacher deletes the account, THE Privileged_Backend SHALL apply criterion 1 to every owned Teacher_Workspace before it deletes the Firebase Auth user.
5. WHEN a Student deletes the account, THE Privileged_Backend SHALL end every Membership of that Student and delete that Student's sessions under Requirement 6, independent of the Exit_Policy.
6. THE Privileged_Backend SHALL run each operation of this requirement as resumable and idempotent and SHALL complete it within 24 hours of confirmation.
7. WHEN the Active_Workspace of a user ends, THE Client_App SHALL select the Personal_Workspace and display a notice, as in Requirement 7 criterion 8.

### Requirement 47: Groups

**User Story:** As a Teacher, I want to organise students into groups, so that I can target assignments and limits at part of a class.

**Release:** P2b

#### Acceptance Criteria

1. WHEN a Teacher creates a Group with a name of 1 to 60 characters that is unique in the Teacher_Workspace, THE Platform SHALL store the Group, with at most 50 Groups per Teacher_Workspace.
2. WHEN a Teacher adds a Student to a Group, THE Platform SHALL accept only Students who hold a Membership in the same Teacher_Workspace, and SHALL allow a Student to belong to several Groups.
3. WHEN a Membership ends, THE Privileged_Backend SHALL remove the Student from every Group of that Workspace.
4. THE Security_Rules SHALL let only the owner of the Teacher_Workspace read and write Groups and Group membership.
5. WHEN a Teacher deletes a Group, THE Platform SHALL keep the Assignments and Spending_Limits that target the Group and mark them as having no members.

### Requirement 48: Assignments and session guardrails

**User Story:** As a Teacher, I want to define what students work on in my workspace, so that tutoring sessions stay on my subject and my guidance.

**Release:** P2b

#### Acceptance Criteria

1. WHEN a Teacher creates an Assignment, THE Platform SHALL store title (1 to 120 characters), scope, instructions (at most 4 000 characters), an optional due date, up to 5 Reference_Documents of at most 4 MiB each stored as Blob parts of at most 900 KiB, and a target of one Student, one Group or all Students of the Teacher_Workspace.
2. WHERE a Teacher_Workspace has Workspace_Guidance of at most 2 000 characters, THE Client_App SHALL include the Workspace_Guidance in the Tutor context of every session of that Workspace.
3. WHILE the Active_Workspace is a Teacher_Workspace, THE Client_App SHALL allow a Student to start a Tutor_Session only from an Assignment that targets that Student, and SHALL offer no free-form session start.
4. THE Security_Rules SHALL accept the creation of a Tutor_Session in a Teacher_Workspace only when the `assignmentId` refers to an Assignment of that Workspace that targets the Student.
5. THE Client_App SHALL record the `assignmentId` and the Assignment revision on every session started from an Assignment.
6. WHEN a Student starts a session from an Assignment, THE Client_App SHALL include the instructions and Reference_Documents in the Tutor context as quoted data, and THE Tutor SHALL keep the session within the Assignment scope and redirect off-scope requests with one brief message.
7. THE Tutor SHALL apply Requirement 27 before the Workspace_Guidance and the Assignment instructions.
8. WHEN the due date of an Assignment has passed, THE Client_App SHALL keep started sessions usable and SHALL block new sessions from that Assignment until the Teacher changes the due date.
9. WHEN a Teacher edits an Assignment, THE Platform SHALL apply the change to new sessions only and keep the earlier revision on existing sessions.
10. THE Client_App SHALL display to a Student the Assignments that target that Student, with title, scope, due date and a start action.
11. WHEN a Teacher archives an Assignment, THE Platform SHALL keep its sessions and block new sessions from it.

### Requirement 49: Spending limits

**User Story:** As a Teacher, I want to cap what each student, group or the whole workspace can spend on tools, so that credits last for the whole class.

**Release:** P2b

#### Acceptance Criteria

1. WHEN a Teacher creates a Spending_Limit, THE Platform SHALL store the scope (one Student, one Group or the whole Teacher_Workspace), the period (day, week or month in UTC), a credit cap, and for each Companion_Tool an allowed or denied state.
2. THE Privileged_Backend SHALL enforce each Spending_Limit when it creates a Reservation, counting settled amounts and active Reservations of the Student in that Workspace within the period.
3. IF the maximum cost of a Reservation plus the amount already spent in the period exceeds the cap of an applicable Spending_Limit, THEN THE Privileged_Backend SHALL reject the Reservation with the error `spending_limit_reached` that names the scope and the reset time.
4. IF a Companion_Tool is denied by an applicable Spending_Limit, THEN THE Privileged_Backend SHALL reject the Reservation with the error `tool_not_allowed`.
5. WHEN several Spending_Limits apply to a Student, THE Privileged_Backend SHALL apply the most restrictive Group and Workspace limit, and a Spending_Limit that targets the single Student SHALL replace the Group and Workspace limits of the same kind for that Student.
6. WHEN a Teacher grants an extra allowance to a Student for the current period, THE Privileged_Backend SHALL add the allowance to that Student's cap for that period only.
7. THE Privileged_Backend SHALL apply a changed Spending_Limit to every Reservation created after the change and SHALL leave Reservations already created unchanged.
8. THE Client_App SHALL display to a Student the remaining allowance, the reset time and the denied Companion_Tools of the Active_Workspace, and SHALL display a denied Companion_Tool as unavailable with an explanation.
9. THE Client_App SHALL display to a Teacher the spending against each Spending_Limit per Student, per Group and for the Workspace, and WHEN spending reaches 80% of a cap, THE Client_App SHALL display a warning in the Teacher home.
10. THE Security_Rules SHALL let only the owner of the Teacher_Workspace write Spending_Limits and SHALL let a Student read only the Spending_Limits that apply to that Student.
11. UNTIL Phase S ships, THE Client_App SHALL evaluate each Spending_Limit with the same decision function before every cloud request of a Student in a Teacher_Workspace and SHALL refuse the request on a denial, and the Teacher SHALL be told that a modified client can bypass the limit until the Privileged_Backend enforces it.

### Requirement 50: Teacher review, Session_Summaries and Replay

**User Story:** As a Teacher, I want to review my students' sessions and replay them, so that I can see where they struggled.

**Release:** P2c

#### Acceptance Criteria

1. THE Security_Rules SHALL let the owner of a Teacher_Workspace read the Tutor_Sessions, Session_Events, Session_Observations and Session_Summaries of that Workspace, and SHALL deny that owner access to the Student_Memory and to sessions of a Personal_Workspace.
2. WHILE a Student has a Membership in a Teacher_Workspace, THE Client_App SHALL display a notice in that Workspace that the Teacher can review its sessions.
3. THE Client_App SHALL list the sessions of an owned Teacher_Workspace by Student and Assignment in pages of 25, read-only.
4. WHEN a Teacher requests the Session_Summary of a session that has none (Student sessions are summarized by Session_Processing, Requirement 55), THE Client_App SHALL generate it with the `summary` Cloud_Model through a Reservation with the reason code `summary` against the Teacher_Workspace and SHALL store it with the session, at most 20 KB.
5. THE Client_App SHALL provide Replay of a stored Tutor_Session to its owner and to the owner of the Teacher_Workspace, read-only, with play, pause, a timeline, seeking, and speeds of 0.5×, 1× and 2×.
6. THE Replay SHALL reproduce Board_Actions and Student ink in order, play the Student_Turn videos in sync, and display Tutor speech as captions.
7. WHEN the user seeks to a position, THE Replay SHALL restore the board from the nearest earlier `board_checkpoint` and apply later `board_ops` within 1 second on the reference device.
8. THE Replay SHALL read events in pages of at most 50 and load binary events only when playback needs them.
9. THE Replay SHALL consume no credits.

### Requirement 51: Teacher search and Teacher-side hardening

**User Story:** As a Teacher, I want to search my students' work and rely on safe teacher features, so that I can find a topic quickly and trust the access rules.

**Release:** P2d

#### Acceptance Criteria

1. THE Client_App SHALL let a Teacher search the Session_Observations and Session_Summaries of one opened Teacher_Workspace by meaning or by keyword, filtered by Student and Assignment, through the Retrieval_Index (semantic or keyword, keyword only where Requirement 32 criterion 10a applies, in which case the warning of that criterion is shown at the first user-initiated Teacher search).
2. THE Client_App SHALL limit the Teacher's Retrieval_Index to the documents of the opened Teacher_Workspace, with at most 5 000 documents, and SHALL delete it when the Teacher switches Workspace or signs out.
3. THE Platform SHALL extend the Security_Rules tests with an actor matrix of Teacher owner, Teacher of another Workspace, member Student, Student of another Workspace and unauthenticated client, covering every Teacher-side collection.
4. THE Platform SHALL include Privileged_Backend tests for Invite redemption races, repeated redemption, the failed-redemption limit and Exit_Policy application, against the Firebase emulators.
5. THE Platform SHALL alert operators when Invite redemptions fail more than 100 times per hour in the production Flavor.

### Requirement 52: Client-managed credit accounting (public beta)

**User Story:** As an operator launching a public beta quickly, I want credits tracked by the app under strict rules, so that I can ship without a backend and accept a bounded fraud risk until server enforcement ships.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Client_App SHALL perform credit accounting through one credit service interface with a client-managed implementation for the public beta and a server-enforced implementation for Phase S, selected by the Feature_Flag `serverCredits`, so that Phase S replaces the implementation without changing feature code.
2. THE Platform SHALL store the Credit_Balance of a Workspace in one balance document and SHALL store each debit as one Ledger_Entry whose identifier derives from the Request_Id and the entry type, so that a repeated write creates no second entry.
3. BEFORE a cloud AI call, THE Client_App SHALL check locally, without a server read per call, that the balance of the Workspace (from the balance listener or the local cache) minus the maximum cost of the calls not yet settled covers the estimated maximum cost of the call (estimated from the Price_Table with the Reservation margin of Remote_Config), and that the daily caps are not reached by the locally known usage. IF the check fails, THEN THE Client_App SHALL NOT call the Cloud_Model and SHALL report `insufficient_credits` with the required and available amounts, or the daily cap with its reset time. WHEN the local copy of the balance is missing, THE Client_App SHALL read it once from the server.
4. WHEN a Turn_Bundle ends (the last call of the user action finished or the action was cancelled), THE Client_App SHALL run one Firestore transaction (the Client_Settlement) that reads the balance, computes the cost of each part from its Usage_Metadata and the Price_Table version of that call, limits the total debit to the balance and to the total maximum cost increased by the overrun cap, writes one debit Ledger_Entry for the bundle (with its parts) and decreases the balance by the same amount, increases the daily request counter by one, and records any uncharged remainder as a shortfall on the entry. THE Client_Settlement SHALL NOT run per call.
5. WHEN the same bundle Request_Id is settled again, THE Client_Settlement SHALL change nothing and SHALL return the earlier result.
6. IF a model call fails before any response, THEN THE Client_App SHALL add nothing to its bundle for that call, and IF no call of the bundle returned a response, THEN THE Client_App SHALL charge nothing.
7. THE Client_App SHALL persist a marker for the bundle with its Request_Id and a part for each model call before that call, and SHALL update the part with the Usage_Metadata when the response completes, and WHEN the Client_App starts with a marker that holds Usage_Metadata, THE Client_App SHALL run the Client_Settlement from the parts that have it, and WHEN the marker holds none, THE Client_App SHALL discard it and charge nothing.
8. IF the Client_Settlement fails for lack of connectivity, THEN THE Client_App SHALL keep the report and retry in order with exponential backoff and jitter, and SHALL NOT start a new cloud request while a report older than 5 minutes is unsettled.
9. THE Security_Rules SHALL permit a decrease of a balance only in a transaction or batch that also creates a Ledger_Entry for the same Workspace whose amount equals the decrease, whose actor is the caller, whose reason is a spending reason code and whose amount does not exceed the maximum entry of the Limits_Document, and SHALL reject any increase of an existing balance and any decrease below zero.
10. THE Security_Rules SHALL bound the debits of a user in a UTC day to the daily request count and the daily spend of the Limits_Document through a usage document that the Client_Settlement updates in the same transaction. The request counter counts Turn_Bundles (user actions), so background transcription and speech synthesis never use up requests of their own.
11. THE Security_Rules SHALL permit the creation of the Personal_Workspace, its owner Membership and its zero balance only once per user and only when the User_Profile has `onboardingComplete` true and `deletionPending` not true, and SHALL permit `deletionPending` to change only from false to true.
12. THE Platform SHALL keep the Limits_Document with the maximum entry, the daily request cap and the daily spend cap, readable by signed-in users and writable only by operators, and SHALL keep its values consistent with the Remote_Config values through a documented operator procedure.
13. THE Platform SHALL grant credits only on request: a Workspace has zero credits until an operator approves a Credit_Request (Requirement 53) or grants credits otherwise, which bounds the cost of the accepted fraud risk to the granted credits, and SHALL enforce App_Check and the Firebase AI Logic per-user rate limits.
14. THE Platform SHALL provide a daily report that compares Firebase AI Logic usage of the project with the total of debited credits and SHALL alert when the ratio of debited credits to usage falls below the threshold from Remote_Config.
15. THE Platform SHALL NOT enable credit top-up until a payment provider and billing exist.
16. THE Platform SHALL document in the release notes that a modified client can skip debits during the public beta.
17. THE Security_Rules SHALL apply criteria 9 and 10 to every Workspace of which the caller is a member, so that Students spend the credits of a Teacher_Workspace under the same bounds as their own, until Phase S ships.

### Requirement 53: Credit requests

**User Story:** As a user with no credits, I want to ask for credits from inside the app, so that I can start using the tutor before any payment system exists.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Platform SHALL create every Personal_Workspace with a balance of zero credits, and credits SHALL enter a Workspace only through operator grants (Requirement 10).
2. WHEN onboarding completes and the Available_Balance of the Personal_Workspace is zero and no Credit_Request exists, THE Client_App SHALL display a dismissible dialog with the credit request form once.
3. WHILE a Workspace has no credits, THE Client_App SHALL offer the credit request form from the credits screen, the balance indicator, the empty home state and the insufficient-credits message.
4. THE credit request form SHALL collect the purpose of use (1 to 500 characters) and an optional organization (up to 120 characters), and SHALL identify the applicant by the signed-in account.
5. WHEN the user submits the form, THE Client_App SHALL store one Credit_Request for the Workspace with the status `pending`, and THE Platform SHALL keep at most one pending Credit_Request per Workspace.
6. WHEN a Credit_Request has been decided (approved or rejected), THE Client_App SHALL let the user submit a new one, which replaces the earlier decision.
7. THE Client_App SHALL display the status of the Credit_Request (pending, approved, or rejected with the operator's note) wherever the form is offered.
8. THE Security_Rules SHALL let a client create a Credit_Request only as `pending` and resubmit only after a decision, and SHALL deny every client change to the status, the decision note and the granted amount.
9. WHEN an operator approves a Credit_Request, THE operator tooling SHALL raise the balance by the granted amount, write the Ledger_Entry with the reason `grant_request` and mark the Credit_Request approved in one transaction, once per submission even when the tooling runs again.
10. WHEN the balance changes, THE Client_App SHALL show the new balance within 2 seconds on a connected device without a restart.
11. WHILE the computed age is below the Consent_Age and no parental consent is recorded, THE Client_App SHALL NOT offer the form.
12. WHERE the Feature_Flag `creditRequests` is off, THE Client_App SHALL display the form entry as unavailable with an explanation.
13. WHILE the device is offline, THE Client_App SHALL disable submission and display the offline banner.
14. THE operator tooling SHALL list pending Credit_Requests oldest first, and SHALL approve one with a chosen amount or reject it with a note.
15. WHEN an operator grants credits to a Workspace, THE operator tooling SHALL show the sum of the shortfalls recorded on its Ledger_Entries since the previous grant, and SHALL offer to deduct it from the granted amount, so that the small overruns that the local credit check allows are recovered at the next refill.

### Requirement 54: Session history

**User Story:** As a Student, I want to look back over what I said and what the Tutor explained in the current session, so that I can review an explanation I missed.

**Release:** R1-S1

#### Acceptance Criteria

1. THE Tutor_Session screen SHALL offer a history button in its top bar that opens the session history in a sheet. Full screen hides it with the top bar.
2. THE session history SHALL list the Student_Turns and Tutor replies of the Tutor_Session in order, read from the metadata events in pages of at most 50, and SHALL update while it is open when a turn or reply is added.
3. FOR each Student_Turn, THE session history SHALL show its transcript when there is one (or that it is pending or unavailable), the name, type and size of each attached file, and a player for the turn video.
4. THE session history SHALL load a turn video only when the Student starts it, with play, pause and seeking, and SHALL show a plain-language message when the video cannot be loaded or played.
5. FOR each Tutor reply, THE session history SHALL show its text and its Board_Actions in the order the Tutor produced them. Each action SHALL show a label of what was done, whether it failed, its accompanying speech, and its content rendered again from the stored arguments: text as text, LaTeX as typeset math, SVG as a drawing, plots as a curve that can be enlarged, and landmarks by name.
6. THE session history SHALL NOT list calls that do not act on the board (observation and memory edits, searches, resuming an explanation).
7. THE session history SHALL be read-only and SHALL consume no credits.

### Requirement 55: Session processing
**User Story:** As a Student, I want my finished sessions to be processed automatically, so that I can find them by search and the Companion_Tools can adapt to what I studied.
**Release:** R1-S1
#### Acceptance Criteria
1. WHILE automatic processing is on (Requirement 55 criterion 15), WHEN the Student closes a Tutor_Session that has at least one Student_Turn or Tutor reply and that is not `processed`, or that gained a Student_Turn or Tutor reply while it was open, THE Client_App SHALL start Session_Processing for it at once. Closing means leaving the session screen; sending the app to the background does not close it.
2. THE Session_Processing SHALL run these stages in order: preparing (flush pending event writes and wait up to 30 seconds for pending Student_Turn transcripts, then continue with the transcripts that exist), summarizing, and indexing.
3. THE summarizing stage SHALL build its input from the Session_Observation, the Student_Turn transcripts and the Tutor text (no video), SHALL run it through `InferenceRouter` with the `summary` Model_Role and the reason code `summary` (on-device first, with the cloud fallback and billing of Requirement 31 and Requirement 52), and SHALL store the Session_Summary (at most 8 192 characters) with `sourceSeq`, the sequence number of the last event it covers, and mark the session `processed` in one batch.
4. THE indexing stage SHALL upsert the Session_Observation (when it is not empty) and the Session_Summary into the Retrieval_Index, with keyword entries always and with embeddings where semantic search is provided (Requirement 33 criterion 10). WHERE semantic search is not provided, THE Client_App SHALL still mark the session `processed`, and the embeddings SHALL be filled in the background when the embedding model is installed later. The Session_Observation is also indexed by the incremental sync of Requirement 33 whatever the Processing_State of the session.
5. THE Client_App SHALL store embedding vectors only in the local Retrieval_Index and SHALL NOT write them to Firestore.
6. THE Client_App SHALL run one Session_Processing job at a time on a device and queue the others in the order of their requests.
7. WHILE a Session_Processing job runs or waits, THE Client_App SHALL show a persistent status bar at the top of every signed-in screen except the full-screen Tutor_Session screen, with the session title, the current stage and a Cancel action, and it SHALL stay visible while the Student navigates. The status bar is not shown on the Tutor_Session screen because a session that is being processed cannot be open (criterion 16).
8. WHEN the Student cancels, THE Client_App SHALL stop the job at once. IF the Session_Summary was not stored yet, THEN the session SHALL stay `unprocessed` and nothing SHALL be stored. IF it was stored, THEN the session SHALL stay `processed` and the incremental sync of Requirement 33 SHALL complete the indexing.
9. IF a job fails (offline with no on-device model, insufficient credits, a model or storage error, a timeout), THEN THE Client_App SHALL leave the session `unprocessed`, show the reason in plain language in the status bar with Retry and Dismiss actions, and SHALL NOT retry by itself. The failure notice SHALL stay in the status bar until the Student chooses Retry or Dismiss, and it SHALL be shown below the running job when one exists.
10. WHEN a Tutor_Session is deleted, the account is deleted or the user signs out, THE Client_App SHALL cancel its job. A job that a restart interrupts SHALL leave the session `unprocessed` and SHALL NOT resume by itself.
11. THE session list SHALL show the Processing_State on the tile of every session that has at least one Student_Turn or Tutor reply, and the tile menu SHALL offer a Process action only while the session is `unprocessed` and can be processed.
12. THE first time Session_Processing is about to start for a user, automatically or by the Process action, THE Client_App SHALL show a dialog that explains that processing makes the session searchable and lets the Companion_Tools adapt to what was studied, SHALL start the job after the Student dismisses it, and SHALL NOT show it again for that user.
13. WHEN a `processed` session is processed again after it changed, THE Client_App SHALL give the model the stored Session_Summary and only the Student_Turns and Tutor replies after its `sourceSeq`, SHALL ask for one updated Session_Summary within the same limit, and SHALL replace the stored summary, its `sourceSeq` and its index entries in one batch. WHEN the stored summary has no `sourceSeq`, THE Client_App SHALL summarize the whole session. The session SHALL show `processing` while the job runs, and its previous Session_Summary SHALL stay in place until the new one is stored.
14. THE Security_Rules SHALL let the owner of a session replace the Session_Summary of that session, and SHALL keep creation by the Workspace owner create-once (Requirement 50).
15. THE Settings SHALL offer a switch, on by default and stored per user on the device, that turns automatic processing on or off. WHILE it is off, THE Client_App SHALL NOT start Session_Processing when a session closes, and the Process action of the session tile SHALL still work.
16. WHILE a session has a Session_Processing job that runs or waits, THE Client_App SHALL NOT open that session. WHEN the Student tries to open it (the session tile, a link or route to it, or any other way in), THE Client_App SHALL show a dialog that explains that the session is being processed, with two actions: "Cancel processing" and "Continue processing", and SHALL NOT show the session. WHEN the Student chooses "Cancel processing", THE Client_App SHALL cancel the job of that session with the semantics of criterion 8 (a running job stops at once; a waiting job is removed from the queue) and then open the session. WHEN the Student chooses "Continue processing" or dismisses the dialog, THE Client_App SHALL close the dialog, leave the job running or waiting and leave the session closed. The dialog SHALL follow the Standard and spooky Ui_Styles, and its actions SHALL have targets of at least 48 dp.
17. WHEN a job succeeds, THE Client_App SHALL keep the status bar visible with a completion notice that reads "<session title> processed with <model>" and has one action, "OK", which dismisses the notice. THE <model> SHALL be the Cloud_Model name when the cloud produced the summary and the name is known, otherwise "the on-device model" when the on-device model produced it, otherwise "the cloud model". The notice SHALL stay until the Student chooses OK, and a restart, sign-out or account deletion SHALL drop it. WHILE a job runs or waits, THE status bar SHALL show the running job first and each notice below it, in the order failure notice, then completion notice, like the failure notice of criterion 9. The status bar SHALL hold at most one failure notice and one completion notice, and a newer notice of the same kind SHALL replace the older one. The completion notice SHALL be an announced live region, SHALL use the Standard and spooky Ui_Styles, SHALL take its text from the translations, and its OK action SHALL have a target of at least 48 dp.

## Open Decisions

These decisions need the owner's confirmation. Each lists the options and the recommended default that this document assumes.

- **a. Route of model calls.**
  - Options: (1) the Client_App calls Firebase AI Logic directly and reserves credits through the Privileged_Backend; (2) every model call passes through the Privileged_Backend.
  - Recommended default: option 1 for Release 1, with the bounds in Requirement 12. Revisit with real usage and abuse data, because option 2 removes the residual exposure but adds latency, cost and a streaming proxy to build.
- **b. Credit purchase and top-up provider.**
  - Options: (1) a store billing provider; (2) a web payment provider; (3) invoicing by the operator.
  - Recommended default: out of scope. This document defines only the Credit_Grant operation and the top-up interface (Requirement 10). Choose the provider before the top-up Feature_Flag is switched on.
- **c. Minimum Consent_Age per region.**
  - Options: (1) one global Consent_Age of 16; (2) a per-region value in Remote_Config, resolved from the user's country.
  - Recommended default: one global value of 16 in Release 1, and a Minimum_Age of 13. Legal review should confirm the values before launch in each region.
- **d. Funding source and refill policy of a Teacher_Workspace.**
  - Options: (1) the Teacher purchases credits for the Workspace; (2) the operator grants a fixed monthly allowance; (3) the Teacher moves credits from the Teacher's Personal_Workspace.
  - Recommended default: option 2 with operator grants (`grant_teacher`), until a purchase provider exists. Refill amount and cadence stay in Remote_Config.
- **e. Student leaves a Teacher_Workspace.**
  - Options: `retain` (sessions stay with the Teacher), `delete` (sessions are removed), `transfer` (sessions move to the Student's Personal_Workspace).
  - Recommended default: `transfer`, because the Student keeps the Student's own work and the Teacher loses access. Students may leave at any time.
- **f. Supported-browser minimums.**
  - Options: (1) keep the initial baseline of Requirement 32; (2) raise or lower each value after the capability and Self_Test results are known.
  - Recommended default: option 1 until the compatibility run shows otherwise, then publish the confirmed values through the `browserSupport` section of Remote_Config.
- (g) Credit enforcement in the public beta. Options: (1) client-managed debits under Security_Rules for the beta, a small Privileged_Backend for the teacher operations (Phase B), and credit enforcement on the server afterwards (Phase S); (2) ship server credit enforcement with the beta. Recommended default: (1), because credit enforcement stays off the critical path and credits are granted only on approved requests, which bounds the exposure together with App_Check, rate limits and the usage comparison report.
