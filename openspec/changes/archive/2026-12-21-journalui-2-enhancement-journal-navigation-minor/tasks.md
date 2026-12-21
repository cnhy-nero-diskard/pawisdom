# Tasks

## 1. References

- [x] 1.1 Owner checkpoint: prepare light and dark references for the shell, the empty History and Progress states, and Profile, starting from board 03, then get the owner's approval. Verify the inventory records the references and the approval.

## 2. Shared record read

- [x] 2.1 Extract the sorted, filtered session read from `History` into a shell-owned source used by History and Progress. Verify with history tests for removed records, newest-first order, undated batch and source order, and the waiting-to-sync label.

## 3. Shell

- [x] 3.1 Replace the two-tab shell with Today, History, Progress and Profile, built from the `journalui-1` components. Keep Today mounted and release its focus when leaving it. Verify with navigation tests that the app starts on Today, the selected destination is labeled, Progress opens in an empty account, and each empty state links back to Today.
- [x] 3.2 Keep the connected-workout refresh on History entry and resume only. Verify with a test that refresh runs on History entry and on resume while History is shown, and not on Progress or Profile.
- [x] 3.3 Preserve reading position across detail routes. Verify with a test that opens a result from Progress and a record from History, goes back, and checks that each destination's scroll position is restored.
- [x] 3.4 Extend `integration_test/workout_flow_test.dart`: during a workout with a running rest timer, visit each destination and return. Verify on the emulator that the note, routine, active exercise and remaining rest time are intact.

## 4. Profile

- [x] 4.1 Build Profile with the Training, Data and Settings groups, and remove the moved actions from the app bar. Verify with a navigation test that opens each entry and returns to Profile.
- [x] 4.2 Add a browse mode to `RoutineEditor` for Profile, without the use action. Verify with an integration test that reviewing and saving a routine from Profile leaves Today's routine, active exercise and note unchanged.
- [x] 4.3 Build Account and project with the project ID, Sign out and Disconnect project. Verify with `disconnect_test.dart`, updated for the new path, that disconnect still confirms and sign-out stays separate.
- [x] 4.4 Update the integration selectors that used app-bar tooltips or tab icons, and update the README wherever it refers to app-bar icons (for example "the sparkle icon in the app bar"). Verify that the integration suites pass on the emulator and that a README search for "app bar" finds no stale directions.
- [x] 4.5 Keep a loaded routine's original document as the save target after reviewing changed source, and provide New routine to explicitly clear it. Cover revised-source saves and the New routine path in `integration_test/workout_flow_test.dart`.

## 5. Updates

- [x] 5.1 Split `UpdateSettings` into the shell presenter, the Profile App updates screen and a transfer indicator on each destination. Keep pre-login menus unchanged. Verify that `test/updates/settings_test.dart` passes, and that new tests check: one prompt per eligible offer on History, Progress and Profile; deferral while editing, during an active workout and while rest status is unknown; cancel reachable on every destination while a transfer runs; and manual checks before sign-in.

## 6. Account isolation

- [x] 6.1 Verify that changing account or project disposes destination state and open detail routes. Extend the disconnect and sign-out integration tests to check that no draft, selection, timer, setting or record from the previous account or project appears.
- [x] 6.2 Run `flutter analyze`, `flutter test` and the Android integration suites. Verify all are clean.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync `journal-navigation` and `app-updates`.
