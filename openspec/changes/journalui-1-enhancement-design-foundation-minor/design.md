# Design

## Context

`WorkoutJournal` builds its whole theme from `ColorScheme.fromSeed(0xff285c49)` and has no `darkTheme`. No screen hard-codes colours, so a theme change reaches every Flutter screen at once. The Android launch resources and `HealthPrivacyActivity` are native and outside the Flutter theme; `journalui-5` restyles them.

CI runs `flutter test` on `ubuntu-latest`. The owner develops on macOS.

## Goals / Non-Goals

**Goals**

- One theme and component set that every later change in the series uses without per-screen styling.
- Dark mode on every Flutter screen from this change onwards, even before those screens are redesigned.
- Repeatable visual and accessibility checks that later changes extend.

**Non-Goals**

- Redesigning any screen's layout. Later changes do that.
- A theme override in the app. Pawisdom follows the system appearance.
- Changing the nib-drop artwork.

## Decisions

### 1. Extend the Material theme with semantic roles

Add a theme extension with paired roles: paper, ink, header, on-header, accent, on-accent, divider, success, warning, error and focus. Map Material component themes onto those roles so ordinary controls, dialogs and popup routes are correct by default.

**Alternatives considered.**

- Per-screen styling would leave dialogs, menus and popup routes inconsistent.
- A custom widget kit replacing Material would lose platform behaviour such as text selection, focus traversal and semantics.

| Role | Light starting point | Dark starting point | Usage |
| --- | --- | --- | --- |
| Paper / ink | `#F8F5ED` / `#172821` | `#101B17` / `#F8F5ED` | Reading and forms |
| Header / on-header | `#285C49` / `#F8F5ED` | `#183E32` / `#F8F5ED` | Nib, wordmark, active task |
| Accent / on-accent | `#C5F2D7` / `#143D2D` | `#94DCB4` / `#102E22` | Timer, selection, changes |

These are starting points. Verify contrast for every pair and state before freezing them. Mint is a fill with dark ink on it, never text on ivory.

### 2. Bundle the typefaces

Bundle one OFL-licensed serif for the wordmark and section headings, and one sans-serif for content and actions, with tabular figures. Register their licences with `LicenseRegistry`.

- **Type scale:** start with 16 sp body, 22 sp sections, 32 sp titles and 48 sp training targets. Keep a unit on the same line as its value.
- **Spacing:** 4 dp increments, 16 dp page gutters, 48 dp minimum targets and flexible heights.

**Alternative considered.** Downloading fonts at runtime breaks offline startup, and the gym is often offline.

### 3. Shared journal components

Build components only for patterns that repeat:

- journal header
- labeled field
- list row
- metric with unit
- source row
- notice with status
- action footer that stays above the keyboard
- confirmation dialog
- scrollable sheet
- banner
- transient feedback

Each component carries its semantics and focus outline, and follows `MediaQuery.disableAnimations`.

Ruled-paper lines belong to the editor in `journalui-3`, not to this change.

### 4. Golden tests run on Linux only

Tag golden tests `golden`, and declare the tag in `dart_test.yaml`. Generate and compare their references on Linux, with the CI Flutter version and the bundled fonts loaded; macOS runs use `--exclude-tags golden`. Each harness case controls the clock, uses synthetic data, and renders light, dark, and 320 dp width at 200% text.

**Alternatives considered.**

- References captured on macOS fail on the Linux CI runner because text renders differently.
- A tolerant comparator hides real regressions.

### 5. The inventory and references gate each phase

`docs/design/journal-ui/inventory.md` lists every reachable surface with these columns:

- entry path
- build mode
- states
- overlays
- source file
- owning change
- reference
- evidence

Before a screen is built, it needs a light and dark reference that the owner has approved: a mockup or a rendered prototype. The inventory records that approval. Later changes fill in the evidence column.

## Risks / Trade-offs

- **Dark mode reaches screens that have not been redesigned.** No colours are hard-coded, so they stay legible. Check each screen in dark mode once while building the inventory.
- **Bundled fonts increase APK size.** Ship only the weights in use.
- **Golden tests can be flaky.** Linux-only references and a controlled clock keep them deterministic.

## Migration Plan

This changes presentation only, so no data migration is needed. Roll back by reverting the theme and components; screens then fall back to the seeded theme.
