# Proposal

## Why

Pawisdom renders every screen with a Material theme seeded from one green, and it has no dark theme. The chosen Hybrid direction (board 01, option D, in `docs/design/journal-ui/`) needs one shared appearance and component set first. Later changes in the series can then restyle screens instead of each inventing its own style.

## What Changes

- Add light and dark themes that follow the system appearance. Both use paired roles for paper, ink, header, accent, divider, success, warning, error and focus.
- Bundle an offline serif for the wordmark and section headings and a sans-serif for content and actions. Use tabular digits for numbers that change.
- Add shared journal components: header, field, row, metric with unit, source row, notice, action footer, dialog, sheet, banner and transient feedback.
- Make accessibility the component default: 48 dp targets, accessible names and states, verified contrast, visible focus and reduced motion.
- Add a UI surface inventory and a deterministic visual test harness. The rest of the series uses both.
- Existing screens keep their layout. They take on the new colours and type through theme defaults, including dark mode.

## Capabilities

### New Capabilities

- `interface-design`: the shared appearance and accessible component behaviour of Pawisdom's own UI.

### Modified Capabilities

None.

## Impact

- **Code:**
  - The theme in `lib/main.dart`.
  - New theme and component modules under `lib/`.
  - Font assets and their licences in `pubspec.yaml`.
  - A tagged golden-test harness under `test/`.
- **Docs:** `docs/design/journal-ui/inventory.md` and `components.md`.
- **Unchanged:** records, Firebase, models, health access, the updater and the release process. No data migration.

**Series.** `journalUi`, change 1 of 6. No prerequisites. Later changes build on this one.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-1-enhancement-design-foundation-minor` from `feat/enhancement-training-journal-ui-minor`, and open its PR into that branch. The series integration branch merges into `main` only after all six changes are archived.
