# Tasks

## 1. References

- [x] 1.1 Owner checkpoint: prepare light and dark references for setup, sign-in, migration, both imports, connected workouts, AI settings, the updater dialogs and the native privacy screen, starting from board 04. Get the owner's approval. Verify the inventory records the references and the approval.

## 2. Setup and account

- [x] 2.1 Restyle the launch handoff, startup, connecting, Google discovery, file import and project confirmation. Verify with connection tests in both themes that the read-only disclosures, cancellation, project mismatch and retry are covered and that no key or token appears in feedback.
- [x] 2.2 Restyle sign-in, account creation, validation, project switching and sign-out. Verify with account tests that keyboard submission, busy states, password masking and authentication failures behave as before.
- [x] 2.3 Restyle migration, unreadable settings, disconnect and recovery screens. Verify with connection tests and `integration_test/disconnect_test.dart` that pending writes, preserved cache, restart, failure and blocked migration are covered, and with golden cases that long warnings fit at 200% text.

## 3. Data

- [x] 3.1 Restyle historical note import: paste, session boundaries, dates, source comparison, corrections and approval. Verify with import tests and `pending_review_test.dart` that undated sessions are handled and interrupted retries create no duplicates.
- [x] 3.2 Restyle weigh-in import: export selection, column mapping, unit and date controls, row status in words, save count and completion. Verify with weights tests and `integration_test/weights_test.dart` covering CSV and XLSX previews with duplicates, invalid rows and no eligible readings.
- [x] 3.3 Restyle connected workouts and the exercise and heart-rate permission guidance. Verify with health tests and `integration_test/health_test.dart` covering partial access, denial, unavailability, disabling and continued manual entry.

## 4. AI and updates

- [x] 4.1 Restyle AI settings and key management. Verify with AI settings tests using dummy keys that the disclosure, masking, replacement, rejection, an unreachable service and removal are covered.
- [x] 4.2 Apply the shared components to the update menus, release notes, Later, Skip, progress, cancel, resume, install-permission guidance and result notices. Verify that the existing updater tests pass, and check a declined install and retry on the emulator.

## 5. Native Android

- [x] 5.1 Add journal colours to `res/values` and `res/values-night`, set the launch background, and rebuild `HealthPrivacyActivity` as a scrolling screen with a heading. Verify on the emulator: open the disclosure from Health Connect settings in both themes at the largest font size, scroll to the end without signing in, and launch in dark mode with no light flash.
- [x] 5.2 Review the rest notification's copy and icon, and use a monochrome nib small icon. Verify on the emulator that the lock screen shows only the generic text and that tapping the notification returns to the current session with its note and timer state.

## 6. Integration check

- [x] 6.1 Run `flutter analyze`, `flutter test` and the Android integration suites. Verify all pass.

## 7. Review follow-up

- [x] 7.1 Recalculate historical note date feedback after selection and boundary edits; cover exclusion, merge, save failure after exclusion and starting another import.
- [x] 7.2 Keep the focused historical date field visible with the keyboard open and approval reachable by scrolling; test landscape and 320 dp at 200% text.
- [x] 7.3 Distinguish duplicate-only weigh-in exports from mapping problems and retain mapping guidance for unreadable rows.
- [x] 7.4 Clear stale Health Connect refresh feedback and report revoked exercise access; cover revocation after a successful refresh.
- [x] 7.5 Run formatting, Flutter analysis and the relevant Flutter tests, then validate the OpenSpec change strictly.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync `app-identity`.
