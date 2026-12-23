# Tasks

## 1. Motion

- [x] 1.1 Route custom transitions through the shared motion helpers and make layout changes immediate when animations are off. Verify with widget tests with `disableAnimations` on: the Today header collapse, destination switches and expanding sections change without animation frames, and the rest countdown keeps updating.

## 2. Feedback states

- [x] 2.1 Walk the inventory's loading, empty, saving, success, offline, permission and failure states, and fill gaps with the shared notices. Verify that each state row has evidence, and that failure text names the action and recovery and contains no keys or tokens. Add a test for the offline finish message.

## 3. Assistive technology

- [x] 3.1 Change the rest timer's semantics: the remaining time is readable on demand, there are no per-second announcements, and completion is announced once. Verify with a semantics test that counts announcements over a full rest.
- [x] 3.2 Add golden cases at 320 dp and 200% text in both themes for every Flutter surface in the inventory, and fix clipping and overlap. Verify that the cases pass on the CI runner, including the long equipment name dialog with the keyboard open.
- [x] 3.3 Run a TalkBack walkthrough on the emulator: a guided workout with rest and finish, History detail, Progress, Profile, one import and sign-in. Verify that the steps, findings and fixes are recorded in the inventory.

## 4. Final verification

- [x] 4.1 Audit the inventory: every reachable surface and state has final evidence in both themes. Verify there are no empty evidence cells, and that any omission is either fixed or recorded as system-owned.
- [x] 4.2 Walk one workout end to end on the emulator: rest, destination switches, lost and restored connectivity, an app restart, sync, finish, and the result in Progress. Verify that the original note, timer, source records and account boundaries survive each step.
- [x] 4.3 Run `flutter analyze`, `flutter test` and the Android integration suites on the integration branch. Verify all pass.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync `interface-design`.
- Once all six `journalui` changes are archived there, open one PR from `feat/enhancement-training-journal-ui-minor` into `main` and merge it with the `merge-pr` skill. Decide on a release separately.

## Review follow-up

- [x] 5.1 Keep rest completion and alert cancellation gated on visible Today; test another tab, a dialog, a pushed page and return after a phone alert with a visible silent notice.
- [x] 5.2 Re-arm future rest deadlines on native reads when alert access improves; test access granted during a rest on Android without revoking app permissions and match the alarm by receiver.
- [x] 5.3 Let newer feedback replace a persistent failure; test finishing offline while that failure is showing.
- [x] 5.4 Calculate dialog title width from AlertDialog's scaled padding; test long titles at 150% and 180% text.
- [x] 5.5 Set the status bar icons from the appearance on the four destinations, which have no AppBar; test every tab in both appearances, and a pushed page and the return from it.
- [x] 5.6 Use JournalHeading for the sections of Profile and Routines; test that a screen reader gets each one as a heading, and update the pictures.
- [x] 5.7 Keep a dialog over the whole app from rebuilding the journal beneath it; test the shell with widgets and the journal's home on Android.
- [x] 5.8 Count only pending alarms in the Android rest alarm test, so that it also passes where earlier rests have ended.
