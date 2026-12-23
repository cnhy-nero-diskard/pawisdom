# Tasks

## 1. Guard delayed Profile actions

- [ ] 1.1 Propagate Profile's selected-tab state from `JournalShell`, expose a busy state on the active training row, and reject duplicate reads; verify a held Firestore read shows busy and opens only one destination after release.
- [ ] 1.2 Guard the read result against an inactive tab or covered route; verify switching away from Profile during a held read does not open a page or dialog.

## 2. Correct routine feedback and shorthand parsing

- [ ] 2.1 Clear routine validation feedback when a saved routine is opened; verify the saved routine's exercises show without the previous empty-paste error.
- [ ] 2.2 Parse comma-separated reps after a unit-bearing weight and `x`/`×`; verify `Row 40 kg × 10, 10, 8` and `Row 40kg x 10,10,8` while retaining the existing multi-weight sequence test.

## 3. Repair Android device-check expectations

- [ ] 3.1 Update exact duration and AI-settings semantics labels, the custom-seconds field interaction, and the migration script's pinned pre-redesign `LEGACY_REF`; verify all changed scripts pass `bash -n`.
- [ ] 3.2 Run Flutter analysis and tests plus both device scripts under the documented Firebase emulator setup; record emulator results or the specific environment blocker.
