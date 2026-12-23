# Proposal

## Why

Today is one scrolling list. The routine picker, exercise chips, Next, Swap, the plan panel and the rest timer sit above the note, and every interpretation sits between the note and Finish. Between sets, a tired lifter has to scroll to write, rest or finish. Board 02 in `docs/design/journal-ui/` shows a layout that gives the next set and the note room when each matters.

## What Changes

- Today adapts one editor to four contexts:
  - writing freely
  - a guided session
  - resting
  - typing with the keyboard open
- A header carries the wordmark, the routine picker, the active exercise and Finish. Rest docks above the navigation bar.
- The routine list, previous-set evidence, swap controls, starting targets and revision history collapse behind labeled sections. The next target, any pending target proposal with its reason and its Accept target and Repeat last time actions, and Hard during rest stay visible.
- While typing, the header collapses to one line with the exercise, the remaining rest time and the next target. Navigation hides until the keyboard closes.
- The note uses ruled paper. Interpretations stay inline and no longer push Rest or Finish away.
- Restyle routine paste and preview, gym equipment forms, swaps, training context, corrections, personal shorthand and the finish confirmation with the shared components.
- Owner feedback from using the build on a phone (2026-12-22):
  - The note title, caret and first line get their own space.
  - Training context and the sync status sit in a fixed bar that never moves with the note. The sync status appears only when a save stays unsynced.
  - Each interpretation names the line it came from.
  - Finish is a filled button.
  - Rest duration offers common presets from 0:40. A finished rest shows a small notice for a few seconds.
  - The layout animates as the keyboard opens and closes, without rebuilding the editor on every keyboard frame.
- The owner chose layout B, "One focus", from three alternatives (2026-12-22):
  - During a routine, the exercise replaces the wordmark in the header.
  - Planned sets appear as cells. The rest countdown takes their place, so the note stays still when rest starts.
  - Swap exercise, Last time and Enter starting targets move into one exercise menu. Change routine moves into the routine list.
  - Training context and Rest share one bar.
  - Each interpretation is one short row with at most one question, and shows no values until its line has been read.
- Rep lists can be separated by commas. The note's own hint, `Row 40kg 10,10,8`, was read as three sets of 10.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workout-interpretation`: reads comma-separated rep lists.
- `workout-notes`: adds requirements for the adaptive editor, uninterrupted typing and reachable session actions, and extends the configurable rest timer with presets and a brief completion notice.

`training-guidance` is unchanged. This change keeps the pending proposal with its reason visible when an exercise opens, and keeps the next target visible during rest, including while typing.

## Impact

- **Code:** `lib/today_editor.dart`, `lib/journal_shell.dart`, `lib/live_note.dart`, `lib/plan_panel.dart`, `lib/rest_timer.dart`, `lib/routine.dart`, `lib/gym.dart`, `lib/swap.dart`, `lib/training_context.dart`, `lib/review.dart`, `lib/interpretation.dart`, `lib/progress.dart` and `lib/finish_confirmation.dart`.
- **Tests:** widget tests, plus the workout, finish-confirmation and pending-review integration tests.
- **Unchanged:** the rest of the logging grammar, progression, models, the native timer, records and the timed confirmation's behaviour.

**Series.** `journalUi`, change 3 of 6. Prerequisites: `journalui-1-enhancement-design-foundation-minor` and `journalui-2-enhancement-journal-navigation-minor`.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-3-enhancement-today-editor-minor` from `feat/enhancement-training-journal-ui-minor` after `journalui-2` has merged into it, and open its PR into that branch.
