# Tasks

## 1. References

- [x] 1.1 Owner checkpoint: prepare light and dark Today references for four states, then get the owner's approval:
  - writing freely
  - a guided session with a pending target proposal and its reason
  - rest with a planned next set
  - typing during rest

  Include one with a long routine. Verify the references are stored in `docs/design/journal-ui/` and the inventory records the approval.

## 2. Editor layout

- [x] 2.1 Restructure `LiveNote` around one editor with a collapsing header, ruled note, docked Rest and Finish in the header. Verify with widget tests and golden cases for a blank note, a long note and a guided note in both themes, that typing starts immediately, that choosing a routine keeps the text, and that Rest and Finish stay visible with many interpretations.
- [x] 2.2 Adapt the header and navigation to keyboard insets and screen height. Verify with widget tests at 320 dp and 200% text that the insertion point stays visible, composing text survives, the collapsed header shows the exercise, remaining time and next target during rest, and closing the keyboard restores navigation.
- [x] 2.3 Give `RestTimer` a stable identity across layouts and restyle the countdown, the next target, completion, alert guidance and retry. Verify with `test/rest_timer_test.dart` cases for opening and closing the keyboard during rest (exactly one native read and no unknown status), duration edits, failed reads, and return from background without recording a set.

## 3. Guidance and tools

- [x] 3.1 Present exercise order, Next, swaps, Last time, starting targets, proposals and revisions as decided in design decision 3. Verify with guidance, swap and progression tests that a pending proposal shows its reason with Accept target and Repeat last time without expanding anything, and cover accepting, repeating, deferring, a busy station, unavailable evidence, retry and no suitable substitute.
- [x] 3.2 Restyle routine paste, preview, reuse and selection, and the gym equipment and station forms. Verify duplicate errors, long names, aliases, attachments and increments in widget tests.
- [x] 3.3 Restyle training context entry, inline interpretations, corrections and personal shorthand. Verify that `integration_test/pending_review_test.dart` and the interpretation tests cover the model that answered, unresolved fields, aliases, stale results, retry and the separate offline save status, and that no asynchronous update moves focus.
- [x] 3.4 Restyle the finish confirmation and the completion feedback. Verify that `test/finish_confirmation_test.dart` and `integration_test/finish_confirmation_test.dart` still cover timeout, Continue workout, dismissal, backgrounding, repeated taps and one save, including a standalone sport note.

## 4. Integration check

- [x] 4.1 Run `flutter analyze`, `flutter test` and the Android integration suites, then walk one guided workout on the emulator: choose a routine, accept a target, rest, type during rest, swap an exercise and finish. Verify the saved session matches the note and that the timer never restarts.

## 5. Owner feedback from the phone

- [x] 5.1 Give the note title, caret and first line separate space, make Finish a filled button, and move Training context and the sync status into a fixed bar. Verify with widget tests that the caret and title don't overlap, that adding lines leaves the bar in place, that a save synced within 4 seconds shows no status and a longer one does, and with updated Today goldens.
- [x] 5.2 Title the interpretations section, name each interpretation's source line, and replace the overflow menu with a labeled Shorthand button. Verify with an interpretation widget test that each row shows its line number and text, and that a reviewed line announces its state to screen readers.
- [x] 5.3 Offer rest presets from 0:40 with a custom field, and announce a completed rest (reworked in 5.6). Verify in `test/rest_timer_test.dart` that a preset saves in one tap, adjusts a running rest and opens no keyboard, and that custom values are validated.
- [x] 5.4 Animate the layout with the keyboard, and stop rebuilding the shell and editor on each keyboard frame. Verify with widget tests that the page height changes gradually, that intermediate keyboard frames rebuild no interpretations, that animations off switches at once, and that closing a sheet doesn't reopen a closed keyboard. Compare frame times on the emulator before and after.
- [x] 5.5 Run the required checks and the Android integration suites again, and view each context on the emulator.
- [x] 5.6 Replace the completed-rest panel with a small header notice that leaves after 4 seconds. Verify in `test/rest_timer_test.dart` that it shows once per rest, moves nothing when it leaves, also shows while typing, waits for the app to return from the background, gives way to a new rest, and makes no native call. View it on the emulator.

## 6. Layout B

- [x] 6.1 Read comma-separated rep lists. Verify in `test/interpretation_test.dart` that `Row 40kg 10,10,8` and `Row 40kg,10,10,8` give 10, 10 and 8, that spaces after commas work, and that `12,5kg`, `60, 8` and a comma before a weight or `rps` value aren't joined.
- [x] 6.2 Rebuild the guided header with the routine position, Next, exercise menu, set cells and shared countdown slot. Verify with widget tests that the note doesn't move when rest starts or ends, that long plans keep the current set in view, that the proposal highlights the change, and that every moved action is reachable.
- [x] 6.3 Put Training context, the sync status and Rest in one bar. Verify that the bar stays put, that Rest hides while typing, and that nothing overflows at 320 dp and 200% text.
- [x] 6.4 Shorten interpretation rows. Verify that a pending line shows no values, that several questions show as one with a count, and that tapping it opens the correction.
- [x] 6.5 Update the goldens, the inventory and the integration tests, then run the required checks and the Android suites.
- [x] 6.6 Show each saved routine as a card with its name, exercise count and first exercises on a line each. Verify in `test/routine_forms_test.dart` that a long routine is shortened with a count, that nothing overflows at 320 dp and 200% text, and that a tap still selects it.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync `workout-notes` and `workout-interpretation`.
