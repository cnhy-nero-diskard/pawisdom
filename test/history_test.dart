import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/history.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/progress.dart';
import 'package:pawisdom/session_records.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  test('compares reps for matching loads and retains mixed weight units', () {
    final before = [
      {'weight': 10, 'unit': 'kg', 'reps': 10},
      {'weight': 20, 'unit': 'kg', 'reps': 8},
    ];
    final after = [
      {'weight': 10, 'unit': 'kg', 'reps': 12},
      {'weight': 30, 'unit': 'kg', 'reps': 7},
    ];
    expect(repChanges(after, before), ['Set 1 · +2 reps at 10 kg']);
    expect(kilograms(154.32358, 'lb'), closeTo(kilograms(70, 'kg'), .001));
  });

  setUpAll(loadJournalFonts);

  testWidgets('groups entries under their day and lists undated ones last', (
    t,
  ) async {
    await openShell(t, () => Stream.value(mixedRecords()), tab: 'History');
    final labels = [
      for (final widget in t.widgetList(
        find.byWidgetPredicate((w) => w is JournalHeading || w is JournalEntry),
      ))
        switch (widget) {
          JournalHeading(:final text) => '# $text',
          JournalEntry(:final title, :final detail) =>
            '${title.split('\n').first} | $detail',
          _ => '',
        },
    ];
    expect(labels, [
      '# Sunday, December 20, 2026',
      'Bench press 60kg 8rps | Workout note · waiting to sync',
      '72.4 kg | Arboleaf',
      '# Saturday, December 19, 2026',
      'Pickleball | Health Connect · 75 min',
      'Shoulders feel good | Recovery note',
      '# Friday, December 18, 2026',
      'Seated row tower A 40kg 10rps | Workout note',
      '# Undated',
      'Old squats 1 | Historical note',
      'Old squats 2 | Historical note',
    ]);
    final heading = t.getSemantics(find.text('Undated'));
    expect(heading.flagsCollection.isHeader, isTrue);
  });

  testWidgets('a long timeline only builds the rows in view', (t) async {
    await openShell(t, () => Stream.value(longRecords(500)), tab: 'History');
    expect(find.byType(TimelineEntry).evaluate().length, lessThan(30));
    await t.fling(
      find.byKey(const PageStorageKey('history')),
      const Offset(0, -600),
      8000,
    );
    await t.pumpAndSettle();
    expect(find.text('Session 0 at 11'), findsNothing);
    expect(find.byType(TimelineEntry).evaluate().length, lessThan(30));
  });

  testWidgets('loading, empty and failed reads differ, and Retry reads again', (
    t,
  ) async {
    final reads = <StreamController<List<SessionRecord>>>[];
    await openShell(
      t,
      () {
        reads.add(StreamController());
        return reads.last.stream;
      },
      tab: 'History',
      settle: false,
    );
    expect(find.text('Loading · History'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    reads.last.addError('unavailable');
    await t.pumpAndSettle();
    expect(
      find.textContaining('Error · History could not be loaded'),
      findsOneWidget,
    );
    expect(find.textContaining('No entries'), findsNothing);
    expect(find.text('Go to Today'), findsNothing);

    await t.tap(find.text('Retry'));
    await t.pump();
    await t.pump();
    expect(reads, hasLength(2));
    expect(find.text('Loading · History'), findsOneWidget);
    expect(find.textContaining('Error'), findsNothing);

    reads.last.add(mixedRecords());
    await t.pumpAndSettle();
    expect(find.text('Pickleball'), findsOneWidget);

    reads.last.add([]);
    await t.pumpAndSettle();
    expect(
      find.text('No entries · Finish a workout on Today to see it here.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a failed read reaches Progress too', (t) async {
    await openShell(t, () => Stream.error('unavailable'), tab: 'Progress');
    expect(
      find.textContaining('Error · Progress could not be loaded'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('an empty Progress says which sets it compares', (t) async {
    final notice = find.text(
      'No entries · Import weigh-ins, or log sets with a weight, reps and '
      'station.',
    );
    Future<void> open(String note) => openShell(
      t,
      () => Stream.value([record(workout('a', note, day(20)))]),
      tab: 'Progress',
    );
    // Sets without a station can't be compared.
    await open('Row 40kg 10,10,8rps');
    expect(notice, findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open('Row Tower B 40kg 10,10,8rps');
    expect(notice, findsNothing);
    expect(find.text('Lifting progress'), findsOneWidget);
  });

  testWidgets('timeline entries fit a narrow screen with large text', (
    t,
  ) async {
    await openShell(
      t,
      () => Stream.value(mixedRecords()),
      tab: 'History',
      narrow: true,
    );
    expect(t.takeException(), isNull);
  });

  Future<void> press(WidgetTester t, String label) async {
    final target = find.text(label);
    // Rows below the page are not built yet.
    if (target.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets('a workout keeps its source beside what was read from it', (
    t,
  ) async {
    final store = MemoryStore([fullWorkout, soreness]);
    await openRecord(t, store, 'full');
    expect(find.text('Sunday, December 20, 2026 · Workout note'), findsOne);
    expect(
      t.widget<SelectableText>(find.byType(SelectableText)).data,
      fullWorkout['original'],
    );
    expect(find.textContaining('60 kg × 8, 8, 7'), findsOne);
    expect(find.text('Reviewed'), findsNothing);

    await press(t, 'Bench press barbell');
    expect(find.text('Set 1 · 60 kg × 8 (from your note)'), findsOne);
    await press(t, 'Original paste');
    expect(find.text(fullWorkout['sourceNote']), findsOne);
    await press(t, 'Original paste');
    expect(find.text(fullWorkout['sourceNote']), findsNothing);

    await t.scrollUntilVisible(
      find.text('Shoulders feel good'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Elliptical · 20 min'), findsOne);
    expect(find.text('After workout · Easy · Shoulders tight'), findsOne);
    await press(t, 'Shoulders feel good');
    await press(t, 'Open linked workout');
    expect(find.text('Sunday, December 20, 2026 · Workout note'), findsOne);
    expect(store.writes, isEmpty);
  });

  testWidgets('cancelling any action leaves the record unchanged', (t) async {
    final store = MemoryStore([fullWorkout, pickleball]);
    await openRecord(t, store, 'full');
    await press(t, 'Bench press barbell');
    await press(t, 'Review with current rules');
    await t.enterText(find.byType(TextFormField).first, 'Other lift');
    await press(t, 'Cancel');
    await press(t, 'Add recovery note');
    await t.enterText(find.byType(TextField), 'Sore');
    await press(t, 'Cancel');

    await openRecord(t, store, 'pickleball');
    await press(t, 'Edit activity label');
    await t.enterText(find.byType(TextFormField), 'Tennis');
    await press(t, 'Cancel');
    expect(find.text('Pickleball'), findsOne);
    await press(t, 'Remove connected workout');
    expect(find.text('Future refreshes will skip this record.'), findsOne);
    await press(t, 'Cancel');
    expect(find.text('Pickleball'), findsOne);

    expect(store.writes, isEmpty);
    expect(store.docs['sessions/full'], same(fullWorkout));
    expect(store.docs['sessions/pickleball'], same(pickleball));
  });

  testWidgets('relabeling and recovery notes add to a record', (t) async {
    final store = MemoryStore([fullWorkout, pickleball]);
    await openRecord(t, store, 'pickleball');
    await press(t, 'Edit activity label');
    await t.enterText(find.byType(TextFormField), 'Tennis');
    await press(t, 'Save');
    expect(find.text('Tennis'), findsOne);
    expect(store.docs['sessions/pickleball'], {
      ...pickleball,
      'label': 'Tennis',
      'editedLabel': 'Tennis',
    });

    await openRecord(t, store, 'full');
    await press(t, 'Add recovery note');
    await t.enterText(find.byType(TextField), 'Sore');
    await press(t, 'Save');
    expect(find.text('Sore'), findsOne);
    expect(store.docs['sessions/full'], same(fullWorkout));
  });

  testWidgets('heart-rate samples open on demand in time order', (t) async {
    final store = MemoryStore([pickleball]);
    int at(int second) =>
        DateTime(2026, 12, 19, 18, 0, second).millisecondsSinceEpoch;
    for (final (chunk, second, bpm) in [('1', 9, 164), ('0', 5, 98)]) {
      store.docs['sessions/pickleball/pulse/$chunk'] = {
        'samples': [
          {'at': at(second), 'bpm': bpm},
        ],
      };
    }
    await openRecord(t, store, 'pickleball');
    expect(find.textContaining('98 BPM'), findsNothing);
    await press(t, '98–164 BPM');
    expect(
      t.getTopLeft(find.text('18:00:05 · 98 BPM')).dy,
      lessThan(t.getTopLeft(find.text('18:00:09 · 164 BPM')).dy),
    );
  });

  testWidgets('an opened section stays open after scrolling past it', (
    t,
  ) async {
    final note = [
      for (final name in 'abcdefghijklmnopqrstuvwxyz'.split(''))
        'Press $name$name 10kg 12rps',
    ].join('\n');
    await openRecord(t, MemoryStore([workout('long', note, day(20))]), 'long');
    await press(t, 'Press aa');
    final source = find.text('Set 1 · 10 kg × 12 (from your note)');
    expect(source, findsOne);
    final page = find.byType(Scrollable).first;
    await t.fling(page, const Offset(0, -2000), 8000);
    await t.pumpAndSettle();
    expect(source, findsNothing);
    await t.fling(page, const Offset(0, 2000), 8000);
    await t.pumpAndSettle();
    expect(source, findsOne);
  });

  testWidgets('a weigh-in keeps its reported value and unit', (t) async {
    await openRecord(
      t,
      MemoryStore([weighIn(154.3, day(20), unit: 'lb')]),
      'weight-154.3-${day(20).seconds}',
    );
    expect(find.text('154.3 lb', findRichText: true), findsOne);
    expect(find.text('154.3 · lb'), findsOne);
  });

  testWidgets('a missing record says so', (t) async {
    await openRecord(t, MemoryStore(), 'gone');
    expect(find.textContaining('no longer available'), findsOne);
  });

  testWidgets('going back from a record keeps the reading position', (t) async {
    final records = longRecords(60);
    await openShell(
      t,
      () => Stream.value(records),
      tab: 'History',
      store: MemoryStore([for (final r in records) r.data]),
    );
    final list = find.byKey(const PageStorageKey('history'));
    await t.drag(list, const Offset(0, -3000));
    await t.pumpAndSettle();
    double offset() => t
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    final before = offset();
    expect(before, greaterThan(1000));
    await t.tap(find.byType(TimelineEntry).hitTestable().first);
    await t.pumpAndSettle();
    expect(find.text('Record detail'), findsOne);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Record detail'), findsNothing);
    expect(offset(), before);
  });

  testWidgets('record detail fits a narrow screen with large text', (t) async {
    final store = MemoryStore([fullWorkout, soreness, pickleball]);
    await openRecord(t, store, 'full', narrow: true);
    await press(t, 'Bench press barbell');
    await openRecord(t, store, 'pickleball', narrow: true);
    expect(t.takeException(), isNull);
  });
}
