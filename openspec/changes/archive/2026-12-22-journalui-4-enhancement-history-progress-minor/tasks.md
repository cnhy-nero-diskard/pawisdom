# Tasks

## 1. References

- [x] 1.1 Owner checkpoint: prepare light and dark references for History, record detail and Progress, including the empty, failed and many-weigh-ins states, starting from board 03. Get the owner's approval. Verify the inventory records the references and the approval.

## 2. History

- [x] 2.1 Build the lazy timeline grouped by day with an Undated section, using source and sync labels and the loading, empty and failed notices with Retry. Verify with history tests and golden cases for mixed activities, undated records, loading, empty, a failed read with retry, and a long timeline in both themes.
- [x] 2.2 Restyle record detail: original note or paste, interpretation review, recovery notes, heart detail, relabel and removal. Verify with history tests that the source is kept, cancel leaves the record unchanged, and back returns to the original scroll position.

## 3. Progress

- [x] 3.1 Build the body-weight section: the latest value, a trend with labeled axes and screen-reader text, and readings in an expandable section with their original units. Verify with progress and weights tests for zero, one, mixed-unit and many readings, and that lifting progress appears before individual readings.
- [x] 3.2 Group lifting results by exercise and setup, with a change summary and expandable dated results that open their records. Verify with progress tests for unlike stations, missing data and rep changes. Add a semantics test that reads Progress in order with groups collapsed and expanded, and golden cases at 320 dp and 200% text in both themes.
- [x] 3.3 Combine matching setup lines at workout level in note order for Progress comparisons and name added or dropped sets. Verify single-workout, identical multi-line, changed-rep and both set-count cases, including expanded-row rep changes; cover differing map/note order across badges, expanded rows and Today targets, and suppress badges and expanded-row rep changes for unresolved matching lines.
- [x] 3.4 Skip a midpoint date label when it duplicates either endpoint. Verify with consecutive-day weigh-ins.

## 4. Integration check

- [x] 4.1 Run `flutter analyze`, `flutter test` and `integration_test/history_test.dart` and `weights_test.dart` on the emulator. Verify all pass.

## Workflow follow-up

- Open the PR into `feat/enhancement-training-journal-ui-minor`, not `main`.
- After review, archive this change on the integration branch and sync `fitness-history`.

## Verification record

- The owner confirmed that the visual review, the final Android and Firebase rerun, physical-phone testing and TalkBack passed.
- Later independent automated runs on the merge commit `4b7d93b` found failures. On API 35, [GitHub run 51031392751](https://github.com/cnhy-nero-diskard/pawisdom/actions/runs/51031392751) passed 14 of 17 tests; the History detail, workout flow and disconnect debounce tests failed. Two local API 37 runs passed 16 and 15 of 17, with intermittent `SemanticsHandle` assertions at teardown that did not recur in targeted reruns.
- The three API 35 failures were timing faults in the device tests, not in the app. The follow-up that archives this change fixes them, along with a leak between test files: when the app was not uninstalled in between, a file inherited the previous file's account and records. The History failure also occurs on the pre-merge commit `38a741e`, as does the off-screen workout tap.
