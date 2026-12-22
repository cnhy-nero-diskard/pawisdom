# Journal components

Use [journalTheme](../../../lib/journal_theme.dart) at the app root and import
[journal_components.dart](../../../lib/journal_components.dart) in screens.
Use the nearest theme so an open route follows system brightness. Keep 16 dp
page gutters and use multiples of 4 dp for gaps.

| Component | When to use it | Harness case |
| --- | --- | --- |
| JournalHeader | Identify the journal or current task with the nib and a short heading. | gallery, Pawisdom |
| JournalField | Collect a value with a persistent label. Pass the controller owned by the screen and a useful validation message. | gallery, Note |
| JournalRow | Offer a choice. Set selected for the current item or pass a null callback when unavailable. | gallery, Tower B and C |
| JournalHeading | Name a section of a scrolling page. Screen readers can jump between them. | history goldens, day headings |
| JournalEntry | List a record or result that opens another page. Set expanded for a group that opens in place, and badge for a short result beside the title. | history goldens, timeline |
| JournalDisclosure | Keep supporting detail behind its summary, on a page short enough to build at once. | record goldens, Original paste |
| JournalMetric | Show a changing target with its unit. Supply formatted strings in display order. | gallery, 32.5 kg |
| JournalSourceRow | Link a result to the record behind it. Include the date or another identifying detail. | gallery, Last time |
| JournalNotice | Explain loading, empty, success, warning or error states inline. The component supplies the status word. | gallery, all five statuses |
| JournalFooter | Put a primary action in Scaffold.bottomNavigationBar. It handles the keyboard inset. Set busy while saving to prevent duplicate submissions. | gallery, Save and Save changes |
| showJournalConfirmation | Ask for a decision with a concrete verb. Only true confirms. Keep timed workout confirmation separate. | dialog, Save routine |
| showJournalSheet | Present a short, scrollable chooser. Return the choice through Navigator.pop. | sheet, Choose a station |
| JournalBanner | Keep a dismissible condition such as offline mode visible above the content. | gallery, Offline |
| showJournalFeedback | Acknowledge a completed action briefly. Keep errors requiring action on screen with a notice. | feedback, Workout finished |

## Visual checks

[The fixture](../../../test/journal_harness.dart) fixes the date and sample
records, loads bundled fonts and waits for the nib image. The [golden test](../../../test/journal_golden_test.dart)
captures each case in both appearances at 400 dp and at 320 dp with 200% text.
The tall viewport keeps the full gallery visible. The [widget tests](../../../test/journal_components_test.dart)
exercise the keyboard inset, traversal, semantics, contrast and reduced motion.

On Linux with Flutter 3.50.1, regenerate only after reviewing a design change.

```sh
flutter test --update-goldens test/journal_golden_test.dart
flutter test --update-goldens test/records_golden_test.dart
flutter test
```

Inspect the PNG diff under test/goldens/journal before committing. On macOS
run `flutter test --exclude-tags golden`.
