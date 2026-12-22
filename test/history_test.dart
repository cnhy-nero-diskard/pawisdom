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
}
