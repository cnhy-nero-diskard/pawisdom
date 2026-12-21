# Proposal

## Why

History's app bar can carry seven actions next to the update menu. Progress is a segment inside History that an account with no records cannot reach. Training, data and account tools are scattered across both tabs. Four destinations give each area room and clear the app bars (board 03 in `docs/design/journal-ui/`).

## What Changes

- Replace the two-tab shell with bottom navigation for Today, History, Progress and Profile. Today stays mounted, so a workout survives navigation.
- History and Progress share one record read. Progress opens directly, even with no data.
- Profile groups the former app-bar actions:
  - **Training:** routines, gym equipment and personal shorthand.
  - **Data:** connected workouts, workout-note import and weigh-in import.
  - **Settings:** AI settings, app updates, and account and project.
- Routines opened from Profile can be reviewed and saved, but they never replace Today's routine. Only Today applies a routine.
- Separate update prompts from the settings entry. Prompts appear on whichever destination is current, and download progress and cancel stay reachable on every destination.
- The pre-login update menu is unchanged.

## Capabilities

### New Capabilities

- `journal-navigation`: the four destinations, workout continuity during navigation, and where supporting workflows live.

### Modified Capabilities

- `app-updates`: prompts and download controls stay available on every destination after the update entry moves into Profile.

## Impact

- **Code:**
  - `lib/main.dart` (`JournalHome`)
  - `lib/history.dart` and `lib/history_progress.dart`, for the shared read
  - `lib/updates/settings.dart`, to split the presenter from the entry
  - `lib/routine.dart`, for a browse mode
  - a new Profile screen
- **Tests:** navigation tests, `test/updates/settings_test.dart`, and the integration selectors in `disconnect_test.dart`, `workout_flow_test.dart` and the history tests.
- **Docs:** README references to app-bar icons.
- **Unchanged:** records, Firebase, models, health access, updater rules and releases.

**Series.** `journalUi`, change 2 of 6. Prerequisite: `journalui-1-enhancement-design-foundation-minor`.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-2-enhancement-journal-navigation-minor` from `feat/enhancement-training-journal-ui-minor` after `journalui-1` has merged into it, and open its PR into that branch.
