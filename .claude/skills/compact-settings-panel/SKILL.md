---
name: compact-settings-panel
description: Interface conventions for the settings panel on the right of the X1 Scan window (app/X1Scan/Panel, app/X1ScanCore/Sources/X1ScanCore/UI). Use whenever adding, changing or reviewing a control, row or section of that panel, so that it stays dense, aligned, translated, accessible and correct in light and dark mode.
---

# Compact settings panel

The panel on the right of the main window holds the scan and export
settings. It is a working tool used for hours: dense, quiet and aligned, with
every number readable and editable in one place. These rules apply to every
section of the panel. Since lot 1b the panel is, top to bottom: a tab bar
(Prepare: Original, Framing, Scan; Develop: Conversion since lot 3a,
Tones since lot 3b; Output: Output; the Scan tab became Prepare's last section on
2026-12-02), the tab's
sections, the Information area common to every tab (Histogram, Scan exposure),
and the Preview, Scan and Export buttons (Export since lot 2).

## Components (X1ScanCore, `Sources/X1ScanCore/UI/CompactPanel.swift`)

- `CompactSection(title, summary:, foldTexts:, isExpanded:) { … }`: a
  foldable section. `foldTexts` is `Strings.foldTexts` (VoiceOver "expanded" /
  "collapsed"); `isExpanded` is `model.panel.expansion(of: section)`;
  `summary` (from `Strings.panelSummary`) is shown next to the title while
  the section is folded.
- `CompactSection(…) { … } accessory: { … }`: buttons on the right of the
  title row, outside the fold button (Framing: Reset, always; Done while
  cropping). The summary of a folded section stops before them.
- The tab bar (`app/X1Scan/Panel/PanelTabBar.swift`): a native
  `NSSegmentedControl`, regular size (a tab bar, not a row), one segment per
  tab of `PanelTab.visible`, each with its tooltip and the tab's shortcut
  (⌥⌘1, ⌥⌘2…, from its place, as in the View menu: Prepare ⌥⌘1, Develop
  ⌥⌘2, Output ⌥⌘3 since 2026-12-02). A tab of a later lot is declared in `PanelTab` but
  stays out of `visible` until it has content: no empty tab, no inactive
  control. The tab shown is saved with the panel layout.
- `CompactDisclosureStyle(texts:isHeader:)`: the disclosure style of the
  panel (one button for chevron and title, content not indented).
  `CompactSection` uses it with the header trait, and gives its content the
  same style without it.
- `CompactSliderRow(value:format:texts:typingResetToken:afterSubmit:)`: a
  number on one row. `texts` comes from `Strings.sliderRow(label:unit:format:)`;
  for an `Int` setting, `value` is `Binding(rounding: $model.…)`.
  `typingResetToken` (optional): when it changes, a value typed and not
  confirmed is dropped (the Angle row passes `AppModel.framingRestores`:
  Reset, and Esc in crop mode). `afterSubmit` (optional): run after Return applied the
  value and the field let go of the keyboard (the Angle row gives the
  keyboard back to the image); a plain `.onSubmit` around the row cannot
  move the keyboard away, the field's focus state takes it back.
- `CompactRangeRow(range:geometry:keyStep:format:texts:…)` (lot 3b, step
  C): a range on one row, on a slider row's grid: label (`labelWidth`), a
  two-handle slider taking the remaining width, the range's width read
  only in the `fieldWidth` column (digits trailing, `.monospacedDigit()`,
  inset `fieldTextInset` like a field's digits), the unit in `unitWidth`.
  The slider's bounds are fixed for an image, so that nothing moves under
  the pointer; the ends stay inside them, at least `minimumWidth` apart,
  on the step (`CompactRangeGeometry`, in `Panel/`, tested). A press on
  the track takes the nearer handle (the lower one left of overlapping
  handles) and keeps where a handle was taken. A double-click on the
  label restores the default range; the label's tooltip says which; the
  same named action for VoiceOver. Each handle takes the keyboard focus
  (← →, its outline in the accent colour) and is an adjustable element
  with its name, its value and unit, and the width. The slider's tooltip
  gives both ends. Colours: track `.quaternary`, selected range
  `accentColor` (`secondary` disabled), handle opaque (window background
  under `controlColor`) with a `secondary` outline. Sizes in
  `CompactPanelMetrics` (`rangeThumbSize`, `rangeTrackHeight`); texts from
  `Strings` through `CompactRangeRow.Texts`.
- `CompactInfoRow(label, value:help:)`: a read-only value on one row.
- `CompactControlRow(label, help:) { … }`: a choice or an action on one row,
  the control across the whole control column.
- `CompactDetailRow { … }`: content in the control column without a label:
  what completes the row above (the name a template gives), a warning, an
  action button, the result of an action.
- `CompactPopUp(label, help:, selection:items:)` or `(…, sections:)`: a menu that
  fills the control column (a SwiftUI `Picker` keeps the width of its
  longest item on macOS and cannot be stretched). Sections are separated in
  the menu; titles come translated; `label` is read by VoiceOver.
- `CompactPanelMetrics`: the grid (label column, field and unit widths,
  column, row and group spacings, content inset, section insets). Use these
  constants; do not hard-code sizes.
- In `Panel/` (no interface, tested in `CompactPanelTests.swift`; extend the
  tests when they change):
  - `CompactValueFormat`: range, default, step, digits, formatting and
    parsing of a number;
  - `CompactFieldState`: the text of a numeric field; only typed text is
    applied;
  - `PanelController.expansion(of:)` (in `UI/`): the folded state of a
    section or sub-group, saved with the panel layout.

These views hold no setting and produce no interface text: the application
passes every string, already translated (see Text and languages).

## Type and spacing

- System font only. Rows in `.callout`; notes, warnings and secondary
  information in `.caption`; section titles in `.callout` semibold. No other
  sizes, no custom fonts.
  One exception, a table of measures (Information › Measures, lot 3c):
  seven numbers per row in `.caption` with monospaced digits, its columns
  measured on their widest text and narrower than `labelWidth`
  (`CompactPanelMetrics.measure*`), so that it fits at 280 pt; its Clear
  button sits on the line of its note.
- Small controls: the panel sets `.controlSize(.small)`; do not override it
  inside a section.
- Tight spacing: `CompactPanelMetrics.rowSpacing` between rows, section
  insets from `CompactPanelMetrics.sectionInsets`. No blank lines made of
  spacers or extra padding.
- The title of an area grouping sections (INFORMATION, above Histogram and
  Scan exposure) is small: `.caption`, secondary colour, capitals by
  `.textCase(.uppercase)` (VoiceOver reads the word), header trait, inset
  `sectionInsets.leading`, `groupSpacing` above.
- Numbers use `.monospacedDigit()` so that they do not jump while they
  change.
- Every control of the panel, every tab and every tool of the tool column
  has a simple tooltip (lot 1b, a rule for every lot): native, one
  sentence, in the String Catalog with its French translation; a row's
  label gets the same tooltip as its control (`CompactControlRow(help:)`),
  a slider row its own (`Strings.sliderRow(help:)`). The standard Cancel
  and OK buttons of a popover or dialog need none. A function with a
  keyboard shortcut ends its tooltip with it in parentheses ("Crop: draw
  and adjust the frame, in Prepare › Framing (C)", "Film type and
  conversion of the image (⌥⌘2)": symbols for ⌘ ⌥ ⇧ and the arrows, Return, Esc
  and Space in full and translated), never typed by hand: add the
  shortcut to `AppShortcut` (X1ScanCore, also used by the menus and the
  key handling) and the tooltip to `ShortcutTooltip` (its sentence without
  the shortcut, translated in the catalog), then use
  `Strings.tooltip(_:)`; a key the window or the canvas handles goes
  through `AppShortcut.matching` (`windowKeys`: in the main window,
  wherever the focus is; `canvasKeys`: the canvas focused; `pointerKeys`:
  the pointer over the image, whatever the focus, like Space's temporary
  hand). None acts while text is typed in a field or a sheet is open.
  `ShortcutTests` checks the mentions, that each handled key is recognised
  from its own shortcut by that matcher, and the translations (symbol
  shortcuts and key names in parentheses; "%@" where a key is named
  inside). It cannot see a lone letter or a key's name copied as a word,
  nor a case missing from the app's `switch`: see docs/decisions.md,
  "Lot 1b", Tooltips. Detailed help (⌥ +
  hover) comes later.
- Explanations go in the tooltip of the row they explain
  (`CompactInfoRow(_:value:help:)`, `.help(_:)` on a control), not as notes
  under the rows. The only text left in the panel is what the user must see
  without hovering: a warning, an error, the content of an empty tab. Such
  text is short, in `.caption`, and wraps
  (`.fixedSize(horizontal: false, vertical: true)`).

## Sections

- One `CompactSection` per group of settings, with a short title (one or two
  words) that fits on one line in both languages.
- Folded state is remembered between launches: bind `isExpanded` to the
  panel layout (`model.panel.expansion(of: section)`); add a `PanelSection`
  case for a new section. All sections are open at first launch, except
  those in `InspectorLayout.defaultFolded` (Scan exposure, since lot 3c).
- A folded section shows a short summary of its main values on the right of
  its title (`.caption`, secondary colour, one line, numbers without
  grouping): "2000 ppi · 100 %". A section with nothing to summarise
  passes an empty summary.
- A sub-group inside a section (for example a group of rarely used options) is a
  `DisclosureGroup` bound with `model.panel.expansion(of:)`, without its own
  separator. Inside a `CompactSection` it gets `CompactDisclosureStyle`
  without the header trait; outside one, apply
  `.disclosureGroupStyle(CompactDisclosureStyle(texts: Strings.foldTexts))`.
- Clicking the title folds and unfolds, not only the chevron. The title is
  marked as a header for VoiceOver.

## Rows and the grid

- Every row starts with a label column of `CompactPanelMetrics.labelWidth`,
  secondary colour, one line, leading aligned. Controls of all rows start at
  the same x.
- A number is a `CompactSliderRow`, on one line:
  - label on the left;
  - slider in the middle, taking the remaining width;
  - editable field on the right, fixed width (`fieldWidth`, room for five
    digits), digits trailing aligned;
  - unit after the field, in its own fixed column (`unitWidth`), secondary
    colour (`ppi`, `%`, …). Empty unit: an empty column, the grid stays.
- The slider is linear by default. For a wide range where the usual values
  sit at one end (resolution, 50 to 10 000 ppi), it is logarithmic
  (`CompactValueFormat(…, sliderScale: .logarithmic)`): equal ratios take
  equal lengths. The field always shows and accepts the exact value.
- The field accepts what people type: comma or full stop as decimal
  separator, spaces and apostrophes ignored, the unit the row shows typed
  at the end ("3°", "50 %", "2400 ppi"; "ppp" in French; any other unit,
  or a unit inside the number, is refused), and a minus written −
  (U+2212) or – (U+2013). Return (or Enter) or leaving the field
  applies the value, and so does folding the section or changing tab while
  typing; a text that is not a number shows the current value again (with
  `afterSubmit`, Return then beeps and the field keeps the keyboard). On
  rows that pass `typingResetToken` (today the Angle row), an action that
  restores the settings (Reset, Esc in crop mode) drops a value typed and
  not confirmed.
  Clicking into the field without typing never changes the value. Values are clamped to the range and the step. The field shows the
  locale's decimal separator, without grouping.
- A double-click on the label restores the default value. The label's
  tooltip says what that default is (value and unit). VoiceOver gets the same
  action as a named accessibility action.
- Every menu is a `CompactPopUp` in a `CompactControlRow`: all menus start
  at the same x and end at the same edge, or just before the small button
  that goes with them (for example "…" to edit the list, in the same row),
  whatever the length of their items; long titles are truncated in the
  middle. Menu titles follow the control size (as the system's menus do),
  not `.callout`. An explanation of a menu goes in `CompactPopUp(help:)`,
  which reaches both the tooltip and VoiceOver. Read-only values are
  `CompactInfoRow`.
- Menu titles are short enough to be read whole at the minimum width:
  shorten the wording rather than relying on truncation.

## No decoration

- No boxes, cards, backgrounds, shadows or rounded containers around rows or
  sections. Structure comes from alignment, spacing and one thin `Divider`
  under each section.
- No icons in labels unless the icon is the control (a menu or a tool).
- One exception: a small state indicator at the start of a row (Framing's
  orientation "F", user's decision) may have a thin `.tertiary` outline,
  no fill (`CompactPanelMetrics.indicatorWidth`); never around rows or
  sections.
- Colour only for meaning: secondary for labels and units, the system
  warning and error colours for warnings and errors. Never a fixed colour
  for text or backgrounds.

## Text and languages

- The interface is in English and French, following the system language
  (Settings can force one). Every visible string, tooltip and VoiceOver text
  goes through the application's String Catalog
  (`app/X1Scan/Localization/Localizable.xcstrings`): `String(localized:
  comment:)` or `Text(_:comment:)` in the application target, typed helpers
  in `Strings.swift` for composed texts.
- Every new key gets its French translation in the catalogue, state
  `translated`, and a `comment` that tells a translator where it appears.
  `Text(verbatim:)` only for text that is the same in every language
  (a unit symbol such as `%`, a file name).
- Check that the French text fits the label column; shorten the wording
  rather than widening the column.
- X1ScanCore has no catalogue: its components receive translated strings
  (for example `CompactSliderRow.Texts`, built by `Strings.sliderRow`).
  One exception: the sentences of `ShortcutTooltip` (English, the
  catalogue's keys, translated by `Strings.tooltip(_:)` at run time, kept
  `manual` in the catalogue); `ShortcutTests` checks that each one is in
  the catalogue and translated, without a symbol shortcut or a key's name
  in parentheses copied by hand (its limits: docs/decisions.md, "Lot 1b").

## Light and dark mode

- Semantic colours and materials only (`.primary`, `.secondary`,
  `Divider`, system control styles), so that light and dark mode follow the
  system and the app's Appearance setting with no extra code.
- Images drawn by the app (histogram, previews) must stay readable on both
  backgrounds.

## Accessibility

- Every control has a label for VoiceOver, even when its visible label is
  hidden or drawn separately: pass the label to the control and hide the
  duplicate text (`.accessibilityHidden(true)` on the separate label).
- Sliders speak their value with the unit (`accessibilityValue`).
- Anything reachable only by a gesture (double-click on a label) also exists
  as a named accessibility action.
- Read-only rows combine label and value into one element.
- Keyboard: every field and control is reachable with Tab; Return applies a
  field.

## Width and scrolling

- The panel is resizable within bounds: `InspectorLayout.minimumWidth` to
  `maximumWidth` (280-480 pt), compact by default (`defaultWidth`, 300 pt),
  and the width the user leaves is remembered. The window resizes the image
  area, not the panel.
- Rows are built for that range: fixed columns (label, field, unit) and a
  slider or menu that takes the free space. A row must look right at the
  minimum width and not spread out at the maximum. No label/control row
  reflows onto two lines when the panel narrows; notes wrap.
- Content that does not fit vertically scrolls in the panel's
  `ScrollView`; the Preview, Scan and Export buttons stay fixed below it.

## Checking a change

- `swift test` in `app/X1ScanCore`.
- Preferred (CLAUDE.md, rule 2): build the app and take a debug snapshot
  (`-X1ScanSnapshot`, see `DebugSnapshot.swift`) with
  `-StartupSource virtual`, in light/English and dark/French
  (`-Appearance dark -AppleLanguages "(fr)"`). Save your preferences first
  (`defaults export org.x1scanarm.X1Scan`) and import them back after;
  write the images outside the repository.
- On screen, light and dark: `tools/run-virtual.sh --light` /
  `--dark` (add `--fr`), then a capture of that window only, without any
  keystroke or click (CLAUDE.md, rule 2). If another X1 Scan is already
  running, capture nothing: the script would not start a new instance,
  and quitting the other one is left to the user. Otherwise read the
  window id with `CGWindowListCopyWindowInfo`, keeping only the windows
  whose `kCGWindowOwnerPID` is the process the agent launched and whose
  `kCGWindowLayer` is 0, then `screencapture -o -l <window id> <file>`,
  written outside the repository (`~/X1-captures/ui/<date>/`). The capture
  must not show an unmasked serial, a client's film or a private path.
- The offscreen snapshot does not draw native controls correctly in dark
  mode (they come out as white blocks): judge dark mode on screen.
- Run the `x1-ui` subagent on the change before committing, as well as
  `x1-reviewer`.
