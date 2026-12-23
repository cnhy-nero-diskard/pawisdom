import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/history_progress.dart';
import 'package:pawisdom/journal_components.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  test('requires the same resolved setup and uses only recorded sets for increases', () {
    final item = {
      'exercise': 'Cable raise',
      'station': 'Tower B',
      'attachment': 'wrist handles',
    };
    Json session(String id, String note, int t) {
      final lines = [
        {'id': 'line', 'revision': 1, 'text': note},
      ];
      return {
        'id': id,
        'date': Timestamp(t, 0),
        'lines': lines,
        'annotations': annotateLines(lines, defaultRules, {}),
      };
    }

    final records = [
      session('old', 'Cable raise tower B wrist handles 10kg 12rps (easy)', 1),
      session(
        'latest',
        'Cable raise tower B wrist handles 10kg 13rps (easy)',
        2,
      ),
      session('other', 'Cable raise tower A wrist handles 40kg 15rps', 3),
      session('unknown', 'Cable raise 45kg 15rps', 4),
      session('rope', 'Cable raise tower B rope 40kg 15rps', 5),
    ];
    final rows = comparableResults(records, item);
    expect(rows.map((r) => r['session']), ['latest', 'old']);
    final next = progression(rows, {'increment': 2.5, 'unit': 'kg'});
    expect(next['targets'][0]['weight'], 12.5);
    expect(rows.first['sets'][0]['weight'], 10);
    final rep = progression(rows, null);
    expect(rep['targets'].last['reps'], 14);
    final withRecovery = comparableResults([
      ...records,
      {'kind': 'recovery', 'parent': 'latest', 'original': 'soreness'},
    ], item);
    expect(progression(withRecovery, null)['increase'], isNull);
    expect(comparableResults(records, {...item, 'station': ''}), isEmpty);
    final eased = easeRemaining(List<Json>.from(next['targets']), 1)!;
    expect(eased[0], next['targets'][0]);
    expect(eased[1]['reps'], 12);
    expect(eased[2], next['targets'][2]);
  });

  setUpAll(loadJournalFonts);

  List<Json> sets(num weight, List<int> reps) => [
    for (final r in reps) {'weight': weight, 'unit': 'kg', 'reps': r},
  ];
  String? change(List<Json> current, List<Json> earlier) => changeSummary([
    {'sets': current},
    {'sets': earlier},
  ]);

  test('sums a rep change, and names what reps alone cannot show', () {
    expect(
      changeSummary([
        {
          'sets': sets(10, [12]),
        },
      ]),
      isNull,
    );
    expect(change(sets(10, [13, 12]), sets(10, [12, 12])), '+1 rep');
    expect(change(sets(10, [13, 13]), sets(10, [12, 12])), '+2 reps');
    expect(change(sets(10, [11]), sets(10, [12])), '-1 rep');
    expect(change(sets(10, [13, 11]), sets(10, [12, 12])), 'Mixed reps');
    expect(change(sets(10, [12]), sets(10, [12])), 'Same reps');
    expect(change(sets(10, [12, 12, 12]), sets(10, [12, 12])), '+1 set');
    expect(change(sets(10, [12, 12]), sets(10, [12, 12, 12])), '-1 set');
    expect(change(sets(12.5, [10]), sets(10, [12])), 'New load');
    // A matching set still counts when another set has a new load.
    expect(
      change([
        ...sets(10, [13]),
        ...sets(12, [8]),
      ], sets(10, [12, 12])),
      '+1 rep',
    );
    expect(repChanges(sets(10, [13]), sets(10, [12])), [
      'Set 1 · +1 rep at 10 kg',
    ]);
  });

  test('compares matching setup lines once per workout', () {
    Json session(String id, int date, String secondLine) => workout(
      id,
      'Cable raise tower B 10kg 12,12rps\n'
      'Cable raise tower B $secondLine',
      day(date),
    );

    final single = liftingProgress([session('only', 20, '15kg 8,8rps')])
        .single
        .results;
    expect(single.map((r) => r['session']), ['only']);
    expect(changeSummary(single), isNull);

    final same = liftingProgress([
      session('latest', 20, '15kg 8,8rps'),
      session('previous', 13, '15kg 8,8rps'),
    ]).single.results;
    expect(same.map((r) => r['session']), ['latest', 'previous']);
    expect(changeSummary(same), 'Same reps');

    final improved = liftingProgress([
      session('latest', 20, '15kg 10,10rps'),
      session('previous', 13, '15kg 8,8rps'),
    ]).single.results;
    expect(changeSummary(improved), '+4 reps');
    expect(repChanges(improved.first['sets'], improved.last['sets']), [
      'Set 3 · +2 reps at 15 kg',
      'Set 4 · +2 reps at 15 kg',
    ]);
  });

  testWidgets('consecutive-day weigh-ins do not repeat the middle date', (
    t,
  ) async {
    await openShell(
      t,
      reads([weighIn(71, day(20, hour: 7)), weighIn(70, day(19, hour: 7))]),
      tab: 'Progress',
      height: 1200,
    );
    final chart = find.descendant(
      of: find.byType(WeightTrend),
      matching: find.byType(CustomPaint),
    );
    final painter = t.widget<CustomPaint>(chart).painter!;
    final canvas = TestRecordingCanvas();
    painter.paint(canvas, t.getSize(chart));
    expect(
      canvas.invocations
          .where((call) => call.invocation.memberName == #drawParagraph)
          .length,
      axisTicks(70, 71, 4).length + 2,
    );
  });

  test('axis steps are round and enclose the readings', () {
    List<String> ticks(double low, double high, int steps) => [
      for (final t in axisTicks(low, high, steps)) t.toStringAsFixed(1),
    ];
    expect(ticks(72.4, 73.9, 4), ['72.0', '72.5', '73.0', '73.5', '74.0']);
    expect(ticks(72.4, 73.9, 2), ['72.0', '73.0', '74.0']);
    expect(ticks(70, 70, 4), ['69.9', '70.0', '70.1']);
    expect(ticks(60, 140, 4), ['60.0', '80.0', '100.0', '120.0', '140.0']);
  });

  test('groups each setup once and leaves out unlike or missing data', () {
    final lifts = liftingProgress([
      ...liftNotes(),
      workout('no weight', 'Cable raise tower C 12rps', day(19)),
      workout('undated', 'Cable raise tower D 10kg 12rps', null),
    ]);
    expect(
      [
        for (final lift in lifts)
          [
            lift.results.first['station'].toString().toLowerCase(),
            for (final r in lift.results) r['session'],
          ],
      ],
      [
        // "Cable tower B" and "Tower B" are the same station.
        ['tower b', 'lifts-3', 'lifts-2', 'lifts-1'],
        ['tower a', 'lifts-3', 'lifts-2'],
      ],
    );
    expect(lifts.map((l) => changeSummary(l.results)), ['+1 rep', 'New load']);
  });

  final store = MemoryStore([...liftNotes(), ...manyWeighIns(8)]);
  Future<void> openProgress(WidgetTester t) => openShell(
    t,
    reads([...liftNotes(), ...manyWeighIns(8)]),
    tab: 'Progress',
    store: store,
    height: 1200,
  );

  testWidgets('a setup opens its dated results, which open their records', (
    t,
  ) async {
    await openProgress(t);
    final group = find.widgetWithText(JournalEntry, '+1 rep');
    expect(find.textContaining('13, 12, 12'), findsNothing);
    await t.tap(group);
    await t.pumpAndSettle();
    expect(find.text('10 kg × 13, 12, 12'), findsOne);
    expect(find.textContaining('Set 1 · +1 rep at 10 kg'), findsOne);
    expect(find.textContaining('Set 3 · +2 reps at 10 kg'), findsOne);
    expect(find.textContaining('40 kg'), findsNothing);

    await t.tap(find.text('10 kg × 12, 12, 10'));
    await t.pumpAndSettle();
    expect(find.text('Sunday, December 6, 2026 · Workout note'), findsOne);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('10 kg × 12, 12, 10'), findsOne);

    await t.tap(group);
    await t.pumpAndSettle();
    expect(find.text('10 kg × 13, 12, 12'), findsNothing);
  });

  testWidgets(
    'same-setup lines compare across workouts in the badge and rows',
    (t) async {
      await openShell(
        t,
        reads([
          workout(
            'latest',
            'Cable raise tower B 10kg 12,12rps\n'
                'Cable raise tower B 15kg 10,10rps',
            day(20),
          ),
          workout(
            'previous',
            'Cable raise tower B 10kg 12,12rps\n'
                'Cable raise tower B 15kg 8,8rps',
            day(13),
          ),
        ]),
        tab: 'Progress',
        height: 1200,
      );
      final group = find.widgetWithText(JournalEntry, '+4 reps');
      expect(group, findsOne);
      await t.tap(group);
      await t.pumpAndSettle();
      expect(find.text('10 kg × 12, 12  ·  15 kg × 10, 10'), findsOne);
      expect(find.text('10 kg × 12, 12  ·  15 kg × 8, 8'), findsOne);
      expect(find.textContaining('Set 3 · +2 reps at 15 kg'), findsOne);
      expect(find.textContaining('Set 4 · +2 reps at 15 kg'), findsOne);
    },
  );

  testWidgets(
    'line order survives unordered annotations in progress and plans',
    (t) async {
      final note =
          'Cable raise tower B 10kg 12,12rps\n'
          'Cable raise tower B 10kg 8,8rps\n'
          'Cable raise tower B 15kg 8,8rps';
      Json reverseAnnotations(Json doc) => {
        ...doc,
        'annotations': Map.fromEntries(
          (doc['annotations'] as Map).entries.toList().reversed,
        ),
      };
      final latest = reverseAnnotations(workout('latest', note, day(20)));
      final previous = workout('previous', note, day(13));
      final history = liftingProgress([latest, previous]).single.results;

      expect(changeSummary(history), 'Same reps');
      expect(progression(history, null)['targets'], [
        {'weight': 10, 'unit': 'kg', 'reps': 12},
        {'weight': 10, 'unit': 'kg', 'reps': 12},
        {'weight': 10, 'unit': 'kg', 'reps': 8},
        {'weight': 10, 'unit': 'kg', 'reps': 8},
        {'weight': 15, 'unit': 'kg', 'reps': 8},
        {'weight': 15, 'unit': 'kg', 'reps': 8},
      ]);

      await openShell(
        t,
        reads([latest, previous]),
        tab: 'Progress',
        height: 1200,
      );
      await t.tap(find.widgetWithText(JournalEntry, 'Same reps'));
      await t.pumpAndSettle();
      expect(
        find.text('10 kg × 12, 12, 8, 8  ·  15 kg × 8, 8'),
        findsNWidgets(2),
      );
    },
  );

  test('matching unresolved lines suppress the set-count change badge', () {
    final history = liftingProgress([
      workout(
        'latest',
        'Cable raise tower B 10kg 12,12rps\n'
            'Cable raise tower B 8,8rps',
        day(20),
      ),
      workout(
        'previous',
        'Cable raise tower B 10kg 12,12rps\n'
            'Cable raise tower B 15kg 8,8rps',
        day(13),
      ),
    ]).single.results;

    expect(history.first['sets'], hasLength(2));
    expect(history.last['sets'], hasLength(4));
    expect(changeSummary(history), isNull);
  });

  testWidgets('expanded rows omit rep changes across unresolved lines', (
    t,
  ) async {
    await openShell(
      t,
      reads([
        workout(
          'latest',
          'Cable raise tower B 12,12rps\n'
              'Cable raise tower B 10kg 8,8rps',
          day(20),
        ),
        workout(
          'previous',
          'Cable raise tower B 10kg 12,12rps\n'
              'Cable raise tower B 10kg 8,8rps',
          day(13),
        ),
      ]),
      tab: 'Progress',
      height: 1200,
    );

    await t.tap(find.widgetWithText(JournalEntry, 'Cable raise'));
    await t.pumpAndSettle();

    expect(find.text('10 kg × 8, 8'), findsOne);
    expect(find.textContaining('Set 1 · -4 reps at 10 kg'), findsNothing);
    expect(find.textContaining('Set 2 · -4 reps at 10 kg'), findsNothing);
  });

  testWidgets('an open group stays open when new records arrive', (t) async {
    final records = [...liftNotes(), ...manyWeighIns(2)];
    Widget page(List<Json> records) => MaterialApp(
      theme: Theme.of(t.element(find.byType(JournalHeader))).copyWith(),
      home: Scaffold(
        body: HistoryProgress(
          store: store,
          onToday: () {},
          records: [for (final r in records) record(r)],
        ),
      ),
    );
    await openProgress(t);
    final first = page(records);
    final next = page([
      workout('lifts-4', 'Cable raise tower B 10kg 14,12,12rps', day(21)),
      ...records,
    ]);
    await t.pumpWidget(first);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(JournalEntry, '+1 rep'));
    await t.pumpAndSettle();
    await t.pumpWidget(next);
    await t.pumpAndSettle();
    expect(find.text('10 kg × 14, 12, 12'), findsOne);
  });

  testWidgets('a screen reader hears weight, trend and groups in order', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await openProgress(t);
    List<String> spoken() => [
      // An entry merges its title, detail and badge into one node.
      for (final node in t.semantics.simulatedAccessibilityTraversal().map(
        (node) => node.getSemanticsData(),
      ))
        if (node.label.isNotEmpty)
          [
            node.label.replaceAll('\n', ', '),
            switch (node.flagsCollection.isExpanded.toBoolOrNull()) {
              true => 'expanded',
              false => 'collapsed',
              null => null,
            },
          ].nonNulls.join(', '),
    ];
    const summary = [
      'Progress',
      'Body weight',
      '72.4 kg',
      'Latest · Dec 20, 2026',
      'Body weight trend. Latest 72.4 kg. Range 72.4 kg to 72.84 kg. '
          'Down 0.44 kg since Dec 6, 2026.',
    ];
    const tabs = ['Today', 'History', 'Progress', 'Profile'];
    expect(spoken(), [
      ...summary,
      '8 weigh-ins, Original values and units, collapsed',
      'Lifting progress',
      'Cable raise, tower B, Latest change: +1 rep, collapsed',
      'Cable raise, tower A, Latest change: New load, collapsed',
      ...tabs,
    ]);

    await t.tap(find.text('8 weigh-ins'));
    await t.pumpAndSettle();
    final weights = spoken();
    expect(weights.sublist(0, 8), [
      ...summary,
      '8 weigh-ins, Original values and units, expanded',
      '72.4 kg, Dec 20, 2026',
      '72.72 kg, Dec 18, 2026',
    ]);
    await t.tap(find.text('8 weigh-ins'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(JournalEntry, 'New load'));
    await t.pumpAndSettle();
    expect(spoken().skip(7), [
      'Cable raise, tower B, Latest change: +1 rep, collapsed',
      'Cable raise, tower A, Latest change: New load, expanded',
      '40 kg × 15, 15, 15, Dec 20, 2026',
      '35 kg × 15, 15, 15, Dec 13, 2026',
      ...tabs,
    ]);
    semantics.dispose();
  });
}
