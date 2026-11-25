# Debuggable Error Logs Bugfix Design

## Overview

`AppLog` and `ErrorScrubber` either drop everything but the type or (after the `| $error` change) send everything. The fix adds one classifier, `describeError`, used by `AppLog` and by `ErrorScrubber`/`CrashService`. Call sites already pass `error:` to `AppLog.error` in most places; the remaining ones add the stack trace, and the global hooks stay as they are. The main design's "Redacting logger" paragraph and Property 48 are reworded to "no content" instead of "no message". Requirement 17.12 already says no content or personal data, so it stays unchanged.

## Glossary

- **Bug_Condition (C)**: An error is logged or reported and its output is either type-only (too little) or contains an unclassified message (too much).
- **Property (P)**: Output follows the build and the error source: full detail in debug console, type + code + stack plus safe messages elsewhere.
- **Preservation**: Code-and-number-only lines, consent gating and `app_error` on web stay as they are.
- **describeError**: New function in `app/lib/core/utils/error_description.dart` returning `ErrorDescription(type, code, message?)`.
- **Safe source**: `FirebaseException` (code, message), `PlatformException` (code, message), HTTP status errors, package/task errors (MediaPipe `TaskException`), `StateError`/`ArgumentError`.

## Bug Details

### Bug Condition

```
FUNCTION isBugCondition(input)
  INPUT: input of type (error, buildMode, sink)
  OUTPUT: boolean

  RETURN (input.sink IN [console, crashlytics, breadcrumb, appErrorEvent]
          AND output(input) contains only type
          AND (input.buildMode = debug OR isSafeSource(input.error)))
      OR (input.sink IN [crashlytics, breadcrumb]
          AND output(input) contains message
          AND NOT isSafeSource(input.error))
END FUNCTION
```

### Examples

- `FirebaseException(code: 'permission-denied')` in production: logs `FirebaseException`; expected `FirebaseException code=permission-denied` plus message.
- `StateError('config_default.json: x is not valid')` in debug: expected full message and stack on the console.
- A parse error of a tutor reply holding `SECRET-homework`: today the breadcrumb contains the text; expected `FormatException` only.
- `PlatformException` from the microphone in production: expected code and message.

## Expected Behavior

### Preservation Requirements

**Unchanged Behaviors:**
- Log lines without an error contain the event code and numeric fields only.
- No Crashlytics or analytics data is sent without consent; withdrawal still deletes unsent reports.
- `AppError` codes and the web `app_error` event are unchanged.

**Scope:** Everything that is not an error being logged or recorded.

## Hypothesized Root Cause

1. **Type-only scrubber**: `ErrorScrubber.scrub` keeps `runtimeType` and an `AppError` code only.
2. **Unclassified message**: `AppLog.format` appends `$error` for every error and every sink.
3. **Call sites**: some pass no stack trace, and `section_parsers.dart` logs `ConfigException`/`FormatException` whose text can hold values.

## Correctness Properties

Property 1: Bug Condition - Errors are debuggable and safe

_For any_ error that is logged or reported, the fixed logger SHALL write the full error, message and stack trace to the console in debug builds only, and SHALL send type, code and stack trace plus the message only when the error comes from a safe source, never the message of a content-carrying error.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4**

Property 2: Preservation - No content, same gating

_For any_ input that is not an error being logged, or an error carrying content, the fixed code SHALL produce lines and reports with no content, and consent gating, event codes and `app_error` SHALL behave as before.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4**

## Fix Implementation

### Changes Required

**Files**: `app/lib/core/utils/error_description.dart` (new), `app/lib/core/utils/app_log.dart`, `app/lib/core/services/telemetry/error_scrubber.dart`, `app/lib/core/services/telemetry/telemetry_services.dart`

1. **Classifier**: `ErrorDescription describeError(Object error, {bool includeMessage})` returns type, code (`FirebaseException.code`, `PlatformException.code`, `AppError.code`, HTTP status) and the message only when `includeMessage` is true and the error is from a safe source. Unknown types and content-carrying errors (model output, safety, parse errors) get type and code only.
2. **Build mode**: use `kDebugMode` (not `Env.isDev`), because a release build of the dev flavor still reaches Crashlytics and must stay scrubbed. In debug, `AppLog._emit` prints the raw error and stack to the console (`dev.log(error:, stackTrace:)`); `AppLog.format` and the breadcrumb use `describeError(error, includeMessage: true)` for the safe sources only.
3. **Crash reports**: `ErrorScrubber.scrub` uses `describeError` and `ScrubbedError` gains an optional `message`; `CrashSink.recordError` keeps the stack trace.
4. **Call sites**: pass the error and stack trace instead of type names (see tasks).

## Testing Strategy

### Validation Approach

Adapt the existing `app_log_test.dart` so the content property holds for content-carrying errors, and add classifier tests.

### Exploratory Bug Condition Checking

**Test Plan**: Run the adapted tests on the current code. The content-carrying case fails (message in the line) and the safe-source case fails in `ErrorScrubber` (message dropped).

**Test Cases**:
1. **Content error**: `_ContentError('SECRET-x')` line must not contain `SECRET-x` (fails on unfixed code).
2. **Firebase error**: scrubbed output includes code and message (fails on unfixed code).

### Fix Checking

```
FOR ALL input WHERE isBugCondition(input) DO
  ASSERT output(fixed(input)) matches expectedBehavior(input)
END FOR
```

### Preservation Checking

```
FOR ALL input WHERE NOT isBugCondition(input) DO
  ASSERT original(input) = fixed(input)
END FOR
```

### Unit Tests

- `describeError` for each safe source, for an unknown type and for a content error.
- `ErrorScrubber` keeps type, code, safe message and drops content messages.
- Lines without an error are unchanged.

### Property-Based Tests

- For any generated secret text in a content-carrying error, no line, breadcrumb or scrubbed error contains it.
- For any code and numeric fields, lines start with the code and contain the fields.

### Integration Tests

- `CrashService.record` with a fake `CrashSink`: safe error reaches the sink with message, content error without.
