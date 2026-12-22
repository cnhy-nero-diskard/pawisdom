# Proposal

## Why

After `journalui-1` these screens use the shared theme, but their layouts are still the defaults:

- setup, sign-in, migration and recovery
- both imports
- connected workouts
- AI settings
- the updater dialogs

The Android privacy screen is a bare `TextView` that cannot scroll, and the launch screen is outside the Flutter theme. Board 04 in `docs/design/journal-ui/` sets the direction for these screens.

## What Changes

- **Startup and connection:** restyle startup, connecting, Google project discovery, `google-services.json` import and project confirmation.
- **Account:** restyle sign-in, account creation, validation, project switching and sign-out.
- **Migration and recovery:** restyle migration, unreadable settings, disconnect and recovery screens.
- **Imports:**
  - Historical note import: paste, session boundaries, dates, source comparison, corrections and approval.
  - Weigh-in import: export selection, column mapping, unit and date controls, row status, save count and completion.
  - Keep note-date feedback tied to selected sessions and keep the focused date field visible while typing. Distinguish duplicate-only weigh-in exports from mapping problems.
- **Health and AI:** restyle connected workouts with the exercise and heart-rate permission guidance, and AI settings with key management.
  - A refresh after exercise access is revoked reports the denied state instead of leaving an earlier result on screen.
- **Updater:** restyle the menus, release notes, Later, Skip, progress, cancel, resume, install-permission guidance and result notices.
- **Native Android:**
  - Theme the launch screen for day and night.
  - Rebuild the Health Connect privacy screen with the journal palette, a heading and scrolling.
  - Review the rest notification's icon, copy and tap target.

The concept's "Enter details manually" setup option is out of scope.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `app-identity`: Android's launch and privacy screens follow the journal appearance in both themes.
- `fitness-data-import`: duplicate-only exports and revoked Health Connect exercise access have clear, current feedback.
- `workout-interpretation`: historical note date feedback and keyboard-open review remain actionable.

## Impact

- **Code:**
  - `lib/connection/` (setup, startup, migration, session)
  - `lib/account.dart`
  - `lib/import_notes.dart`
  - `lib/weights.dart`
  - `lib/health.dart`
  - `lib/ai_settings.dart`
  - `lib/updates/settings.dart`
- **Android:**
  - `HealthPrivacyActivity.kt`
  - `RestTimer.kt` (notification)
  - `res/values`, `res/values-night` and `res/drawable*`
- **Tests:** the AI settings, health, weights, disconnect and pending-review integration tests; the connection and updater unit tests.
- **Unchanged:** Firebase contracts, health permissions, updater rules, the application ID and release signing.

**Series.** `journalUi`, change 5 of 6. Prerequisites: `journalui-1-enhancement-design-foundation-minor` and `journalui-2-enhancement-journal-navigation-minor`. It can be built alongside `journalui-3` and `journalui-4`.

**Source.** No GitHub issue. Requested in the Pawisdom redesign exploration; the concept boards are in `docs/design/journal-ui/`.

**Branch.** Create `feat/journalui-5-enhancement-supporting-screens-minor` from `feat/enhancement-training-journal-ui-minor` after `journalui-2` has merged into it, and open its PR into that branch.
