# Bugfix Requirements Document

## Introduction

On web, opening a MediaPipe task (Phonon TextToSpeech, UniversalEmbedder via MediapipeTextEmbedder, audio tasks) from any route other than `/` fails with `TaskException: Bad state: Unable to load http://localhost:50137/settings/assets/packages/mediapipe_core/assets/task_bridge.js.` The `mediapipe_core` 0.4.0 package resolves asset URLs against `Uri.base`, which on web is the current page URL (path URL strategy) and not the `<base href>`. The server then returns `index.html` for the wrong path. This spec also covers a deliberate credit chip height change that needs its test and goldens updated.

## Bug Analysis

### Current Behavior (Defect)

1.1 WHEN a MediaPipe task is opened on web from a route other than `/` THEN the system requests MediaPipe scripts and workers under the route path (e.g. `/settings/assets/packages/...`) and fails with `TaskException: Unable to load ...task_bridge.js`.

1.2 WHEN the credit chip minHeight was changed to `DwinoLayout.minTarget - 8` THEN the touch-target test in `components_test.dart` and the credit_chip, credit_chip_low and workspace_switcher goldens (light and dark) no longer match.

### Expected Behavior (Correct)

2.1 WHEN a MediaPipe task is opened on web from any route THEN the system SHALL resolve MediaPipe asset URLs against `document.baseURI` and open the task successfully.

2.2 WHEN the credit chip is rendered THEN the test SHALL assert the new minHeight and the goldens SHALL reflect the new size.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN a MediaPipe task is opened on native platforms THEN the system SHALL CONTINUE TO open it with no URL handling.

3.2 WHEN the user navigates while a model is opening THEN the system SHALL CONTINUE TO show the navigated URL, and Flutter's history state SHALL be preserved.

3.3 WHEN a MediaPipe task is opened on web from `/` THEN the system SHALL CONTINUE TO open it successfully.
