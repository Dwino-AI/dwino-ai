# Implementation Plan

- [x] 1. Add `runAtBaseUrl` helper, call sites and tests
  - Create `app/lib/core/utils/run_at_base_url.dart` with a web implementation, a native no-op and a history seam
  - Wrap `openPhonon` in `local_speech.dart`, `MediapipeTextEmbedder.open` and any `mediapipe_audio` task creation
  - Document the trade-off and the fork fallback in the doc comment
  - VM test of restore, no-op at base, skip restore after navigation, refcount and throw cases through a fake history
  - Optional web test with `--platform chrome` if simple
  - _Bug_Condition: isBugCondition(input) where platform = web AND pageUrl != baseUri_
  - _Expected_Behavior: Property 1_
  - _Preservation: Property 2_
  - _Requirements: 2.1, 3.1, 3.2, 3.3_

- [x] 2. Update credit chip test and goldens
  - Update the credit chip touch-target test in `test/core/widgets/components_test.dart` for `minTarget - 8`
  - Run `flutter test test/core/widgets --update-goldens` and check the credit_chip, credit_chip_low and workspace_switcher goldens (light and dark) changed as expected
  - _Requirements: 2.2_

- [x] 3. Checkpoint - Ensure all tests pass
  - Run `flutter analyze` and `flutter test`. Ask the user if questions arise.
