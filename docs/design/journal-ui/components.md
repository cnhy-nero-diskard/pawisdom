# Journal components

Use [journalTheme](../../../lib/journal_theme.dart) at the app root and import
[journal_components.dart](../../../lib/journal_components.dart) in screens.
Use the nearest theme so an open route follows system brightness. Keep 16 dp
page gutters and use multiples of 4 dp for gaps.

| Component | When to use it | Harness case |
| --- | --- | --- |
| JournalHeader | Identify the journal or current task with the nib and a short heading. | gallery, Pawisdom |
| EntryPage | Show a screen that comes before the journal, such as setup or sign-in. It has the nib header and keeps the update menu reachable. Find it in [entry_page.dart](../../../lib/entry_page.dart). | setup and sign-in goldens |
| JournalField | Collect a value with a persistent label. Pass the controller owned by the screen and a useful validation message. Set lines for a paste and secret for a password or key. | gallery, Note |
| JournalRow | Offer a choice. Set selected for the current item or pass a null callback when unavailable. | gallery, Tower B and C |
| JournalHeading | Name a section of a scrolling page. Screen readers can jump between them. | history goldens, day headings |
| JournalFit | Title a page in its AppBar. The line shrinks in large text instead of losing its end. JournalInput does the same for its label. | health goldens, Connected workouts |
| JournalWords | Title a dialog or sheet of your own. It wraps between words and shrinks when the longest is wider than the screen. | correct-interpretation goldens |
| JournalEntry | List a record or result that opens another page. Set expanded for a group that opens in place, and badge for a short result beside the title. | history goldens, timeline |
| JournalFact | Show a labeled value or a state that opens nothing. Add an icon and color when the detail names a state, and a value for a reading beside it. | setup goldens, Project ID |
| JournalMark | Head an empty, failed or finished state with a round symbol. | setup goldens |
| JournalDisclosure | Keep supporting detail behind its summary, on a page short enough to build at once. Set open when the detail needs attention first. | record goldens, Original paste |
| JournalMetric | Show a changing target with its unit. Supply formatted strings in display order. | gallery, 32.5 kg |
| JournalSourceRow | Link a result to the record behind it. Include the date or another identifying detail. | gallery, Last time |
| JournalNotice | Explain loading, empty, success, warning or error states inline. The component supplies the status word. | gallery, all five statuses |
| JournalDialogError | Explain a refused action below the fields of a dialog. It scrolls into sight, so the reason is never below the fold. | gym-problem goldens |
| JournalProgress | Show work under way, with a label that a screen reader announces. | — |
| JournalFooter | Put a primary action in Scaffold.bottomNavigationBar. It handles the keyboard inset. Set busy while saving to prevent duplicate submissions. Put the result in notice and a quieter way out in secondary. | gallery, Save and Save changes |
| showJournalConfirmation | Ask for a decision with a concrete verb. Only true confirms. Keep timed workout confirmation separate. | dialog, Save routine |
| showJournalChoice | Ask for one of several choices, such as Skip this version, Later or Download. The last choice is the filled action. | disconnect goldens |
| showJournalDialog | Show a form or any other dialog of your own. It takes its colors from the page, not from the header that opened it. It opens at once when the system's animations are off, as every helper here does. | — |
| showJournalSheet | Present a short, scrollable chooser. Return the choice through Navigator.pop. | sheet, Choose a station |
| JournalBanner | Keep a dismissible condition such as offline mode visible above the content. | gallery, Offline |
| showJournalFeedback | Acknowledge a completed action briefly. | feedback, Workout finished |
| journalFailure | Report an action that failed after its screen may have closed. It stays until the reader closes it. Take it before the work starts. | — |

## Motion

Take durations from journalDuration and route styles from journalAnimation, both
in [journal_motion.dart](../../../lib/journal_motion.dart). They are zero when
the system's animations are off. JournalMotion wraps the app and does the same
for MaterialPageRoute and ripples. Progress indicators keep moving, because
they show a state.

## Visual checks

[The fixture](../../../test/journal_harness.dart) fixes the date and sample
records, loads bundled fonts and waits for the nib image. The [golden test](../../../test/journal_golden_test.dart)
captures each case in both appearances at 400 dp and at 320 dp with 200% text.
The tall viewport keeps the full gallery visible. The [widget tests](../../../test/journal_components_test.dart)
exercise the keyboard inset, traversal, semantics, contrast and reduced motion.

[The surfaces](../../../test/surfaces.dart) open every page, dialog and sheet
at 320 dp with 200% text. Add a new one there. The [surface goldens](../../../test/surface_golden_test.dart)
capture each in both appearances, and the [layout test](../../../test/surface_layout_test.dart)
fails on cut text, broken words, low contrast and small or unnamed targets on
every platform.

On Linux with Flutter 3.50.1, regenerate only after reviewing a design change.

```sh
flutter test --update-goldens test/journal_golden_test.dart
flutter test --update-goldens test/records_golden_test.dart
flutter test --update-goldens test/supporting_golden_test.dart
flutter test --update-goldens test/surface_golden_test.dart
flutter test
```

Inspect the PNG diff under test/goldens/journal before committing. On macOS
run `flutter test --exclude-tags golden`.
