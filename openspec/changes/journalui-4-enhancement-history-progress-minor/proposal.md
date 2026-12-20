# Proposal

## Why

- **History** is a flat list of tiles with the date in each subtitle, and a failed read shows only "Unable to load history."
- **Progress** draws an 88 dp weight line with no axes, then lists every weigh-in before lifting progress. A long weigh-in history buries the lifting results.

Board 03 in `docs/design/journal-ui/` shows History grouped by day and Progress led by the latest weight.

## What Changes

- **History:**
  - Entries are grouped under day headings, newest first, with undated entries after them.
  - Each entry shows its title, source and sync state.
  - Loading, empty and failed reads look different, and a failed read offers retry.
- **Record detail:** restyle the original note or paste, interpretation review, recovery notes, watch heart detail, relabel and removal.
- **Progress:**
  - Show the latest body weight and a trend with labeled axes.
  - Move individual weigh-ins behind an expandable section.
  - Group lifting results by exercise and setup, each expandable to its dated results.
  - Make the chart readable as text by screen readers.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `fitness-history`: adds requirements for timeline grouping and read states, and for the order and accessibility of Progress.

## Impact

- **Code:** `lib/history.dart`, `lib/history_progress.dart`, `lib/progress.dart` and `lib/health.dart` (heart detail).
- **Tests:** history, progress and weights tests, and the history integration test.
- **Unchanged:** records, comparison rules, units and the shared record read from `journalui-2`. No new dependency.

**Series.** `journalUi`, change 4 of 6. Prerequisites: `journalui-1-enhancement-design-foundation-minor` and `journalui-2-enhancement-journal-navigation-minor`. It can be built alongside `journalui-3`.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-4-enhancement-history-progress-minor` from `feat/enhancement-training-journal-ui-minor` after `journalui-2` has merged into it, and open its PR into that branch.
