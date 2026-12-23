# Tasks

## 1. Routine text and exercises

- [x] 1.1 Add the line pairing and matching to `lib/guidance.dart`, including saved routines with different counts or no text; verify with unit tests in `test/guidance_test.dart` for an added line, a removed duplicate with a second edit, reordering and renumbering, a changed line, different counts and missing text.
- [x] 1.2 Use the pairs in `RoutineEditor` for Review, Save, New routine and opening a saved routine; verify with widget tests in `test/routine_forms_test.dart` that saving without Review stores every line, that Review and Save keep hand-made names and setup, and that saving a cleared text writes nothing and asks for an exercise.
- [x] 1.3 Verify in the same file that Save and use routine from Today returns the exercises of the edited text.

## 2. Keyboard behind dialogs

- [x] 2.1 Mount the shared journal test harness in the nested navigator and scope of `JournalHome`; verify the existing suite still passes.
- [x] 2.2 Add tests that a closed keyboard stays closed after Training context, Finish, Starting targets and Swap, and that Today keeps its size while a dialog's keyboard is open; verify they fail before the fix.
  - The Swap test also passes before the fix. It stays as a guard.
- [x] 2.3 Combine both route checks in `lib/today_editor.dart` and `lib/journal_shell.dart`; verify the tests from 2.2 pass, and that a tap on the note still opens the keyboard.

## 3. Comma lists

- [x] 3.1 Add the lines of the `workout-interpretation` delta to `test/interpretation_test.dart`, with `Row 20x25x30, 8rps`, `Row 40kg 10,10,8rps, 90s rest`, `Row 10,10,8rps 40` and `Row 10,10,8 40rps`; verify the ones that are misread today fail.
- [x] 3.2 Apply the four rules from the design in `lib/interpretation.dart`; verify the tests from 3.1 and the existing interpretation tests pass.
- [x] 3.3 Score the result against `main` and the PR head over both sets of generated lines from the design; verify the totals match the design, only `10,10,8rps, 40` loses a correct reading of the PR, and no line that was right or questioned on `main` is silently wrong.

## 4. Integration checks

- [x] 4.1 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze` and `flutter test`; verify all pass.
  - All 824 tests passed.
- [x] 4.2 Run the golden tests on Linux with the Flutter version from CI; verify no picture changes, or record why they could not run.
  - All 256 golden tests passed in an Ubuntu 24.04 container with Flutter 3.50.1, with none skipped.
- [x] 4.3 Run `openspec validate fix-journal-audit-findings-patch --strict`; verify it passes.

## 5. Numbers in exercise names

- [x] 5.1 Add the lines of the two added scenarios, `Leg press 45 degree 100kg 10,10,8rps`, `Row 40 @ 10, 8rps` and `Row 40 kilos 10, 8rps` to `test/interpretation_test.dart`; verify the lines with a number in the name fail before the fix.
- [x] 5.2 Apply rule 5 from the design in `lib/interpretation.dart`; verify the interpretation tests pass, that the totals over the 69,300 lines stay the same, and that lines with a number followed by a word or sign in the name are silently wrong no more often than on `main`.
- [x] 5.3 Run format, `flutter analyze`, `flutter test` and `openspec validate --strict` again; verify all pass.
  - All 834 tests passed. The golden tests were not run again on Linux, since no layout code changed. CI compares them.

## 6. Before the release

- [x] 6.1 Name the station in the text of the empty Progress page in `lib/history.dart`; verify with a test in `test/history_test.dart` that fails on the old text.
- [x] 6.2 Regenerate the two `progress-empty` pictures on Linux; verify the text fits and no other picture changes.
  - Text that also mentioned sets waiting for review was cut off at 200% text size, so it was left out.
- [x] 6.3 Shorten Reviewed historical note import and Configurable rest timer with deltas that keep every rule in the text or a scenario; verify that `openspec validate --all --strict` passes in a synced throwaway copy.
- [x] 6.4 Record the owner's decision on the Rest button in the proposal.
- [x] 6.5 Run format, `flutter analyze`, `flutter test`, the golden tests on Linux and strict validation; verify all pass.
  - All 835 tests passed on macOS and all 256 golden tests on Linux.

## Workflow follow-up

- Ask the owner before pushing to the branch of PR #56.
- Sync the deltas and archive the change once the owner accepts the result.
