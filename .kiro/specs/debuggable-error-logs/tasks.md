# Implementation Plan

- [x] 1. Implement the logger and the error classifier
  - Add `app/lib/core/utils/error_description.dart` with `describeError(Object error, {bool includeMessage})` and the safe-source list
  - Update `AppLog.format`, `AppLog._emit` and the doc comments in `app/lib/core/utils/app_log.dart`: full error and stack on the console under `kDebugMode`, classified description elsewhere and in breadcrumbs
  - Make `ErrorScrubber.scrub` use `describeError`, add an optional `message` to `ScrubbedError`, and keep the stack trace in `CrashService.record` (`telemetry_services.dart`)
  - _Bug_Condition: isBugCondition(input) from design_
  - _Expected_Behavior: Property 1_
  - _Preservation: Property 2_
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 3.1, 3.2, 3.3, 3.4_

- [~] 2. Update call sites to pass the error object and stack trace
  - Add `stackTrace:` (and `error:` where missing) in: `core/credits/client_credit_service.dart`, `features/tutor/speech/speech_providers.dart`, `core/search/index_sync_providers.dart` (`onFailure`), `core/services/telemetry/telemetry_services.dart` (`catchError` handlers), `core/remote_config/section_parsers.dart` (error type and code only, no message), `core/remote_config/default_config.dart` (replace the `runtimeType` in the `StateError` text with the real cause)
  - Check the other `AppLog.error` sites already pass both: `bootstrap/app_check.dart`, `bootstrap/telemetry.dart`, `core/services/firestore_account_deletion.dart`, `core/services/sign_out_coordinator.dart`, `core/remote_config/remote_settings_service.dart`, `features/tutor/session/tutor_session_controller.dart`, `features/tutor/session/tutor_session_runtime.dart`
  - Keep the tutor reply, safety and tool-call warnings (`tutorReplyInvalid`, `tutorCallRejected`, `tutorTurnFailed`) code-only
  - Update `.kiro/specs/dwino-ai-platform/design.md` "Redacting logger" and Property 48 (and `ErrorScrubber` bullet) to say no content, with safe messages allowed
  - _Requirements: 2.3, 2.4_

- [~] 3. Adapt and add tests
  - Update `app/test/core/utils/app_log_test.dart`: the Property 48 test asserts that content-carrying errors never leak, and that safe-source errors keep code and message
  - Add `app/test/core/utils/error_description_test.dart` and an `ErrorScrubber`/`CrashService` test with a fake `CrashSink`
  - Run `flutter test test/core/utils test/core/services` and `flutter analyze`
  - _Requirements: 2.1, 2.2, 2.3, 3.1, 3.3_

- [~] 4. Checkpoint - Ensure all tests pass
  - Run `flutter analyze` and `flutter test`, and ask the user if questions arise.
