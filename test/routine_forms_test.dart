import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/guidance.dart';
import 'package:pawisdom/gym.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/routine.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  testWidgets(
    'duplicate station and invalid step keep entries for correction',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: const Scaffold(),
        ),
      );
      final result = editStation(
        t.element(find.byType(Scaffold)),
        {'id': 'new'},
        stations: const [
          {'id': 'old', 'name': 'Tower B'},
        ],
      );
      await t.pumpAndSettle();
      Future<void> enter(int i, String value) async {
        final field = find.byType(TextFormField).at(i);
        await t.ensureVisible(field);
        await t.enterText(field, value);
      }

      Future<void> save() async {
        await t.tap(find.text('Save station'));
        await t.pumpAndSettle();
      }

      await enter(0, 'tower b');
      await enter(1, 'TB, east');
      await enter(2, 'wrist handles, rope');
      await enter(3, 'Cable row | pull');
      await enter(4, '-1');
      await save();
      expect(find.textContaining('positive increment'), findsOneWidget);
      await enter(4, '2.5');
      await save();
      expect(find.textContaining('already exists'), findsOneWidget);
      await enter(0, 'Tower C');
      await save();
      final station = (await result)!;
      expect(station['aliases'], ['TB', 'east']);
      expect(station['attachments'], ['wrist handles', 'rope']);
      expect(station['increment'], 2.5);
      expect(station['unit'], 'kg');
      expect(station['moves'].single['movement'], 'pull');
    },
  );
  testWidgets('long exercise and alias resolve in the preview at 320 dp', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const name = 'Single arm kneeling high cable row with neutral grip';
    const station = 'Cable tower by the windows on the east side of the gym';
    final gym = <Json>[
      {
        'name': station,
        'aliases': ['east'],
        'attachments': ['wrist handles', 'rope'],
        'moves': [],
      },
    ];
    final row = routineRows(
      '$name @ east / wrist handles',
      gym,
      () => '1',
    ).single;
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RoutineExercise(row: row, gym: gym),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final text in [name, station, 'wrist handles']) {
      expect(find.text(text), findsOneWidget);
    }
    await t.tap(find.text('wrist handles'));
    await t.pumpAndSettle();
    await t.tap(find.text('rope').last);
    await t.pumpAndSettle();
    expect(row['attachment'], 'rope');
    expect(t.takeException(), isNull);
  });

  testWidgets('a saved routine lists its exercises on separate lines', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var taps = 0;
    Future<void> show(int count) => t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: MediaQuery(
          data: MediaQueryData.fromView(t.view)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: RoutineCard(
                name: 'Push day',
                items: [
                  for (var i = 1; i <= count; i++)
                    {
                      'exercise': 'Exercise $i',
                      'station': i == 1 ? 'Tower B' : '',
                    },
                ],
                icon: Icons.chevron_right,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    await show(12);
    expect(find.text('12 exercises'), findsOneWidget);
    expect(find.text('Tower B'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Exercise 2')).dy,
      greaterThan(t.getBottomLeft(find.text('Exercise 1')).dy),
    );
    expect(find.text('Exercise 5'), findsNothing);
    expect(find.text('+ 8 more'), findsOneWidget);
    await t.tap(find.text('Push day'));
    expect(taps, 1);
    // One hidden exercise is shown instead of counted.
    await show(5);
    expect(find.text('Exercise 5'), findsOneWidget);
    expect(find.textContaining('more'), findsNothing);
    expect(t.takeException(), isNull);
  });

  group('a routine and its text', () {
    const gym = <Json>[
      {
        'id': 'b',
        'name': 'Tower B',
        'aliases': <String>[],
        'attachments': ['Wrist handles', 'Rope'],
        'moves': <Json>[],
      },
    ];
    const raise = {
      'id': '1',
      'exercise': 'Single-arm cable raise',
      'station': 'Tower B',
      'attachment': 'Wrist handles',
      'movement': 'shoulders',
    };
    const pushdown = {
      'id': '2',
      'exercise': 'Pushdown',
      'station': 'Tower B',
      'attachment': 'Rope',
      'movement': 'arms',
    };
    MemoryStore saved([String text = 'Cable raise\nPushdown']) =>
        MemoryStore()
          ..docs['routines/upper'] = {
            'name': 'Upper',
            'source': text,
            'items': [raise, pushdown],
          };
    Future<void> tap(WidgetTester t, String label) async {
      final target = find.text(label);
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> edit(WidgetTester t, MemoryStore store, String? text) async {
      await showScreen(
        t,
        RoutineEditor(store: store, gym: gym, browse: true),
        height: 2400,
      );
      await tap(t, 'Upper');
      if (text != null) {
        await t.enterText(find.byType(TextField).first, text);
        await t.pumpAndSettle();
      }
    }

    /// The saved exercises, without the ids that are new on every opening.
    List<Json> items(MemoryStore store) => [
      for (final item in store.docs['routines/upper']!['items'])
        {...item as Json}..remove('id'),
    ];
    Json bare(Map<String, String> item) => {...item}..remove('id');
    final facePull = {
      'exercise': 'Face pull',
      'station': '',
      'attachment': '',
      'movement': '',
    };

    for (final review in [false, true]) {
      testWidgets('an added line keeps the others when saved '
          '${review ? 'after' : 'without'} a review', (t) async {
        final store = saved();
        await edit(t, store, 'Cable raise\nPushdown\nFace pull');
        if (review) {
          await tap(t, 'Review exercises');
          expect(find.byType(RoutineExercise), findsNWidgets(3));
        }
        await tap(t, 'Save routine');
        expect(store.writes, ['routines/upper']);
        expect(items(store), [bare(raise), bare(pushdown), facePull]);
        expect(
          store.docs['routines/upper']!['source'],
          'Cable raise\nPushdown\nFace pull',
        );
      });
    }

    testWidgets('changes made in the review outlast another one', (t) async {
      final store = saved();
      await edit(t, store, null);
      await t.enterText(find.byType(TextFormField).at(1), 'Rope pushdown');
      await t.enterText(find.byType(TextField).first, 'Pushdown\nFace pull');
      await tap(t, 'Review exercises');
      await tap(t, 'Save routine');
      expect(items(store), [
        {...bare(pushdown), 'exercise': 'Rope pushdown'},
        facePull,
      ]);
    });

    testWidgets('a cleared text is not saved', (t) async {
      final store = saved();
      await edit(t, store, ' \n');
      await tap(t, 'Save routine');
      expect(
        find.textContaining('Paste at least one exercise first.'),
        findsOne,
      );
      expect(find.byType(RoutineEditor), findsOne);
      expect(store.writes, isEmpty);
    });

    testWidgets('a line without a name stops the save', (t) async {
      final store = saved();
      await edit(t, store, 'Cable raise\n@ Tower B');
      await tap(t, 'Save routine');
      expect(
        find.textContaining('Enter an exercise name for every item.'),
        findsOne,
      );
      expect(find.byType(RoutineExercise), findsNWidgets(2));
      expect(store.writes, isEmpty);
    });

    testWidgets('a routine without text opens with its exercises', (t) async {
      final store = saved('');
      await edit(t, store, null);
      expect(
        t.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Single-arm cable raise @ Tower B / Wrist handles\n'
        'Pushdown @ Tower B / Rope',
      );
      await tap(t, 'Save routine');
      expect(items(store), [bare(raise), bare(pushdown)]);
    });

    testWidgets('Today gets the exercises of the edited text', (t) async {
      final store = MemoryStore();
      List<Json>? chosen;
      await showScreen(
        t,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => chosen = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RoutineEditor(store: store, gym: gym),
                ),
              ),
              child: const Text('Choose'),
            ),
          ),
        ),
        height: 2400,
      );
      await tap(t, 'Choose');
      await t.enterText(find.byType(TextField).first, 'Cable row');
      await tap(t, 'Review exercises');
      await t.enterText(find.byType(TextField).first, 'Leg press\nCable row');
      await tap(t, 'Save and use routine');
      expect(chosen!.map((r) => r['exercise']), ['Leg press', 'Cable row']);
      final routine = store.docs.values.single;
      expect(
        [for (final item in routine['items']) item['exercise']],
        ['Leg press', 'Cable row'],
      );
      expect(routine['source'], 'Leg press\nCable row');
    });
  });
}
