# Design

## Context

These screens are reachable from Profile (after `journalui-2`) or before sign-in. They already use the `journalui-1` theme and keep their default layouts.

- **Updater.** The pre-login screens host `UpdateSettings` in their app bars.
- **Privacy screen.** `HealthPrivacyActivity` is a plain Android `Activity` whose content is one `TextView` with fixed padding. Long text at large sizes overflows without scrolling.
- **Launch.** `LaunchTheme` and `NormalTheme` live in `res/values` and `res/values-night`.
- **Rest notification.** `RestReceiver` posts "Rest complete" / "Time for your next set." on the `rest_complete` channel, and a tap opens the launch intent.

## Goals / Non-Goals

**Goals**

- Every remaining Flutter surface uses the shared components, so dialogs, forms and notices look and behave alike.
- Native screens match the journal in both themes.

**Non-Goals**

- Entering Firebase details manually (shown on board 04).
- Restyling Google consent, Android permission dialogs, the package installer or the notification layout, which the system owns.
- Changes to setup or updater behaviour, and import or permission behaviour beyond the review corrections below.

## Decisions

### 1. Layout follows consequence

- Long reviews and forms are full pages or scrollable sheets: import review, migration, AI key management.
- Bounded decisions are compact dialogs: disconnect, skip version, remove key.
- Actions stay reachable with the keyboard open and with long names, using the shared action footer.
- Errors appear beside the field or action they concern.
- Transient feedback is only for completed actions that need no decision.

### 2. Area-specific rules

- **Setup and account.** Keep journal sign-in separate from Google read-only discovery and file import. Keep the access disclosures, project confirmation, migration gates, offline waits, cache warnings, restart and recovery paths. Errors and visual fixtures never contain keys or tokens.
- **Imports.** Historical notes and weigh-ins use the same labeled fields and validation. Mapping and source text stay inspectable. Each duplicate or invalid row is labeled with its reason in words, and the save action states the count it will save. Approval and recovery after an interruption are kept.
- **Health, AI and updates.**
  - Keep these explicit: masked keys, model disclosures, the separate exercise and heart-rate permissions, download cancellation and install consent.
  - Tell apart: permission unavailable, offline, empty and a failed read, and show the next permitted action for each.

### 3. Native screens use Android resources

- **Privacy screen.** Rebuild `HealthPrivacyActivity` as a `ScrollView` with a heading and body, styled from new `values` and `values-night` colours that mirror the journal roles and use the platform serif and sans-serif.
- **Launch.** Set the launch background to the paper role for each appearance, so dark launches do not flash light.

**Alternative considered.** A Flutter screen for the privacy text would need the engine to start for a static disclosure that Health Connect opens on its own.

### 4. Rest notification

- Keep the generic copy so nothing private shows on the lock screen.
- Use a monochrome nib small icon.
- Keep the tap target as the launch intent, which restores the current session from the draft.

### 5. Review corrections keep feedback current

- Historical note date feedback follows the sessions selected for approval. Selection and boundary edits recalculate it; a valid approval and a new import clear it.
- While the keyboard is open, the note-import footer moves into the scrolling page. The focused field stays visible, and the action remains reachable by scrolling.
- A weigh-in export containing only duplicates says they are already included and offers another export. Mapping guidance remains for unreadable rows.
- A workout refresh clears its old result first. If exercise access was revoked, it reports the denied state and next action.

## Risks / Trade-offs

- **There are many screens.** Restyle them area by area, each with its own tests, and keep each area's existing tests passing before moving on.
- **The platform serif differs between devices.** The native screens use the platform serif because bundling a font into native resources adds APK size for one screen.

## Migration Plan

This changes presentation only. Roll back each area independently.
