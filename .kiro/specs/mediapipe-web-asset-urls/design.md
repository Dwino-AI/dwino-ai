# MediaPipe Web Asset URLs Bugfix Design

## Overview

`mediapipe_core` 0.4.0 (`lib/web_task_bridge.dart`) builds `Uri.base.resolve('assets/packages/...')` in `loadPackageScript`, and `WebTaskWorker.create` does the same for `worker.js` and `MediaPipeWebRuntime.resolve(Uri.base)` after an await. The 0.4.1 changelog has no fix. We wrap each app call that creates a MediaPipe web task in a helper that temporarily sets the page URL to the base URL. This is the same class of bug as the earlier version.json fix.

## Glossary

- **Bug_Condition (C)**: A MediaPipe web task is opened while `Uri.base` differs from `document.baseURI`.
- **Property (P)**: Asset URLs resolve against the base URL and the task opens.
- **Preservation**: Native behavior, navigation made during opening, Flutter history state.
- **runAtBaseUrl**: The new web-only helper (no-op on native).

## Bug Details

### Bug Condition

```
FUNCTION isBugCondition(input)
  INPUT: input of type MediaPipeOpen {platform, pageUrl, baseUri}
  OUTPUT: boolean

  RETURN input.platform = web
         AND input.pageUrl != input.baseUri
END FUNCTION
```

### Examples

- On `/settings`, opening Phonon requests `/settings/assets/packages/mediapipe_core/assets/task_bridge.js`, gets index.html and throws. Expected: `/assets/packages/...`.
- On `/`, opening works today and must keep working.
- Two tasks opened concurrently from `/settings` must both resolve correctly.

## Expected Behavior

### Preservation Requirements

**Unchanged Behaviors:**
- Native platforms run `open()` directly.
- A navigation that happens while opening is not undone.
- Flutter's `history.state` is kept.

**Scope:** All inputs where the platform is native or the page URL already equals the base URL are unaffected.

## Hypothesized Root Cause

On web `Uri.base` is the page URL, not `<base href>`. The package resolves relative asset paths against it, synchronously at call start and again after an await in `WebTaskWorker.create`.

## Correctness Properties

Property 1: Bug Condition - MediaPipe assets resolve against the base URL

_For any_ web MediaPipe open where the page URL differs from the base URI, the fixed code SHALL run `open()` with `Uri.base` equal to the base URI for the whole duration of `open()`, so the task opens.

**Validates: Requirements 2.1**

Property 2: Preservation - No side effects outside the open window

_For any_ open where the platform is native or the page is already at the base, the fixed code SHALL not change the URL. After `open()` completes, the original URL SHALL be restored only if `location.href` is still the temporary one, with history state kept.

**Validates: Requirements 3.1, 3.2, 3.3**

## Fix Implementation

### Changes Required

**File**: `app/lib/core/utils/run_at_base_url.dart` (conditional import: web implementation and native no-op stub)

1. **Helper**: `Future<T> runAtBaseUrl<T>(Future<T> Function() open)`.
   - If already at `document.baseURI`, call `open()` only.
   - Otherwise `history.replaceState(history.state, '', base)`, await `open()`, then in `finally` restore the original URL only if `location.href` is still the temporary one.
   - Reference-count concurrent calls. Restore after the last one finishes, using the URL saved by the first.
2. **Seam**: the history access goes through a small interface so a VM test can fake it.
3. **Call sites**: wrap `openPhonon` in `features/tutor/speech/local_speech.dart`, `MediapipeTextEmbedder.open` in `core/search`, and any `mediapipe_audio` task creation.
4. **Docs**: doc comment records the trade-off. The address bar briefly shows the base URL while a model opens. Remove the helper once the package resolves against `document.baseURI`. Fallback if fragile: fork `mediapipe_core` (pure Dart patch; its hooks download prebuilt pinned native libraries).
5. **Credit chip**: update `test/core/widgets/components_test.dart` touch-target test for `minTarget - 8` and refresh goldens.

## Testing Strategy

### Validation Approach

Verify the helper logic on the VM through a fake history, then confirm manually on web from `/settings`.

### Unit Tests

- VM test with fake history: URL is the base during `open()`; the original URL is restored after; no change when already at the base.
- Restore is skipped if the URL changed meanwhile.
- Refcount: concurrent calls restore only after the last finishes. Restore also happens when `open()` throws.

### Property-Based Tests

- None (user-approved scope).

### Integration Tests

- Optional `flutter test --platform chrome` test of the web implementation, if simple.
- Run `flutter test test/core/widgets` after refreshing goldens.
