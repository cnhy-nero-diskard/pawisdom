# Proposal

## Why

Changes 1 to 5 each redesign their own screens and test them against the shared component rules. Nothing yet checks the whole app: motion across transitions, empty and failure states on every screen, large text on narrow phones, and a screen-reader pass through a real workout. This change makes those app-wide guarantees part of the spec and closes the series with a full audit against the inventory.

## What Changes

- **Motion:** with system animations off, every transition is immediate, including the collapsing Today header and destination switches.
- **States:** fill gaps in loading, empty, saving, success, offline, permission and failure states, using the shared notices.
- **Large text:** every screen is checked at 320 dp width and 200% text in both themes, and any clipping is fixed.
- **Screen readers:**
  - The rest timer stops announcing every second and announces completion once.
  - A TalkBack walkthrough covers the main workflows.
- **Final audit:** every reachable surface and state in the inventory gets screenshot or test evidence. An end-to-end workout walkthrough is recorded.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `interface-design`, created by `journalui-1`: adds app-wide requirements for accessible screens and understandable feedback.

## Impact

- **Code:** small fixes across `lib/`, found by the audit.
- **Tests:** golden cases for every inventory surface, and semantics tests.
- **Docs:** evidence in `docs/design/journal-ui/inventory.md`.
- **Unchanged:** behaviour outside presentation.

**Series.** `journalUi`, change 6 of 6. Prerequisites: `journalui-1-enhancement-design-foundation-minor`, `journalui-2-enhancement-journal-navigation-minor`, `journalui-3-enhancement-today-editor-minor`, `journalui-4-enhancement-history-progress-minor` and `journalui-5-enhancement-supporting-screens-minor`.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-6-enhancement-accessibility-polish-minor` from `feat/enhancement-training-journal-ui-minor` after changes 1 to 5 have merged into it, and open its PR into that branch.
