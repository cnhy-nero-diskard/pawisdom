import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/guidance.dart';
import 'package:pawisdom/gym.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/routine.dart';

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
}
