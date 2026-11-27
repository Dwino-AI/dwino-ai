# Implementation Plan: Spooky UI Style

## Overview

No design document exists for this feature (waived by the user). The technical approach is derived from `requirements.md` and the code base and is noted inside the tasks. Requirements 1 to 6 are largely delivered (commit 252186b); this plan covers the new work: account sync, theme switcher, typography correction, tests, the navigation glyphs/scenery, and the roll-out to every Page, one Page at a time.

Execution rules that apply to every task:
- Run Flutter commands from `app/`. Never hand-edit `app/lib/generated/`; regenerate with `dart run build_runner build --delete-conflicting-outputs` and commit the result with the change that caused it.
- UI code must NEVER await a Firestore write (offline writes complete only after server acknowledgement). Fire and forget and handle errors on the future with `then`/`catchError`.
- Every checkpoint sub-task means: STOP, ask the user, WAIT for the answer. Do not start the next Page before approval and the commit. One commit per Page, files staged by explicit path.
- Use `AppLog`/`AppError` from `app/lib/core/utils` for logging (see `app_log.dart`, `app_error.dart`).
- Ui_Style source of truth: while a user is signed in it comes from the Profile, never from the Local_Copy; the Local_Copy applies only before sign-in (first frame, loading, sign-in, email verification). Standard-style golden updates are allowed only for Settings and the theme switcher overlay.

## Tasks

- [x] 1. Foundations and corrections to the delivered work
  - [x] 1.1 Firestore rules: allow optional `uiStyle` on the profile
    - In `firestore.rules` add `uiStyle` to `profileKeys()` and, in `profileTypesOk(d)`, accept it only when absent or a string equal to `standard` or `spooky` (on create and update). Owner-only write is already enforced by the profile match; do not loosen it. No index change, so no query-plan tests.
    - _Requirements: 2.6, 2.8, 2.9, 13.9_
  - [x] 1.2 Rules tests for `uiStyle`
    - In `tests/firestore-rules/helpers.ts` extend the profile helper with an optional `uiStyle`.
    - Add tests (new file or `profile-preservation.test.ts`/`matrix.test.ts`): `standard` and `spooky` accepted on create and update; unknown string rejected; non-string (number, bool, map) rejected; another user cannot write `uiStyle` of the owner's profile.
    - Add `uiStyle` to the malformed-data table in `tests/firestore-rules/malformed.test.ts`.
    - Run from `tests/firestore-rules/`: `bun install`, then `npm test`.
    - _Requirements: 2.8, 2.9, 13.9, 15.7_
  - [x] 1.3 Data layer: `UserProfile.uiStyle` and `UiStyle` wire names
    - In `app/lib/core/data/models/user_models.dart` add optional `uiStyle` (wire `standard`/`spooky`) to `UserProfile` (freezed + json_serializable) with a tolerant converter: absent, empty or unknown value reads as null, no schema version change.
    - Add wire-name helpers on `UiStyle` (in `app/lib/core/design/tokens.dart` or `core/data/models/enums.dart`, follow existing enum conventions): `wire` and `UiStyle.tryParse(String?)`.
    - Regenerate code with build_runner.
    - Unit tests: round trip, absent/empty/unknown read as null, unknown never throws.
    - _Requirements: 2.6, 1.7, 2.4_
  - [x] 1.4 Repository and fakes: read and write `uiStyle`
    - `app/lib/core/data/repositories/profile_repository.dart`: add a `uiStyle` parameter to the create/upsert and update methods (and a dedicated `updateUiStyle(uid, style)` if it keeps callers simple).
    - Firestore implementation under `app/lib/core/data/repositories/firestore/`: write the field with `set(merge)`/`update`; the method returns the write future without any awaiting at UI level.
    - Update every fake `ProfileRepository` used in `app/test/` (search for `implements ProfileRepository`) and existing callers so analyze passes.
    - _Requirements: 2.7, 2.17_
  - [x] 1.5 Sync `UiStyleChoice` between Local_Copy and Account_Copy
    - `app/lib/core/state/style_providers.dart` (plus `user_providers.dart`, `onboarding_controller.dart`): keep the SharedPreferences key `uiStyle` unscoped (no user id). The Local_Copy is read before the first frame (already done in `main_*`/bootstrap: verify, including loading, sign-in and verification screens) and is used ONLY as the first-frame value and while no user is signed in.
    - Derive the effective style from (auth state, profile stream/state): signed out (or account not yet known, i.e. loading, sign-in, email verification) uses the Local_Copy; signed in uses the Profile and never the Local_Copy (Requirement 2.11).
    - Signed in, Profile has a valid `uiStyle`: apply it within 300 ms after the Profile is loaded and replace the Local_Copy with it.
    - Signed in, Profile has no valid `uiStyle` (absent, empty, unknown value) OR no Profile document exists yet (onboarding): the account style is Standard. Apply Standard within 300 ms after the sign-in/Profile state is known, replace the Local_Copy with `standard`, do NOT write to the Profile, show no error and no toast. Sign-out leaves the Local_Copy untouched.
    - Onboarding: the draft starts at Standard (NOT initialised from the Local_Copy), the Standard card is preselected, the draft carries the selection, and the draft value (including Spooky) is written to the Profile together with the Profile on completion (`onboarding_controller.dart`). Selecting Spooky during onboarding applies it immediately.
    - Every selection writes the Local_Copy (Requirements 1.5, 2.1), including a Spooky pick during onboarding. This is harmless: the Profile is authoritative on the next sign-in (and Standard replaces the Local_Copy if onboarding is abandoned).
    - Change while signed in with a Profile: write the Local_Copy and fire-and-forget the Firestore write (UI code must never await it; handle errors on the future with `then`/`catchError`; a queued offline write is not a failure). Brightness (`ThemeSetting`) is never written remotely.
    - Apply changes to the UI immediately (within 300 ms), without waiting for any write.
    - _Requirements: 1.3, 1.5, 2.1, 2.2, 2.3, 2.4, 2.5, 2.10, 2.11, 2.12, 2.13, 2.14, 2.15, 2.16, 2.17, 2.18_
  - [x] 1.6 Persist-failure handling and toast text
    - Add key `uiStyle.saveFailed` (name per the existing `uiStyle` group) to `app/lib/i18n/en.i18n.json`, wording says the look was changed but the choice could not be saved. Regenerate; run `dart run tool/check_translations.dart`.
    - On a throwing Local_Copy write or a rejected Firestore write (for example permission-denied): keep the selected style applied, log with `AppLog`/`AppError`, show the error toast (`core/widgets/toast.dart`). Offline queued write: no error.
    - _Requirements: 2.19, 2.20, 2.21, 14.1, 14.2_
  - [x] 1.7 Tests for sync, persistence and the persist-failure path
    - Tests under `app/test/core/state/` (use `flutter-test-gotchas-dwino` memory for pitfalls): save/read each style under key `uiStyle`; Local_Copy survives sign-out; profile wins on sign-in and replaces the Local_Copy; profile without `uiStyle` (absent, empty, unknown) gives Standard, resets Local_Copy to `standard`, no profile write, no toast; signed-in user with NO Profile document starts onboarding in Standard even when the Local_Copy is `spooky`, the Local_Copy is reset to `standard`, no Profile write happens, and the Standard card is preselected; user B after user A gets B's profile style, never A's; onboarding draft (including Spooky) is written with the profile on completion; change while signed in updates both copies; Brightness never written to Firestore.
    - Persist failure: throwing Local_Copy write and permission-denied Firestore write keep the style, log, and show the persist-wording toast; a never-completing (offline queued) write shows no error and does not block the UI.
    - _Requirements: 2.1, 2.2, 2.11, 2.12, 2.14, 2.16, 2.17, 2.18, 2.19, 2.20, 15.2, 15.3, 15.8, 15.9_
  - [x] 1.8 Theme switcher with Look and Brightness sections
    - `app/lib/core/widgets/theme_switcher.dart` (`NavigationThemeButton`, `ThemeSetting`, `UiStyleSetting`): build one shared Theme_Switcher widget with sections "Look" (Standard, Spooky) and "Brightness" (Light, Dark, System). Use it in the theme switcher overlay (the menu opened from the theme button in the navigation panel footer, `NavigationThemeButton`) and in `app/lib/features/settings/settings_page.dart`, replacing the separate Theme and Look cards. The navigation panel itself gains no section.
    - In Spooky: Brightness options stay visible with the stored choice shown unchanged, not selectable, disabled semantics, still readable (>= 3:1), plus a note that the Spooky_Style is always dark. `app/lib/app.dart` uses dark theme mode while spooky regardless of the stored choice; switching back enables and applies the stored choice without restart.
    - New strings in `en.i18n.json`, regenerate, translation check. Standard-style goldens elsewhere must stay unchanged; refresh only goldens of Settings and the theme switcher overlay if they exist (`flutter test test/core/widgets --update-goldens` limited to them).
    - _Requirements: 1.3, 1.4, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.13, 10.9, 14.1_
  - [x] 1.9 Tests for the theme switcher
    - Widget tests for Settings and the theme switcher overlay (the menu opened from `NavigationThemeButton`): in Spooky the Brightness section is visible, all options disabled, note shown, theme mode dark; in Standard options are enabled and the stored choice applies; switching back needs no restart.
    - _Requirements: 3.3, 3.4, 3.5, 3.7, 15.10_
  - [x] 1.10 Typography correction: Plain_Font for long text, Gothic_Font for headings
    - `app/lib/core/design/theme.dart`: in the spooky text theme set `bodyLarge`, `bodyMedium`, `bodySmall` back to the plain family (GoogleSansFlex) with spooky colours and a size not below the Standard role; keep display/headline/title/label gothic with size +2 to +8 and weight at least one step heavier (max 900).
    - Set spooky `ListTileThemeData` `titleTextStyle` (gothic title role) and `subtitleTextStyle` (plain body role) so session titles stay gothic and subtitles (for example the last-update line in `features/home/session_list_view.dart`) are plain.
    - Make fallbacks safe: if the Gothic_Font fails to load use the plain family keeping sizes and weights; use `fontFamilyFallback` to the plain family for uncovered glyphs.
    - Audit Long_Text widgets and make them use body roles or the plain family explicitly: tutor replies and transcripts (`features/session`, `features/tutor/board/rich_element_view.dart`), summaries/translations/quiz/game text (`features/companion/companion_widgets.dart`, `companion_pages.dart`, `game/game_page.dart`), text fields, dialog bodies, error/help descriptions (`core/widgets/states.dart`).
    - Confirm `assets/fonts` contains the OFL licence next to `GrenzeGotisch.ttf` and is listed in `pubspec.yaml`.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.8, 4.9_
  - [x] 1.11 Typography tests and text-scale check
    - Tests in `app/test/core/design/`: spooky body roles and list subtitles resolve to the plain family; headings, labels, buttons and list titles to the gothic family; size delta in [2, 8] and weight step >= 1 for gothic roles; plain size >= standard size.
    - Home page test at text scale 3.0 in Spooky (`features/home/home_page.dart`): no overflow exceptions, no clipped text.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.7, 15.11_
  - [x] 1.12 Reduced-motion static pose and live response in existing widgets
    - `app/lib/core/design/spooky/spooky_widgets.dart` (`SpookyHeading`, `SpookyFab`, `SpookyEmptyState`, `SpookyFlame`, ghost eyes in `SpookyToolChip`, `SpookyBackdrop`): under Reduced_Motion show a fixed pose at a single brightness >= 70 percent of full, no flicker. If Reduced_Motion cannot be determined, behave as reduced.
    - Controllers react when `DwinoMotion.reduced` flips: stop within one frame when turned on, resume when turned off, without restart or reopening the screen.
    - Ensure one animation controller per painter, disposed on removal, repaint via the animation listenable (no widget rebuild per frame), `RepaintBoundary` on animated areas > 48x48, no ticking when the screen is hidden or the app is backgrounded (rely on `TickerMode`; do not add controllers that ignore it).
    - _Requirements: 5.10, 5.11, 10.1, 10.2, 11.5, 11.6, 11.7, 12.1, 12.2, 12.3, 12.4, 12.7, 12.8_
  - [x] 1.13 Tests for reduced motion and animation lifecycle
    - Tests in `app/test/core/design/`: in Reduced_Motion each animated widget paints a fixed brightness >= 70 percent and has no active ticker; toggling Reduced_Motion off then on stops/resumes animation; a widget under `TickerMode(enabled: false)` does not tick; controllers are disposed when the widget is removed (no pending tickers at test end).
    - _Requirements: 10.1, 10.2, 11.6, 12.2, 12.3, 12.8, 15.12_
  - [x] 1.14 Smoke tests for every Spooky_Widget and shape
    - For each widget and shape in `spooky_shapes.dart` and `spooky_widgets.dart` (`JaggedBorder`, `ThornBorder`, `SilhouetteBorder`, `SpookyHeading`, `SpookyEdgeFrame`, `SpookyFlame`, `SpookyEmptyState`, `SpookyCard`, `SpookyFab`, `SpookyToolChip`, `SpookyBackdrop`): one pump test in normal mode and one in Reduced_Motion, asserting no exception, no goldens. Include the zero-size layout case (draws nothing) and `JaggedBorder` determinism for indexes 0 to 7.
    - _Requirements: 5.2, 5.11, 15.1_
  - [x] 1.15 Foundations checkpoint: verify and commit by area
    - STOP points: run `flutter analyze`, `flutter test`, `dart run tool/check_translations.dart`, and the rules tests (`bun install`, `npm test` in `tests/firestore-rules/`). All must pass; check `git diff --exit-code -- lib/generated` is clean after regeneration.
    - Create SEPARATE commits by area, staging files by explicit path: (1) rules + rules tests; (2) data layer + sync + toast + their tests; (3) theme switcher + tests; (4) typography + tests; (5) reduced-motion fixes and smoke/lifecycle tests. Never stage `.env.*`.
    - Tell the user what was committed, and mention that the theme switcher and the font change are visible. Visual approval is not required, but wait for the user's reply before starting Page 1 (the Navigation task).
    - _Requirements: 9.8, 9.10, 13.6, 13.7, 14.3, 15.13, 15.15_

- [ ] 2. Page: Page 1: Navigation (glyphs, scenery, compact sizing)
  - [ ] 2.1 Convert Page 1: Navigation (glyphs, scenery, compact sizing) to the Spooky_Style
    - Files/folders: `app/lib/core/design/spooky/spooky_nav.dart` (existing, uncommitted, never reviewed), `app/lib/core/widgets/app_scaffold.dart`, `app/lib/features/workspace/workspace_shell.dart`, `app/lib/core/design/spooky/spooky_widgets.dart` (`SpookyBackdrop`, `SpookyToolChip`), `app/lib/features/home/home_page.dart`, `app/lib/core/design/window_size.dart`
    - Wire `SpookyNavGlyph` (house, eye, flame, flask) into the destinations of `app_scaffold.dart` and `workspace_shell.dart` for both the Navigation_Panel and the Bottom_Bar; colour and size come from the surrounding `IconTheme`; the current destination is active (ember fill and glow), others have none. Standard keeps the standard icons.
    - Fill the empty lower part of the expanded Navigation_Panel with `SpookyPanelScenery` (dead tree, swinging lantern, tombstones, mist, embers) scaled to the available width and height; draw nothing below 90 px of free height and leave the items unchanged. In the folded 72 px panel draw a reduced scene when width and height fit, else nothing. Scenery ignores pointers (`IgnorePointer`) and has no semantics (`ExcludeSemantics`).
    - Review `spooky_nav.dart` for Reduced_Motion static pose, one controller per painter, `RepaintBoundary`, brightness >= 70 percent in static pose and flicker rules (no single-frame step > 10 percent, >= 30 percent floor).
    - Compact_Window (`window_size.dart`): smaller cobweb in `SpookyBackdrop`; smaller `SpookyToolChip` drawings that keep one shared row height (labels at the same vertical position) and a 48x48 minimum touch target, extending the hit area when the drawing is smaller. Sizes update in the next frame when the window class changes.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 7.11, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 9.1, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 2.2 Add tests for Page 1: Navigation (glyphs, scenery, compact sizing)
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements. Cover: glyph count and active state, scenery hidden under 90 px, no semantics nodes, pointer pass-through, folded scene, compact vs non-compact sizes, touch targets >= 48, equal tool chip heights at text scale 2.0.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 2.3 Checkpoint: ask the user to review Page 1: Navigation (glyphs, scenery, compact sizing), apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 1: Navigation (glyphs, scenery, compact sizing) (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 3. Page: Page 2: Shared components
  - [ ] 3.1 Convert Page 2: Shared components to the Spooky_Style
    - Files/folders: `app/lib/core/widgets/` (`states.dart`, `loading.dart`, `adaptive_sheet.dart`, `buttons.dart`, `choices.dart`, `surfaces.dart`, `toast.dart`, `floating_panel.dart`, `confirm_cost.dart`, `credit_chip.dart`, `workspace_switcher.dart`, `dwino_ai_logo.dart`), `app/lib/core/design/theme.dart` (dialog, bottom sheet, popup menu, snackbar, chip, switch, input, dropdown, segmented button, list tile themes), `app/lib/features/system/` (`banner_overlay.dart`, `browser_warning_banner.dart`, `semantic_fallback_banner.dart`, `update_banner.dart`)
    - Spooky versions of: empty, error, loading states and skeletons; dialogs (spooky dialog shape), bottom sheets, menus and popup menus; toasts and snackbars; the three banners; buttons, chips, switches, text fields, dropdowns, segmented choices, option cards, section cards, avatars and list rows.
    - Prefer theme-level changes in `theme.dart` (spooky only) plus small spooky variants reusing `JaggedBorder`/`SpookyCard`; add new painters only in `core/design/spooky/`. Later Pages inherit these.
    - Existing goldens in `app/test/core/widgets/goldens` must pass without updates.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 9.2, 9.11, 5.1, 5.9, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 3.2 Add tests for Page 2: Shared components
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 3.3 Checkpoint: ask the user to review Page 2: Shared components, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 2: Shared components (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 4. Page: Page 3: Loading and system pages
  - [ ] 4.1 Convert Page 3: Loading and system pages to the Spooky_Style
    - Files/folders: `app/lib/features/system/loading_page.dart`, `app/lib/features/system/system_pages.dart` (update required, maintenance, unsupported browser, no-access, not-found), related routes in `app/lib/core/routing/`
    - Spooky layout for the loading page, the three blocking pages, no-access and not-found, using the Page 2 components. These screens show before sign-in, so the Local_Copy style applies from the first frame.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 2.3, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 4.2 Add tests for Page 3: Loading and system pages
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 4.3 Checkpoint: ask the user to review Page 3: Loading and system pages, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 3: Loading and system pages (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 5. Page: Page 4: Sign-in and email verification
  - [ ] 5.1 Convert Page 4: Sign-in and email verification to the Spooky_Style
    - Files/folders: `app/lib/features/auth/login_page.dart`, `app/lib/features/auth/email_verification_page.dart`, `app/lib/features/auth/widgets/auth_theme_provider.dart`, `app/lib/features/auth/auth_error_categories.dart` (read only unless needed)
    - Spooky sign-in and email verification. Check how the auth UI package theming in `auth_theme_provider.dart` interacts with `spookyTheme` and feed it the spooky palette, text roles (gothic headings/buttons, plain body) and shapes.
    - Verify no frame is drawn in a different Ui_Style on these screens (Local_Copy applies before sign-in).
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 2.3, 2.13, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 5.2 Add tests for Page 4: Sign-in and email verification
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 5.3 Checkpoint: ask the user to review Page 4: Sign-in and email verification, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 4: Sign-in and email verification (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 6. Page: Page 5: Onboarding
  - [ ] 6.1 Convert Page 5: Onboarding to the Spooky_Style
    - Files/folders: `app/lib/features/onboarding/onboarding_page.dart`, `onboarding_controller.dart`, `onboarding_logic.dart` (read only unless needed)
    - Spooky treatment of all three steps, the progress bar, option cards (including the two Ui_Style cards), the consent step and the too-young page. Keep consent and age handling behaviour unchanged.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 1.2, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 6.2 Add tests for Page 5: Onboarding
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 6.3 Checkpoint: ask the user to review Page 5: Onboarding, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 5: Onboarding (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 7. Page: Page 6: Search
  - [ ] 7.1 Convert Page 6: Search to the Spooky_Style
    - Files/folders: `app/lib/features/search/search_page.dart`
    - Spooky search field, result rows (plain subtitles/snippets), empty and loading states.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 7.2 Add tests for Page 6: Search
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 7.3 Checkpoint: ask the user to review Page 6: Search, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 6: Search (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 8. Page: Page 7: Credits
  - [ ] 8.1 Convert Page 7: Credits to the Spooky_Style
    - Files/folders: `app/lib/features/credits/credits_page.dart`, `credit_widgets.dart`, `credit_request_providers.dart` (read only unless needed), `app/lib/core/widgets/credit_chip.dart`
    - Spooky credits page, credit request dialog and request status.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 8.2 Add tests for Page 7: Credits
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 8.3 Checkpoint: ask the user to review Page 7: Credits, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 7: Credits (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 9. Page: Page 8: Settings (all sections)
  - [ ] 9.1 Convert Page 8: Settings (all sections) to the Spooky_Style
    - Files/folders: `app/lib/features/settings/` (`settings_page.dart`, `inference_settings.dart`, `memory_settings.dart`, `model_settings.dart`), `app/lib/features/account/` (`account_page.dart`, `privacy_settings.dart`, `account_auth.dart`), `app/lib/features/models/` (`embedding_model_card.dart`, `model_setup.dart`, `native_app_hint.dart`)
    - Spooky account, privacy, inference, memory, model settings, embedding model card, delete-account entry and sign-out. Keep the Theme_Switcher from task 1.8.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 9.2 Add tests for Page 8: Settings (all sections)
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 9.3 Checkpoint: ask the user to review Page 8: Settings (all sections), apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 8: Settings (all sections) (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 10. Page: Page 9: Companion tool pages
  - [ ] 10.1 Convert Page 9: Companion tool pages to the Spooky_Style
    - Files/folders: `app/lib/features/companion/companion_pages.dart`, `companion_widgets.dart`, `companion_output.dart`, `app/lib/features/companion/game/game_page.dart`
    - Spooky Summarize, Translate, Quiz and True/False game pages. Long text (summaries, translations, questions, options, explanations, game text) stays in the plain font.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 4.2, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 10.2 Add tests for Page 9: Companion tool pages
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements. Assert long text uses the plain family.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 10.3 Checkpoint: ask the user to review Page 9: Companion tool pages, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 9: Companion tool pages (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 11. Page: Page 10: Account-deleting page
  - [ ] 11.1 Convert Page 10: Account-deleting page to the Spooky_Style
    - Files/folders: `app/lib/features/account/account_deleting_page.dart`, `app/lib/features/account/deletion_progress.dart`
    - Spooky account-deleting page and progress display; playful, never frightening.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.1, 11.1, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 11.2 Add tests for Page 10: Account-deleting page
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 11.3 Checkpoint: ask the user to review Page 10: Account-deleting page, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 10: Account-deleting page (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 12. Page: Page 11: Tutor session chrome only
  - [ ] 12.1 Convert Page 11: Tutor session chrome only to the Spooky_Style
    - Files/folders: `app/lib/features/session/session_page.dart`, `session_view.dart`, `session_controls.dart`, `session_upload_sheet.dart`, `app/lib/features/session/history/session_history_sheet.dart`, `app/lib/features/tutor/board/board_toolbar.dart` (toolbar only)
    - Spooky toolbar, controls, history, upload sheet and the status pill container. Do NOT change the Whiteboard_Surface (`features/tutor/board/board_view.dart`, `board_painters.dart`: paper, ink colours, strokes) or the live voice status area, and add no spooky animation to either (Decision a). No animation in Tutor_Chrome that could lower the Live_Session frame rate or delay the tutor reply.
    - Gate every spooky change with `context.isSpooky`; Standard_Style rendering must stay identical (existing goldens pass without updates). Colours only via `context.colors`/`context.tokens`; drawing code only in `app/lib/core/design/spooky/`; new strings through slang (`en.i18n.json`, then `dart run build_runner build --delete-conflicting-outputs`); decorative widgets excluded from semantics; animation honours Reduced_Motion.
    - _Requirements: 9.5, 12.5, 12.6, 9.1, 9.4, 9.11, 10, 11, 12, 13, 14_
  - [ ] 12.2 Add tests for Page 11: Tutor session chrome only
    - Existing tests of this Page still pass unmodified in the Standard_Style; add a Spooky_Style pump test (normal and Reduced_Motion) that asserts no exceptions and the key spooky elements. Add a test that the board paper and ink colours are identical in both styles and that the status area has no spooky animation.
    - _Requirements: 15.1, 15.5, 15.6_
  - [ ] 12.3 Checkpoint: ask the user to review Page 11: Tutor session chrome only, apply feedback, then commit with explicit paths
    - STOP. Run `flutter analyze` and `flutter test` from `app/` (zero issues, zero failures), plus `dart run tool/check_translations.dart` if strings changed. Optionally render a throwaway golden/widget screenshot to self-check, then delete it.
    - Ask the user to review Page 11: Tutor session chrome only (use user_input) and WAIT for the answer. Do not start the next task or Page before the user approves.
    - If the user asks for changes: apply them, re-run the checks, and ask again. No commit until approval.
    - After approval: create exactly ONE git commit for this Page, staging files by explicit path (never `git add -A`; no unrelated generated files, no `.env.*`). Format only touched files, keeping each file's width (120 columns; `features/home/home_page.dart` uses 80).
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 15.13, 15.14, 15.15_

- [ ] 13. Final whole-app pass
  - [ ] 13.1 Verify the whole app and fix findings
    - Run `flutter analyze`, `flutter test`, `dart run tool/check_translations.dart`, and the rules tests in `tests/firestore-rules/` (`bun install`, `npm test`); confirm `git diff --exit-code -- lib/generated` is clean.
    - Check every Page at text scale 3.0 and with Reduced_Motion on and off; confirm zero tests removed or skipped and Standard_Style unchanged (existing tests and goldens pass without updates).
    - Check conventions: no colour literals in features, no spooky drawing code outside `core/design/spooky/`, no feature imports another feature's internals, no widget reads a repository directly, every spooky string in slang.
    - Update README or docs only if a doc already describes themes.
    - _Requirements: 3.13, 4.7, 9.4, 10, 11, 12, 13, 14, 15.6, 15.13, 15.15_
  - [ ] 13.2 Checkpoint: report to the user and commit any fixes
    - STOP and tell the user the results; wait for their reply. If fixes were made, create one commit with explicit paths after the user agrees.
    - _Requirements: 9.8, 9.10_

## Notes

- Tasks marked with `*` are optional. Review checkpoints, commit sub-tasks and the tests for sync, persist failure and Firestore rules are never optional.
- Pages are strictly sequential; each ends with a user review checkpoint and one commit.
- Standard_Style rendering must remain unchanged; existing goldens must pass without updates.

## Task Dependency Graph

```json
{
  "waves": [
    {
      "id": 0,
      "tasks": [
        "1.1"
      ]
    },
    {
      "id": 1,
      "tasks": [
        "1.2"
      ]
    },
    {
      "id": 2,
      "tasks": [
        "1.3"
      ]
    },
    {
      "id": 3,
      "tasks": [
        "1.4"
      ]
    },
    {
      "id": 4,
      "tasks": [
        "1.5"
      ]
    },
    {
      "id": 5,
      "tasks": [
        "1.6"
      ]
    },
    {
      "id": 6,
      "tasks": [
        "1.7"
      ]
    },
    {
      "id": 7,
      "tasks": [
        "1.8"
      ]
    },
    {
      "id": 8,
      "tasks": [
        "1.9"
      ]
    },
    {
      "id": 9,
      "tasks": [
        "1.10"
      ]
    },
    {
      "id": 10,
      "tasks": [
        "1.11"
      ]
    },
    {
      "id": 11,
      "tasks": [
        "1.12"
      ]
    },
    {
      "id": 12,
      "tasks": [
        "1.13"
      ]
    },
    {
      "id": 13,
      "tasks": [
        "1.14"
      ]
    },
    {
      "id": 14,
      "tasks": [
        "1.15"
      ]
    },
    {
      "id": 15,
      "tasks": [
        "2.1"
      ]
    },
    {
      "id": 16,
      "tasks": [
        "2.2"
      ]
    },
    {
      "id": 17,
      "tasks": [
        "2.3"
      ]
    },
    {
      "id": 18,
      "tasks": [
        "3.1"
      ]
    },
    {
      "id": 19,
      "tasks": [
        "3.2"
      ]
    },
    {
      "id": 20,
      "tasks": [
        "3.3"
      ]
    },
    {
      "id": 21,
      "tasks": [
        "4.1"
      ]
    },
    {
      "id": 22,
      "tasks": [
        "4.2"
      ]
    },
    {
      "id": 23,
      "tasks": [
        "4.3"
      ]
    },
    {
      "id": 24,
      "tasks": [
        "5.1"
      ]
    },
    {
      "id": 25,
      "tasks": [
        "5.2"
      ]
    },
    {
      "id": 26,
      "tasks": [
        "5.3"
      ]
    },
    {
      "id": 27,
      "tasks": [
        "6.1"
      ]
    },
    {
      "id": 28,
      "tasks": [
        "6.2"
      ]
    },
    {
      "id": 29,
      "tasks": [
        "6.3"
      ]
    },
    {
      "id": 30,
      "tasks": [
        "7.1"
      ]
    },
    {
      "id": 31,
      "tasks": [
        "7.2"
      ]
    },
    {
      "id": 32,
      "tasks": [
        "7.3"
      ]
    },
    {
      "id": 33,
      "tasks": [
        "8.1"
      ]
    },
    {
      "id": 34,
      "tasks": [
        "8.2"
      ]
    },
    {
      "id": 35,
      "tasks": [
        "8.3"
      ]
    },
    {
      "id": 36,
      "tasks": [
        "9.1"
      ]
    },
    {
      "id": 37,
      "tasks": [
        "9.2"
      ]
    },
    {
      "id": 38,
      "tasks": [
        "9.3"
      ]
    },
    {
      "id": 39,
      "tasks": [
        "10.1"
      ]
    },
    {
      "id": 40,
      "tasks": [
        "10.2"
      ]
    },
    {
      "id": 41,
      "tasks": [
        "10.3"
      ]
    },
    {
      "id": 42,
      "tasks": [
        "11.1"
      ]
    },
    {
      "id": 43,
      "tasks": [
        "11.2"
      ]
    },
    {
      "id": 44,
      "tasks": [
        "11.3"
      ]
    },
    {
      "id": 45,
      "tasks": [
        "12.1"
      ]
    },
    {
      "id": 46,
      "tasks": [
        "12.2"
      ]
    },
    {
      "id": 47,
      "tasks": [
        "12.3"
      ]
    },
    {
      "id": 48,
      "tasks": [
        "13.1"
      ]
    },
    {
      "id": 49,
      "tasks": [
        "13.2"
      ]
    }
  ]
}
```
