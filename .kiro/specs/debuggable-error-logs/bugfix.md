# Bugfix Requirements Document

## Introduction

Error logs and crash reports carry only the runtime type of an error (`ErrorScrubber` and the old `AppLog.format`), so failures are very hard to debug. A recent change to `AppLog.format` appends the full `$error` text to every line, which also feeds Crashlytics breadcrumbs in all builds and can leak content. Errors need a useful description in development and a safe, classified description in staging and production.

## Bug Analysis

### Current Behavior (Defect)

1.1 WHEN an error is logged or reported in any build THEN the system records only its runtime type (and an `AppError` code), without the code or message that explains the failure.

1.2 WHEN an error is logged through `AppLog.error` in any build THEN the system appends the full error text (`| $error`) to the line, including the breadcrumb sent to Crashlytics, without checking whether the error can carry tutor replies, transcripts, prompts, board content or user-entered text.

1.3 WHEN a call site catches an error THEN the system often logs it without the stack trace, or reports only a type name.

### Expected Behavior (Correct)

2.1 WHEN an error is logged in a debug build THEN the system SHALL write the full error, its message and its stack trace to the console only, and SHALL NOT send anything extra off the device.

2.2 WHEN an error is logged or reported in a staging or production build, or sent to Crashlytics in any build THEN the system SHALL send the error type, its code and its stack trace, and SHALL add the message only for errors from known-safe sources (`FirebaseException` with code, `PlatformException` code and message, HTTP status, package or task errors such as the MediaPipe `TaskException`, and `StateError` or `ArgumentError` thrown by app code).

2.3 WHEN an error can carry tutor replies, transcripts, prompts, board content or user-entered text (AI responses, safety results, parsing of model output, config or JSON parse errors holding values) THEN the system SHALL log it as type and code only.

2.4 WHEN an error is logged or reported THEN the system SHALL decide what to include in one central function, and call sites SHALL pass the error object and stack trace, not `runtimeType`.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN a log call has no error THEN the system SHALL CONTINUE TO emit only the event code and numeric fields.

3.2 WHEN Crashlytics or analytics collection is disabled or consent is withdrawn THEN the system SHALL CONTINUE TO send nothing.

3.3 WHEN an error carries content THEN the system SHALL CONTINUE TO keep that content out of logs and crash reports (Requirement 17.12, Property 48).

3.4 WHEN an `AppError` is reported THEN the system SHALL CONTINUE TO include its code, and on web SHALL CONTINUE TO send the coded `app_error` event.
