import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/import_notes.dart';
import 'package:pawisdom/journal_components.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

const paste =
    '2026-12-20\nBench press 60kg 8,8,7\nSeated row 30kg 12,12\n\nSquats 80kg 5,5,5';

void main() {
  setUpAll(loadJournalFonts);
  late MemoryStore store;
  setUp(() => store = MemoryStore());

  Iterable<String> saved() => store.writes.where((w) => w.contains('session'));
  bool enabled(WidgetTester t, String label) => t
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  Future<void> tap(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label).first);
    await t.tap(find.text(label).first);
    await t.pumpAndSettle();
  }

  Future<void> preview(
    WidgetTester t, {
    String notes = paste,
    bool narrow = false,
    double width = 400,
    double height = 2400,
  }) async {
    await showScreen(
      t,
      HistoricalImport(key: UniqueKey(), store: store),
      narrow: narrow,
      width: width,
      height: height,
    );
    await t.enterText(find.byType(TextField), notes);
    await tap(t, 'Preview sessions');
  }

  testWidgets('shows each source line above what was read from it', (t) async {
    await preview(t);
    expect(find.byType(JournalHeading), findsNWidgets(2));
    final source = t.getTopLeft(find.text('Bench press 60kg 8,8,7')).dy;
    final reading = t.getTopLeft(find.text('Bench press')).dy;
    expect(source, lessThan(reading));
    expect(find.textContaining('60 kg × 8, 8, 7'), findsOne);
    expect(find.widgetWithText(TextFormField, '2026-12-20'), findsOne);
  });

  testWidgets('saves the undated session without a date', (t) async {
    await preview(t);
    await tap(t, 'Approve 2 sessions');
    expect(find.text('Success · 2 sessions saved'), findsOne);
    final records = [for (final path in saved().toSet()) store.docs[path]!];
    expect(records, hasLength(2));
    final undated = records.singleWhere((r) => r['date'] == null);
    expect(undated['original'], 'Squats 80kg 5,5,5');
    expect(undated['sourceOrder'], 2);
    expect(undated['sourceNote'], paste);
  });

  testWidgets('names how many sessions it saves, and saves only those', (
    t,
  ) async {
    await preview(t);
    await t.tap(find.byType(Checkbox).last);
    await t.pumpAndSettle();
    expect(find.text('Approve 1 session'), findsOne);
    await t.tap(find.byType(Checkbox).first);
    await t.pumpAndSettle();
    expect(enabled(t, 'Approve 0 sessions'), isFalse);
    await t.tap(find.byType(Checkbox).first);
    await t.pumpAndSettle();
    await tap(t, 'Approve 1 session');
    expect(find.text('Success · 1 session saved'), findsOne);
    expect(saved().toSet(), hasLength(1));
  });

  testWidgets('an unreadable date is marked and saves nothing', (t) async {
    const problem = 'Use a valid YYYY-MM-DD date or leave it blank.';
    await preview(t);
    final date = find.byType(TextFormField).last;
    await t.enterText(date, '2026-13-02');
    await t.pumpAndSettle();
    expect(find.text(problem), findsNothing);
    await tap(t, 'Approve 2 sessions');
    expect(find.descendant(of: date, matching: find.text(problem)), findsOne);
    expect(find.text(problem), findsOne);
    expect(saved(), isEmpty);
    await t.enterText(date, '');
    await t.pumpAndSettle();
    expect(find.text(problem), findsNothing);
    await tap(t, 'Approve 2 sessions');
    expect(find.text('Success · 2 sessions saved'), findsOne);
  });

  testWidgets(
    'recalculates dates after exclusion and clears them for save and next import',
    (t) async {
      await preview(t);
      await t.enterText(find.byType(TextFormField).last, '2026-13-02');
      await tap(t, 'Approve 2 sessions');
      expect(find.textContaining('Correct the dates marked above'), findsOne);

      await t.tap(find.byType(Checkbox).last);
      await t.pumpAndSettle();
      expect(
        find.textContaining('Correct the dates marked above'),
        findsNothing,
      );

      store.interrupt = (path) =>
          path.startsWith('sessions/') ? 'offline' : null;
      await tap(t, 'Approve 1 session');
      expect(find.textContaining('Error · Save interrupted.'), findsOne);
      expect(
        find.textContaining('Correct the dates marked above'),
        findsNothing,
      );

      store.interrupt = null;
      await tap(t, 'Approve 1 session');
      expect(find.text('Success · 1 session saved'), findsOne);
      await tap(t, 'Start another import');
      await t.enterText(
        find.byType(TextField),
        '2026-12-21\nBench press 60kg 8',
      );
      await tap(t, 'Preview sessions');
      expect(
        find.textContaining('Correct the dates marked above'),
        findsNothing,
      );
    },
  );

  testWidgets('merging an invalid-date session clears its date warning', (
    t,
  ) async {
    await preview(t);
    await t.enterText(find.byType(TextFormField).last, '2026-13-02');
    await tap(t, 'Approve 2 sessions');
    expect(find.textContaining('Correct the dates marked above'), findsOne);

    await tap(t, 'Merge with previous session');
    expect(find.text('Approve 1 session'), findsOne);
    expect(find.textContaining('Correct the dates marked above'), findsNothing);
    expect(
      find.text('Use a valid YYYY-MM-DD date or leave it blank.'),
      findsNothing,
    );
    await tap(t, 'Approve 1 session');
    expect(find.text('Success · 1 session saved'), findsOne);
  });

  Future<void> checkKeyboardLayout(
    WidgetTester t, {
    required double width,
    required double height,
    required double keyboard,
    bool narrow = false,
  }) async {
    await preview(t, width: width, height: height, narrow: narrow);
    final date = find.byType(TextFormField).first;
    await t.ensureVisible(date);
    await t.tap(date);
    await t.showKeyboard(date);
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    await t.pumpAndSettle();
    expect(date.hitTestable(), findsOne);
    expect(t.getRect(date).bottom, lessThanOrEqualTo(height - keyboard));

    final approve = find.text('Approve 2 sessions');
    await t.scrollUntilVisible(
      approve,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(approve.hitTestable(), findsOne);
    expect(t.takeException(), isNull);
  }

  testWidgets('keeps the date field and action reachable in landscape', (
    t,
  ) async {
    await checkKeyboardLayout(t, width: 800, height: 360, keyboard: 200);
  });

  testWidgets('keeps the date field and action reachable at 200% text', (
    t,
  ) async {
    await checkKeyboardLayout(
      t,
      width: 320,
      height: 640,
      keyboard: 260,
      narrow: true,
    );
  });

  testWidgets('splits a session at a line and merges it back', (t) async {
    await preview(t);
    await tap(t, 'Split session here');
    expect(find.text('Approve 3 sessions'), findsOne);
    await tap(t, 'Merge with previous session');
    expect(find.text('Approve 2 sessions'), findsOne);
  });

  testWidgets('a corrected line keeps its source text', (t) async {
    await preview(t);
    await t.tap(find.byTooltip('Review row').first);
    await t.pumpAndSettle();
    final exercise = find.widgetWithText(TextFormField, 'Bench press');
    await t.enterText(exercise, 'Incline bench press');
    await t.tap(find.byType(FilledButton).last);
    await t.pumpAndSettle();
    expect(find.text('Incline bench press'), findsOne);
    expect(find.text('Bench press 60kg 8,8,7'), findsOne);
  });

  testWidgets('an interrupted save resumes the same sessions', (t) async {
    await preview(t);
    var attempts = 0;
    store.interrupt = (path) =>
        path.contains('session') && ++attempts == 2 ? 'offline' : null;
    await tap(t, 'Approve 2 sessions');
    expect(find.textContaining('Error · Save interrupted.'), findsOne);
    final first = saved().single;

    // The preview survives leaving the screen, and keeps its record IDs.
    store.interrupt = null;
    await showScreen(
      t,
      HistoricalImport(key: UniqueKey(), store: store),
      height: 2400,
    );
    await tap(t, 'Approve 2 sessions');
    expect(find.text('Success · 2 sessions saved'), findsOne);
    expect(saved().toSet(), hasLength(2));
    expect(saved().where((w) => w == first), hasLength(2));
  });

  testWidgets('fits a narrow screen with large text', (t) async {
    await showScreen(t, HistoricalImport(store: store), narrow: true);
    await t.enterText(find.byType(TextField), paste);
    await tap(t, 'Preview sessions');
    await t.drag(find.byType(ListView), const Offset(0, -4000));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
