# Requirements Document

## Introduction

Dwino AI offers two looks: the Standard_Style and the Spooky_Style. The Spooky_Style is a gothic, Halloween-playful interface. The mood comes from the interface itself: gothic text, cut and torn shapes, drawn icons and animation. Pictures are not used as decoration; everything is drawn in code.

The user chooses the look during onboarding and can change it in Settings. The Ui_Style is stored on the device (so that it applies from the first frame and on screens shown before sign-in) and on the user's account (so that it follows the user to another device or to a shared device). The brightness choice (Light, Dark, System) is stored on the device only. Students include minors, so the mood is playful, never gory or frightening.

The home page, the navigation, the onboarding choice and the Settings choice are implemented and committed (commit 252186b), and the user approved the home page. Requirements 1 to 6 describe that delivered behaviour, EXCEPT the following parts, which are new work and are not yet delivered:

- the account copy and the sync of the Ui_Style (Requirements 1 and 2),
- the theme switcher with two sections, Look and Brightness, with the Brightness section disabled in the Spooky_Style, in Settings and in the theme switcher overlay (Requirement 3),
- the Plain_Font for Long_Text, body text and list row subtitles (Requirement 4). The current implementation uses the Gothic_Font for body roles and for list row subtitles and must be changed.

Requirements 7 to 9 are new: animated drawn navigation icons and scenery, smaller decorations on compact windows, and the roll-out to the rest of the app. Requirements 10 to 15 are cross-cutting constraints that apply to all spooky work.

Work on Requirement 7 exists in `app/lib/core/design/spooky/spooky_nav.dart` (`SpookyNavGlyph`, `SpookyPanelScenery`). It is not yet wired into `app_scaffold.dart` or `workspace_shell.dart`, not visually reviewed and not committed.

## Glossary

- **App**: The Dwino AI Flutter application for Android, iOS, macOS and web.
- **Ui_Style**: The look of the App, either Standard_Style or Spooky_Style (`UiStyle`). Wire values: `standard` and `spooky`.
- **Standard_Style**: The existing look, with the Light, Dark and System brightness choice.
- **Spooky_Style**: The gothic look. Its palette is always dark (`DwinoColors.spooky`) and its display, headline, title and label text uses the Gothic_Font.
- **Brightness_Choice**: The Light, Dark or System choice (`ThemeSetting`). It is stored on the device only.
- **Style_Choice**: The preference that stores the Ui_Style. It has a Local_Copy and an Account_Copy.
- **Local_Copy**: The Ui_Style stored on the device in SharedPreferences under the key `uiStyle`, not scoped to a user.
- **Account_Copy**: The Ui_Style stored as the optional field `uiStyle` of the user profile document `users/{uid}` in Firestore.
- **Profile**: The user profile document `users/{uid}` (`UserProfile`).
- **Onboarding_Draft**: The in-memory state of the onboarding preferences before the Profile exists.
- **Theme_Switcher**: The control that lets the user change the Ui_Style and the Brightness_Choice. It appears in Settings and in the Theme_Switcher_Overlay.
- **Theme_Switcher_Overlay**: The menu that opens from the theme button in the footer of the Navigation_Panel (`NavigationThemeButton`). It shows the Look and Brightness sections.
- **Gothic_Font**: The Grenze Gotisch font, shipped in `app/assets/fonts/GrenzeGotisch.ttf` with its SIL OFL licence file.
- **Plain_Font**: The GoogleSansFlex font face that the Standard_Style uses.
- **Long_Text**: Text whose length is not fixed by the design: tutor replies and transcripts, summaries, translations, quiz questions, answer options and explanations, game text, notes, user-entered text in text fields, error and help descriptions, dialog body text, and the subtitle line of list rows (for example the last-update line of a session list row).
- **Drawn_Decoration**: Any spooky visual made with a `CustomPainter`, a shape border, a font or an icon. Raster or vector image assets are not Drawn_Decorations.
- **Reduced_Motion**: The platform or user setting that asks for fewer animations (`DwinoMotion.reduced`).
- **Static_Pose**: The fixed frame a Drawn_Decoration shows while Reduced_Motion is on.
- **Compact_Window**: A window in the compact window size class (width up to 600).
- **Navigation_Panel**: The side panel shown on medium and larger windows.
- **Bottom_Bar**: The navigation bar shown on a Compact_Window.
- **Nav_Glyph**: The animated drawn icon of a navigation destination (`SpookyNavGlyph`).
- **Panel_Scenery**: The drawn graveyard scene in the lower part of the Navigation_Panel (`SpookyPanelScenery`).
- **Backdrop**: The drifting fog, embers, cobweb and vignette behind a page body (`SpookyBackdrop`).
- **Tool_Creature**: A companion tool chip shaped as a ghost, coffin, pumpkin or bat (`SpookyToolChip`).
- **Page**: One stage of the roll-out listed in Requirement 9: a screen, a group of screens, or a group of shared components.
- **Page_Checkpoint**: The point after a Page is spooky-styled where the user reviews it and approves or requests changes.
- **Whiteboard_Surface**: The drawing area of the Tutor session, including board paper, strokes and the ink colours the student chooses.
- **Live_Status_Area**: The part of the Tutor session screen that shows the live voice state (listening, speaking, thinking, microphone activity).
- **Tutor_Chrome**: The Tutor session elements around the Whiteboard_Surface and the Live_Status_Area: toolbar, controls, history, upload sheet and the container of the status pill.
- **Live_Session**: A Tutor session screen while voice interaction is active.
- **Spooky_Widgets**: The widgets and painters in `app/lib/core/design/spooky/`.
- **Translation_Files**: The slang source `app/lib/i18n/en.i18n.json` and the generated code under `app/lib/generated/`.
- **App_Logger**: The application logger and error conventions in `app/lib/core/utils` (`AppLog`, `AppError`).

## Requirements

### Requirement 1: Style choice

**User Story:** As a user, I want to pick the Standard or Spooky look, so that the App matches my taste.

#### Acceptance Criteria

1. THE App SHALL offer exactly two Ui_Style values, Standard_Style and Spooky_Style.
2. WHEN the onboarding preferences step is shown, THE App SHALL present exactly one option card for each Ui_Style, two cards in total, and SHALL mark the card of the currently active Ui_Style as selected.
3. WHEN the user selects an onboarding option card or a Look option of the Theme_Switcher, THE App SHALL apply the selected Ui_Style to every screen of the App within 300 ms, without requiring an App restart or navigation, and without waiting for any storage write to finish.
4. THE Look section of the Theme_Switcher SHALL offer exactly one option per Ui_Style and SHALL mark the option of the currently active Ui_Style as selected.
5. WHEN the user selects a Ui_Style, THE App SHALL save the Style_Choice as specified in Requirement 2.
6. IF no Style_Choice has been stored, THEN THE App SHALL use the Standard_Style.
7. IF the Local_Copy cannot be read or is not one of the two Ui_Style wire values, THEN THE App SHALL use the Standard_Style and SHALL remain usable without showing an error to the user.

### Requirement 2: Style persistence and account sync

**User Story:** As a user, I want my look remembered on this device and on my account, so that the App starts the way I left it, also on another device.

#### Acceptance Criteria

1. WHEN the user changes the Ui_Style, THE Style_Choice SHALL store the Ui_Style wire value in the Local_Copy under the key `uiStyle`, replacing any previous value, before the next App start.
2. THE Local_Copy SHALL use the single key `uiStyle` for the whole device, with no user identifier in the key, and SHALL remain unchanged by sign-out.
3. WHEN the App starts, THE App SHALL read the Local_Copy and apply it before the first frame is rendered, so that no frame is drawn in a different Ui_Style, including on the loading, sign-in and email verification screens shown before the account is known.
4. IF the Local_Copy is missing, empty or not a known wire value, THEN THE Style_Choice SHALL apply the Standard_Style for the current session and leave the stored value unchanged until the user next changes the Ui_Style.
5. IF the device preferences cannot be read at App start, THEN THE Style_Choice SHALL apply the Standard_Style and let the App start without showing an error to the user.
6. THE Profile SHALL accept an optional field `uiStyle` whose only allowed values are the strings `standard` and `spooky`, and SHALL treat the field as absent for existing users, without a schema version change.
7. THE `UserProfile` model, the `ProfileRepository` interface and its Firestore implementation SHALL read and write the field `uiStyle`.
8. THE `profileKeys()` and `profileTypesOk()` functions in `firestore.rules` SHALL allow the field `uiStyle` with exactly the values `standard` and `spooky`, and SHALL reject on create and on update any other string value and any value that is not a string.
9. THE Firestore rules SHALL allow only the owner of a Profile to write its `uiStyle` field.
10. THE Style_Choice SHALL NOT write the Brightness_Choice to Firestore or to any other remote store.
11. WHILE a user is signed in, THE App SHALL determine the Ui_Style from the Profile of that user and SHALL NOT determine it from the Local_Copy. WHEN a user signs in and the Profile has a `uiStyle`, THE App SHALL apply the Profile value within 300 ms after the Profile is loaded and SHALL replace the Local_Copy with that value, so that a different user signing in on the same device gets their own look.
12. WHEN a user is signed in and the Profile has no valid `uiStyle` (the field is absent, empty, or holds a value that is not a known wire value) or the Profile document does not exist yet (the user is in onboarding), THE App SHALL treat the Ui_Style of the account as Standard_Style, SHALL apply the Standard_Style within 300 ms after the sign-in and Profile state is known, SHALL replace the Local_Copy with `standard`, SHALL NOT write to the Profile, and SHALL NOT show an error to the user.
13. WHILE no user is signed in, THE App SHALL apply the Local_Copy.
14. WHILE onboarding is in progress and the Profile does not exist, THE App SHALL keep the selected Ui_Style in the Onboarding_Draft, SHALL start the Onboarding_Draft at the Standard_Style and SHALL NOT initialise it from the Local_Copy, SHALL preselect the Standard_Style option card on the onboarding preferences step, and SHALL write the Onboarding_Draft value, whichever Ui_Style the user selected, to the Profile together with the Profile when onboarding completes.
15. WHEN onboarding has completed, THE Profile SHALL be the Account_Copy for that user.
16. WHEN the user changes the Ui_Style while signed in with a Profile, THE Style_Choice SHALL update both the Local_Copy and the Account_Copy.
17. THE App SHALL NOT wait for the Firestore write of the Account_Copy to be acknowledged by the server before it responds to the user, because Firestore writes made offline are queued and their futures complete only after server acknowledgement.
18. IF the Firestore write of the Account_Copy is queued while the device is offline, THEN THE App SHALL NOT treat it as a failure and SHALL NOT show an error to the user.
19. IF saving the Style_Choice fails, because the Local_Copy write throws or because the Firestore write is rejected (for example with permission-denied), THEN THE App SHALL keep the selected Ui_Style applied for the current session, SHALL log the failure with the App_Logger, and SHALL show an error toast stating that the look was changed but the choice could not be saved.
20. THE error toast text of criterion 19 SHALL describe the failure to save or persist the choice, and SHALL NOT state that the look could not be changed or switched, because the switch itself succeeded.
21. THE error toast text SHALL come from the Translation_Files under a new key in the `uiStyle` group.

### Requirement 3: Theme switcher, theme and palette

**User Story:** As a user, I want one place to choose the look and the brightness, and a dark gothic palette in the Spooky_Style, so that the mood is consistent and the controls are clear.

#### Acceptance Criteria

1. THE Theme_Switcher SHALL show two sections, "Look" (Standard, Spooky) and "Brightness" (Light, Dark, System).
2. THE Settings screen and the theme switcher overlay (`NavigationThemeButton`) SHALL each show the Theme_Switcher with both sections, Look and Brightness, and the Settings screen SHALL show them in place of the separate "Theme" card and "Look" card.
3. WHILE the Spooky_Style is selected, THE Theme_Switcher SHALL show the Brightness section with all its options visible, not selectable and exposed with disabled semantics, in Settings and in the theme switcher overlay.
4. WHILE the Spooky_Style is selected, THE Theme_Switcher SHALL show a short note that the Spooky_Style is always dark, and SHALL show the stored Brightness_Choice as it is, without changing it.
5. WHILE the Spooky_Style is selected, THE App SHALL render with the dark theme mode regardless of the stored Brightness_Choice.
6. WHILE the Standard_Style is selected, THE Theme_Switcher SHALL enable all options of the Brightness section and THE App SHALL apply the Brightness_Choice.
7. WHEN the user switches from the Spooky_Style to the Standard_Style, THE App SHALL enable the Brightness options and apply the stored Brightness_Choice without requiring an App restart.
8. WHILE the Spooky_Style is selected, THE App SHALL use the palette `DwinoColors.spooky` with an ink-violet night surface, bone-coloured text and pumpkin-ember accents.
9. WHILE the Spooky_Style is selected, THE App SHALL render body text on the night surface with a contrast ratio of at least 4.5:1 and large text and interactive component boundaries with a contrast ratio of at least 3:1.
10. WHILE the Spooky_Style is selected, THE App SHALL return the Spooky_Style from `DwinoTokens.style` and `true` from `context.isSpooky`.
11. WHILE the Standard_Style is selected, THE App SHALL return the Standard_Style from `DwinoTokens.style` and `false` from `context.isSpooky`.
12. WHILE the Spooky_Style is selected, THE App SHALL render buttons with bevelled shapes and the navigation bar with the spooky navigation bar theme.
13. WHILE the Standard_Style is selected, THE App SHALL render every screen and shared component pixel-identical to its rendering before the Spooky_Style was added, except the Theme_Switcher surfaces named in criterion 2, as verified by the existing golden tests passing without golden updates for all other surfaces.

### Requirement 4: Gothic typography and plain long text

**User Story:** As a user of the Spooky_Style, I want gothic lettering on headings and controls and plain, readable text for long passages, so that the mood does not cost me readability.

#### Acceptance Criteria

1. WHILE the Spooky_Style is selected, THE App SHALL render text of the display, headline, title and label roles, navigation labels, buttons, section headings and the primary title line of list rows (for example the session title) with the Gothic_Font.
2. WHILE the Spooky_Style is selected, THE App SHALL render Long_Text and every text of the body roles, including list row subtitles, helper text, descriptions and dialog bodies, with the Plain_Font, also when that text is shown in a display, headline, title or label role.
3. WHILE the Spooky_Style is selected, THE App SHALL render text in the Plain_Font with the spooky palette colours and with a font size not smaller than the size of the same role in the Standard_Style.
4. WHILE the Spooky_Style is selected, THE App SHALL set the font size of every Gothic_Font text role at least 2 logical pixels larger than, and at most 8 logical pixels larger than, the size of the same role in the Standard_Style.
5. WHILE the Spooky_Style is selected, THE App SHALL set the font weight of every Gothic_Font text role at least one weight step heavier than the weight of the same role in the Standard_Style, where the weight steps are 100 to 900 in increments of 100, up to a maximum of 900.
6. THE App SHALL include the SIL OFL licence file of the Gothic_Font in the same asset directory as the Gothic_Font file.
7. WHILE the Spooky_Style is selected and the system text scale is set to the largest value the platform allows, up to a maximum of 3.0, THE App SHALL display every text element on the home, auth, settings and Tutor session screens without clipped text, without text overflowing its container, and without overlapping other text.
8. IF the Gothic_Font fails to load, THEN THE App SHALL render the Gothic_Font text with the Plain_Font, keep the Spooky_Style selected, and apply the sizes and weights from criteria 4 and 5.
9. IF a character is not covered by the Gothic_Font, THEN THE App SHALL render that character with the Plain_Font and show no missing-glyph placeholder.

### Requirement 5: Spooky shapes and widgets

**User Story:** As a user of the Spooky_Style, I want drawn shapes and animated widgets, so that the interface looks haunted without images.

#### Acceptance Criteria

1. THE Spooky_Widgets SHALL draw all decoration with code and SHALL NOT load any image asset (raster or vector file) for decoration.
2. THE `JaggedBorder` SHALL draw a torn card outline whose cut corner, tooth size and tooth positions are derived deterministically from an integer index, so that the same index always produces the same outline and different indices in the range 0 to 7 produce at least two distinct outlines.
3. THE `ThornBorder` SHALL draw the outline of the New session button.
4. THE `SilhouetteBorder` SHALL draw the outlines of a ghost, a coffin, a pumpkin and a bat, one outline per selectable shape.
5. THE `SpookyHeading` SHALL draw a section heading with an ember glow whose intensity changes continuously over time, and exactly three claw scratches.
6. THE `SpookyEdgeFrame` SHALL draw a panel fill with a torn edge on exactly one side, and SHALL draw the other three sides straight.
7. WHILE a navigation item is the current navigation item, THE `SpookyFlame` SHALL draw a swaying flame on that item, and SHALL NOT draw a flame on any other navigation item.
8. THE `SpookyEmptyState` SHALL draw an icon inside a ring of ticks that completes one full turn in a period between 20 and 60 seconds.
9. WHEN a Spooky_Widget that responds to hover or focus receives pointer hover or keyboard focus, THE Spooky_Widget SHALL show a lit state that differs from its resting state in at least one drawn property, and SHALL return to the resting state within 300 ms after hover or focus ends.
10. WHILE Reduced_Motion is on, THE Spooky_Widgets SHALL show their animated decoration (ember glow, flame sway, ring turn) as a Static_Pose, and SHALL keep the drawn shapes and the lit state visible.
11. IF a Spooky_Widget is laid out with zero width or zero height, THEN THE Spooky_Widget SHALL draw nothing and SHALL NOT throw an error.

### Requirement 6: Spooky home page and navigation

**User Story:** As a user of the Spooky_Style, I want the home page and navigation to look haunted, so that I see the style from the first screen.

#### Acceptance Criteria

1. WHILE the Spooky_Style is selected, THE Navigation_Panel SHALL draw a torn right edge along its full height, with an irregular outline that differs from the straight edge of the Standard_Style.
2. WHILE the Spooky_Style is selected, THE Bottom_Bar SHALL draw a torn top edge along its full width, with an irregular outline that differs from the straight edge of the Standard_Style.
3. WHILE the Spooky_Style is selected, THE navigation SHALL show exactly one destination, the current one, as a torn slab with a flame and a glowing icon, and SHALL show every other destination without the slab, the flame and the glow.
4. WHEN the current destination changes while the Spooky_Style is selected, THE navigation SHALL move the slab, the flame and the glow to the new destination, so that no more than one destination shows them at any time.
5. WHILE the Spooky_Style is selected, THE home page SHALL draw the Backdrop across the full width and height of the page body, including areas outside the centred content, at every window width the App supports.
6. WHILE the Spooky_Style is selected, THE home page SHALL show every companion tool (Summarize, Translate, Quiz, True/False game) as a Tool_Creature, and all Tool_Creatures SHALL have the same height, so that their labels sit on the same vertical position (difference of 0 logical pixels) regardless of label length or text scale.
7. WHILE the Spooky_Style is selected, THE home page SHALL show each session as a `SpookyCard` row, the New session action as a `SpookyFab`, and the empty state as a `SpookyEmptyState`.
8. WHILE the Spooky_Style is selected and the student has no sessions, THE home page SHALL show the `SpookyEmptyState` and SHALL NOT show any `SpookyCard` session row.
9. WHILE the Spooky_Style is selected, THE ghost Tool_Creature SHALL draw eyes that wander between positions and blink, and SHALL draw eyes that look straight ahead and do not wander or blink while the ghost Tool_Creature is hovered or focused.
10. WHEN the ghost Tool_Creature stops being hovered and stops being focused, THE ghost Tool_Creature SHALL resume the wandering and blinking of its eyes.
11. WHERE the platform requests reduced motion, THE ghost Tool_Creature SHALL draw its eyes looking straight ahead without wandering or blinking.

### Requirement 7: Drawn navigation icons and panel scenery

**User Story:** As a user of the Spooky_Style on a large screen, I want the empty part of the side panel filled and every destination to have its own living icon, so that the navigation feels finished.

#### Acceptance Criteria

1. WHILE the Spooky_Style is selected, THE navigation SHALL show exactly one Nav_Glyph for each of the 4 destinations: a haunted house with a flickering window for Home, an eye that looks around and blinks for Search, a swaying flame for Credits, and a potion flask with rising bubbles for Settings.
2. WHILE the Spooky_Style is selected, THE Nav_Glyph SHALL render in both the Navigation_Panel and the Bottom_Bar, and SHALL take its colour and size from the surrounding icon theme, so that changing the icon theme colour or size changes the Nav_Glyph colour or size with no other input.
3. WHILE a destination is the current destination, THE Nav_Glyph of that destination SHALL show an active state with an ember fill and a glow, and THE Nav_Glyph of every other destination SHALL show no ember fill and no glow.
4. WHILE the Spooky_Style is selected and the Navigation_Panel is expanded, THE Navigation_Panel SHALL draw the Panel_Scenery in the space under the navigation items, containing a dead tree, a swinging lantern, tombstones, drifting mist and rising embers.
5. WHILE the Panel_Scenery is drawn, THE Panel_Scenery SHALL scale to the available height and width, and SHALL stay within the bounds of the space under the navigation items.
6. IF the available height under the navigation items is below 90 logical pixels, THEN THE Navigation_Panel SHALL draw no Panel_Scenery and SHALL leave the navigation items unchanged in position and size.
7. THE Panel_Scenery SHALL NOT intercept pointer events, so that a tap or click on the Panel_Scenery area reaches the widget beneath it, and SHALL NOT be exposed to semantics, so that it adds 0 nodes to the semantics tree.
8. WHILE the Spooky_Style is selected and the Navigation_Panel is folded, THE Navigation_Panel SHALL draw the reduced Panel_Scenery when the folded width and the available height under the navigation items both fit it, and SHALL draw nothing otherwise.
9. WHILE the Standard_Style is selected, THE navigation SHALL show the standard icons and SHALL draw no Panel_Scenery.
10. WHILE Reduced_Motion is on, THE Nav_Glyph and THE Panel_Scenery SHALL show a Static_Pose with no running animation.
11. THE Nav_Glyph and THE Panel_Scenery SHALL be wired into `app_scaffold.dart` and `workspace_shell.dart`, visually reviewed by the user at a Page_Checkpoint and committed separately.

### Requirement 8: Compact-window sizing

**User Story:** As a user on a phone, I want smaller decorations, so that they do not crowd the content.

#### Acceptance Criteria

1. WHILE the Spooky_Style is selected and the window is a Compact_Window, THE Backdrop SHALL draw the cobweb at a smaller size than it draws the cobweb on a window that is not a Compact_Window.
2. WHILE the Spooky_Style is selected and the window is a Compact_Window, THE home page SHALL draw each Tool_Creature at a smaller size than it draws that Tool_Creature on a window that is not a Compact_Window.
3. WHILE the window is a Compact_Window, THE Tool_Creatures SHALL all have the same height, so that the tops of their labels sit at the same vertical position within one row.
4. WHILE the window is a Compact_Window, THE Tool_Creatures SHALL each have a touch target of at least 48 logical pixels in width and at least 48 logical pixels in height.
5. IF the reduced size of a Tool_Creature would make its touch target smaller than 48 logical pixels in either dimension, THEN THE home page SHALL keep the visible drawing at the reduced size and extend the touch target to 48 logical pixels in that dimension.
6. WHEN the window changes between a Compact_Window and a window that is not a Compact_Window, THE Backdrop and THE home page SHALL apply the matching cobweb and Tool_Creature sizes in the next rendered frame, without requiring the user to leave the page.

### Requirement 9: Roll-out to the whole App

**User Story:** As a user of the Spooky_Style, I want every screen of the App to be spooky, so that the look is not broken when I leave the home page.

#### Acceptance Criteria

1. WHILE the Spooky_Style is selected, THE App SHALL apply the Spooky_Style to each of the following Pages, which the developer converts in this order (the home page is already delivered and is not a Page):
   1. Navigation: the drawn Nav_Glyphs and the Panel_Scenery wired into the navigation, and the compact-window sizing of the cobweb and the Tool_Creatures.
   2. Shared components used by all pages: empty, error, loading and skeleton states, dialogs, bottom sheets, menus, toasts and snackbars, and banners (browser warning, semantic fallback, update).
   3. Loading and system pages: loading, blocking pages (update required, maintenance, unsupported browser), no-access and not-found.
   4. Sign-in and email verification.
   5. Onboarding, all three steps.
   6. Search.
   7. Credits, including the credit request dialog and the status.
   8. Settings, all sections (account, privacy, inference, memory, model settings and the embedding model card).
   9. Companion tool pages (Summarize, Translate, Quiz, True/False game).
   10. The account-deleting page.
   11. The Tutor session, Tutor_Chrome only.
2. THE developer SHALL convert the Pages in the order of criterion 1, so that the shared components of Page 2 are available to every later Page.
3. WHEN the user asks at a Page_Checkpoint to change the order of the remaining Pages, THE developer SHALL convert the remaining Pages in the order the user gives.
4. WHILE the Spooky_Style is selected, THE App SHALL render every Page, dialog, bottom sheet, menu, toast, snackbar, banner, empty state, error state, loading state and skeleton using only the Spooky_Style, with no element of the Standard_Style visible on the same screen, except the Whiteboard_Surface and the Live_Status_Area (criterion 5) and except text in the Plain_Font that Requirement 4 assigns to Long_Text and body roles, which uses the spooky palette colours and is not an element of the Standard_Style.
5. WHILE the Spooky_Style is selected, THE Tutor session SHALL apply the Spooky_Style to the Tutor_Chrome only, and SHALL keep the Whiteboard_Surface unchanged in colours, paper, ink colours, strokes and rendering, and SHALL keep the Live_Status_Area unchanged, with no spooky animation on either.
6. THE developer SHALL convert exactly one Page at a time, and SHALL NOT start work on the next Page until the current Page has been approved and committed.
7. WHEN a Page has been converted, THE developer SHALL stop at a Page_Checkpoint and ask the user to review the Page before starting the next Page.
8. WHEN the user approves a Page at its Page_Checkpoint, THE developer SHALL create exactly one git commit that contains only the files changed for that Page.
9. IF the user requests changes at a Page_Checkpoint, THEN THE developer SHALL apply the requested changes, return to the same Page_Checkpoint, and SHALL NOT create a git commit until the user approves the Page.
10. WHEN a git commit is created for a Page, THE developer SHALL stage files by explicit path and SHALL NOT stage files that were not changed for that Page, including generated files unrelated to the Page and `.env.*` files.
11. WHEN a shared widget in `app/lib/core/widgets/` is changed for the Spooky_Style, THE shared widget SHALL keep its Standard_Style rendering unchanged, so that existing golden tests for the Standard_Style pass without being updated, except the Theme_Switcher surfaces named in Requirement 3.2.

### Requirement 10: Accessibility

**User Story:** As a user with accessibility needs, I want the Spooky_Style to stay usable, so that the mood does not cost me readability or control.

#### Acceptance Criteria

1. WHILE Reduced_Motion is on, THE Spooky_Style SHALL stop every looping animation within 1 frame of Reduced_Motion turning on and show the Static_Pose of each Drawn_Decoration.
2. WHEN Reduced_Motion changes from on to off, THE Spooky_Style SHALL resume looping animations without requiring the user to restart the App or reopen the screen.
3. THE Spooky_Style SHALL keep a contrast ratio of at least 4.5:1 for every text pair listed in `DwinoColors.textPairs` of the spooky palette.
4. THE contrast test in `app/test/core/design/contrast_test.dart` SHALL include the spooky palette and SHALL fail if any pair in `DwinoColors.textPairs` of the spooky palette is below 4.5:1.
5. THE Spooky_Style SHALL keep a touch target of at least 48 by 48 logical pixels for every interactive element.
6. THE Spooky_Style SHALL keep every semantic label, focus state and hover state that the Standard_Style has for the same element.
7. THE Spooky_Style SHALL exclude every purely decorative Spooky_Widget from the semantics tree.
8. THE Spooky_Style SHALL keep a contrast ratio of at least 3:1 against the adjacent surface for the border and icon of every interactive element for which the Standard_Style requires that ratio.
9. THE disabled Brightness options of Requirement 3.3 SHALL be exposed with disabled semantics and SHALL remain readable, with the contrast ratio of the stored choice shown as selected not below 3:1 against the adjacent surface.

### Requirement 11: Safety for minors and photosensitivity

**User Story:** As a parent or teacher, I want the Spooky_Style to be safe for children, so that students are not frightened or harmed.

#### Acceptance Criteria

1. THE Spooky_Style SHALL use playful gothic motifs and SHALL NOT depict gore, blood, realistic violence or realistic horror, where "realistic" means photographic or photo-like imagery of injury, death or threat to people or animals.
2. THE Spooky_Style SHALL NOT change more than 25 percent of the window area in a single frame transition, and SHALL NOT animate any element at a speed above 1 window width per second.
3. THE Spooky_Style SHALL NOT flash any area larger than 25 percent of the window, and SHALL NOT flash any area at a rate above 3 flashes per second, where a flash is a pair of opposing changes in relative luminance of 10 percent or more of full brightness.
4. THE Spooky_Style SHALL NOT play sound.
5. THE Spooky_Style flicker animations SHALL vary brightness continuously, with no single-frame step above 10 percent of full brightness, and SHALL keep brightness at or above 30 percent of full brightness at all times.
6. WHILE Reduced_Motion is on, THE Spooky_Style SHALL display every animated element in a steady, fixed pose at a single fixed brightness of at least 70 percent of the full brightness of that element, with no flicker.
7. IF the Spooky_Style cannot determine the Reduced_Motion setting, THEN THE Spooky_Style SHALL display all animated elements as static, in the pose and brightness of criterion 6.

### Requirement 12: Performance

**User Story:** As a user on a modest device, I want the Spooky_Style to run smoothly, so that animation does not slow the App.

#### Acceptance Criteria

1. WHERE an animated Spooky_Widget covers an area larger than a single icon (larger than 48 by 48 logical pixels), THE Spooky_Widget SHALL isolate its painting with a `RepaintBoundary`.
2. THE Spooky_Widgets SHALL use exactly one animation controller per painter.
3. WHEN a Spooky_Widget is removed from the widget tree, THE Spooky_Widget SHALL dispose its animation controllers so that zero controllers owned by that widget remain active.
4. WHEN an animation controller emits a frame, THE painters SHALL repaint through the animation listenable and THE Spooky_Widgets SHALL NOT rebuild the widget tree for that frame.
5. THE Spooky_Style SHALL NOT run Drawn_Decoration animation on the Whiteboard_Surface.
6. WHILE a Live_Session is active, THE Spooky_Style SHALL NOT run Drawn_Decoration animation in the Live_Status_Area, and SHALL NOT run animation in the Tutor_Chrome that lowers the Live_Session frame rate below its frame rate with the Spooky_Style animation disabled, or that adds more than 50 ms to the delay between the end of the student's speech and the start of the tutor's voice reply.
7. IF the device reports that animations are disabled or reduced (reduced-motion or disabled-animations setting), THEN THE Spooky_Style SHALL render Spooky_Widgets in their static state with no running animation controllers.
8. WHILE the App is in the background or the screen showing a Spooky_Widget is not visible, THE Spooky_Widgets SHALL NOT tick their animation controllers.

### Requirement 13: Code structure and conventions

**User Story:** As a maintainer, I want the spooky code to follow the project conventions, so that it stays easy to maintain.

#### Acceptance Criteria

1. THE App SHALL keep all drawing code of the Spooky_Style (custom painters, canvas drawing and decorative shapes) in `app/lib/core/design/spooky/`, and no file outside that folder SHALL contain Spooky_Style drawing code.
2. THE features SHALL read every colour through `context.colors` and `context.tokens` and contain no colour literals, SHALL take spacing and radii from the design token scales (`DwinoSpacing`, `DwinoRadius`), and SHALL leave every shape and decoration dimension that belongs to a Spooky_Widget inside `app/lib/core/design/spooky/`.
3. WHERE the Spooky_Style is available, THE features SHALL gate every Spooky_Style behaviour (visuals, animation and Spooky_Style-only content) with `context.isSpooky`, so that WHILE `context.isSpooky` is false, no Spooky_Style behaviour is rendered or run.
4. THE features SHALL NOT import files from the internals of another feature folder under `app/lib/features/`. Code shared by two or more features SHALL live in `app/lib/core/`.
5. THE widgets SHALL only render state received from providers or controllers, and no widget SHALL read from or write to a repository, Firestore or a network service directly.
6. THE developer SHALL NOT hand-edit any file in `app/lib/generated/`.
7. WHEN annotated code, environment files or translation source files change, THE developer SHALL regenerate the generated code with `build_runner` and commit the result, so that `git diff --exit-code -- lib/generated` reports no difference in CI.
8. IF `git diff --exit-code -- lib/generated` reports a difference in CI after code generation, THEN THE CI SHALL fail the build and report the stale generated files.
9. WHEN `firestore.rules` changes for the field `uiStyle`, THE developer SHALL add matching tests in `tests/firestore-rules` in the same change.

### Requirement 14: Translations

**User Story:** As a maintainer, I want all new text to be translatable, so that language parity checks keep passing.

#### Acceptance Criteria

1. THE App SHALL read every user-facing string of the Spooky_Style, including the always-dark note of Requirement 3.4 and the error toast of Requirement 2.19, from the Translation_Files, with zero user-facing string literals for the Spooky_Style in widget or controller code.
2. WHEN a user-facing string is added, THE developer SHALL add it to `app/lib/i18n/en.i18n.json` and to every other language file in `app/lib/i18n/` in the same change, using the same key path in each file.
3. WHEN a user-facing string is added or changed in a Translation_File, THE developer SHALL regenerate the generated translation code before committing, so that `git diff --exit-code -- lib/generated` reports no differences.
4. WHEN `dart run tool/check_translations.dart` is run from `app/`, THE translation check SHALL exit with code 0 if every language file has a key set identical to `en.i18n.json`.
5. IF any language file has a key missing from or extra to the key set of `en.i18n.json`, THEN THE translation check SHALL exit with a non-zero code and print each offending language and key.

### Requirement 15: Tests

**User Story:** As a maintainer, I want automated checks for the Spooky_Style, so that regressions are caught.

#### Acceptance Criteria

1. THE test suite SHALL contain, for each Spooky_Widget, one smoke test in normal mode and one smoke test in Reduced_Motion mode. Each smoke test SHALL pump the widget, SHALL assert that no exception is thrown, and SHALL NOT compare golden images.
2. THE test suite SHALL contain a test that saves each Ui_Style value to the Local_Copy, reads it back under the key `uiStyle`, and asserts the value read equals the value saved.
3. THE test suite SHALL contain a test that saves a Style_Choice, performs sign-out, and asserts the Local_Copy equals the value saved before sign-out.
4. THE test suite SHALL contain a test that runs the contrast check on every foreground and background color pair of the spooky palette that is used for text or controls, and asserts that each pair meets the minimum ratio the contrast check defines.
5. THE test suite SHALL contain, for each converted Page that has an existing test, a test that renders the Page with the Standard_Style selected and asserts that the existing test's assertions still pass without modification.
6. THE existing tests in `app/test/core/design`, `app/test/core/state` and `app/test/features` SHALL keep passing, with zero failing tests and zero tests removed or skipped to achieve this.
7. THE tests in `tests/firestore-rules` SHALL assert that the Profile accepts `uiStyle` values `standard` and `spooky` on create and update, rejects an unknown string value, rejects a value of the wrong type, and rejects a write of `uiStyle` by a user other than the owner, AND the malformed-data test table SHALL include the field `uiStyle`.
8. THE test suite SHALL contain tests for the sync rules of Requirement 2 that assert: the Profile value wins and replaces the Local_Copy on sign-in; a Profile without `uiStyle` (absent, empty or unknown value) applies the Standard_Style, resets the Local_Copy to `standard` and causes no Profile write; a signed-in user with no Profile document starts onboarding in the Standard_Style with the Standard_Style card preselected even if the Local_Copy was `spooky`, and the Local_Copy is reset to `standard` with no Profile write; user B signing in after user A on the same device gets the Ui_Style of user B's own Profile and never the Ui_Style of user A; the Onboarding_Draft value, including the Spooky_Style when the user selected it, is written with the Profile when onboarding completes; a change while signed in updates both copies; the Brightness_Choice is never written to Firestore.
9. THE test suite SHALL contain tests of the persist-failure path that assert, for a throwing Local_Copy write and for a Firestore write rejected with permission-denied: the selected Ui_Style stays applied, the failure is logged with the App_Logger, and an error toast with the persist wording of Requirement 2.20 is shown; AND a test that asserts an offline queued write shows no error.
10. THE test suite SHALL contain tests that assert, in Settings and in the theme switcher overlay, that the Brightness section is visible with all options disabled and a note shown in the Spooky_Style, and enabled again in the Standard_Style.
11. THE test suite SHALL contain tests that assert, in the Spooky_Style, that Long_Text and list row subtitles use the Plain_Font, and that headings, labels, buttons and list row titles use the Gothic_Font.
12. THE test suite SHALL contain a test that asserts, while Reduced_Motion is on, that every animated Spooky_Widget shows a fixed brightness of at least 70 percent of its full brightness.
13. WHEN a Page is converted, THE developer SHALL run `flutter analyze` and `flutter test` from `app/` before the Page_Checkpoint and SHALL confirm that `flutter analyze` reports zero issues and `flutter test` reports zero failures.
14. IF `flutter analyze` reports an issue or `flutter test` reports a failure for a converted Page, THEN THE developer SHALL fix it and re-run both commands before the Page_Checkpoint, and the Page_Checkpoint SHALL NOT be recorded until both pass.
15. THE CI SHALL pass `dart run tool/check_translations.dart`, and the rules tests in `tests/firestore-rules` and the query plan tests in `tests/query-plan` (`bun install`, then `npm test`) before a Page is committed.

## Decisions and Assumptions

These decisions are resolved and authoritative.

1. **Page order.** The developer decided the order, fixed in Requirement 9.1. The shared components come second so that later Pages inherit them. The user may change the order of the remaining Pages at any Page_Checkpoint (Requirement 9.3).
2. **Whiteboard and Live_Session.** Option (a): only the Tutor_Chrome is styled. The Whiteboard_Surface and the Live_Status_Area stay as they are and get no spooky animation (Requirements 9.5 and 12.6).
3. **Body font.** The Plain_Font is used for Long_Text and body roles (Requirement 4). The current implementation uses the Gothic_Font for body roles and list row subtitles, so Requirement 4 is new work for those roles.
4. **Folded Navigation_Panel.** The folded panel shows a reduced Panel_Scenery (Requirement 7.8).
5. **Brightness.** The Brightness_Choice stays on the device only. In the Spooky_Style the Brightness section is shown but disabled (Requirement 3).
6. **Languages.** Only the English language file exists today. Requirement 14.2 applies if other languages are added.
7. **Standard_Style guarantee.** Standard_Style users see no visual change, except that the Theme_Switcher gains the Look section in the theme switcher overlay and replaces the two cards in Settings (Requirements 3.2 and 3.13).
8. **Assumption: Settings layout.** The Settings screen replaces the separate "Theme" and "Look" cards with one Theme_Switcher that has the two sections.
9. **Profile is the source of truth for a signed-in user.** While a user is signed in, the Ui_Style comes from that user's Profile and never from the Local_Copy. An account without a valid `uiStyle`, or without a Profile document yet (onboarding), is Standard_Style, and the Local_Copy is reset to `standard`. The only screens that can show the last user's look are the ones shown before sign-in (loading, sign-in, email verification). The Onboarding_Draft starts at Standard_Style, and the Profile gets a `uiStyle` only when the user chooses a Ui_Style, which is written when onboarding completes.
