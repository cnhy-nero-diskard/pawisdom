# Tasks

## 1. Guard delayed Profile actions

- [x] 1.1 Propagate Profile's selected-tab state from `JournalShell`, expose a busy state on the active training row, and reject duplicate reads; verify a held Firestore read shows busy and opens only one destination after release.
- [x] 1.2 Guard the read result against an inactive tab or covered route; verify switching away from Profile during a held read does not open a page or dialog.

## 2. Correct routine feedback and shorthand parsing

- [x] 2.1 Clear routine validation feedback when a saved routine is opened; verify the saved routine's exercises show without the previous empty-paste error.
- [x] 2.2 Parse comma-separated reps after a unit-bearing weight and `x`/`×`; verify `Row 40 kg × 10, 10, 8` and `Row 40kg x 10,10,8` while retaining the existing multi-weight sequence test.

## 3. Repair Android device-check expectations

- [x] 3.1 Update exact duration and AI-settings semantics labels, the custom-seconds field interaction, and the migration script's pinned pre-redesign `LEGACY_REF`; verify all changed scripts pass `bash -n`.
- [x] 3.2 Run Flutter analysis and tests plus both device scripts under the documented Firebase emulator setup; record emulator results or the specific environment blocker.
  - `flutter analyze` and `flutter test` passed (788 tests). The device scripts were not run because ADB reports `emulator-5562` as `offline`; the Firebase Auth and Firestore emulator endpoints returned HTTP 200.
  - Follow-up review run: `tool/test_connection_device.sh` passed on the API 37 `Medium_Phone_API_37.0` emulator with host GPU; all checks passed.
