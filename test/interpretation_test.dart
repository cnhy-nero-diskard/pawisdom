import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/review.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('expands explicit, repeated, inferred and defaulted sets', () {
    List<List<Object?>> values(String s) =>
        interpret(s).sets
            .map((r) => <Object?>[r.weight.value, r.unit.value, r.reps.value])
            .toList();
    expect(values('Plated seated row 26.3x28.8x31.3kg 12x12x10rps'), [
      [26.3, 'kg', 12],
      [28.8, 'kg', 12],
      [31.3, 'kg', 10],
    ]);
    expect(values('12.5kg 12x10rps'), [
      [12.5, 'kg', 12],
      [12.5, 'kg', 10],
    ]);
    expect(values('57.9kgx57.9kg 12rps'), List.filled(2, [57.9, 'kg', 12]));
    expect(values('12rps 10kg'), List.filled(3, [10, 'kg', 12]));
    expect(interpret('12rps 10kg').setCount.origin, 'rule');
    expect(values('Leg press plated 20x15x15 95x115x115lbs'), [
      [95, 'lb', 20],
      [115, 'lb', 15],
      [115, 'lb', 15],
    ]);
    expect(values('4.5x6.8 12x8rps'), [
      [4.5, null, 12],
      [6.8, null, 8],
    ]);
    expect(
      interpret('25x30x35kg').sets.every((s) => s.reps.value == null),
      isTrue,
    );
    expect(
      interpret('40x50x65lbs l14x10x8rps').sets.first.reps.origin,
      'inferred',
    );
    expect(
      interpret('Bench press 10kg 12x12rps (nowhere close to 1 rep with 20kg)')
          .sets
          .length,
      2,
    );
    expect(
      interpret('Cable curl 5kg 10rps painful but no lingering aches').comment,
      contains('no lingering aches'),
    );
  });
  test('commas separate reps but never weights', () {
    List<Object?> reps(String s) =>
        interpret(s).sets.map((r) => r.reps.value).toList();
    for (final source in [
      'Row 40kg 10,10,8',
      'Row 40kg 10, 10, 8',
      'Row 40 kg × 10, 10, 8',
      'Row 40kg x 10,10,8',
      'Row 40kg 10,10,8rps',
      'Row 10,10,8 40kg',
      'Row 40kg, 10, 10, 8, felt good',
      'Row 40kg,10,10,8',
    ]) {
      final read = interpret(source);
      expect(reps(source), [10, 10, 8], reason: source);
      expect(read.sets.map((r) => r.weight.value).toSet(), {40});
      expect(read.review.where((v) => v.startsWith('Review')), isEmpty);
    }
    expect(interpret('Row 40kg 10,10,8').review, [
      'Confirm reps from "10,10,8"',
    ]);
    expect(interpret('Row 40kg 10,10,8rps').review, isEmpty);
    // A decimal comma stays a question.
    final decimal = interpret('Row 12,5kg 10rps');
    expect(decimal.sets.map((r) => r.weight.value), isNot(contains(12)));
    expect(decimal.review, contains('Review 12'));
    final pair = interpret('Bench 60, 8');
    expect(pair.sets.first.weight.value, 60);
    expect(pair.sets.first.reps.value, 8);
    expect(reps('Bench 60kg,12rps'), [12, 12, 12]);
    expect(interpret('Bench 60kg 10, 65kg 8').review, isNotEmpty);
  });
  group('a comma list beside other numbers', () {
    final kilos = {...defaultRules, 'unit': 'kg'};
    for (final (source, sets, review) in [
      // The list belongs to the weights before it.
      ('Row 20 x 25, 8rps', '20×8 25×8', <String>[]),
      ('Row 20 x 25 x 30, 8rps', '20×8 25×8 30×8', []),
      ('Row 20x25x30, 8rps', '20×8 25×8 30×8', []),
      // One other number is the weight, before or after the list.
      ('Row 10,10,8 40', '40×10 40×10 40×8', ['Confirm reps from "10,10,8"']),
      ('Row 40kg 10,10,8', '40×10 40×10 40×8', ['Confirm reps from "10,10,8"']),
      ('Box 10,10,8 40kg', '40×10 40×10 40×8', ['Confirm reps from "10,10,8"']),
      (
        'Row 40.5, 10, 10, 8',
        '40.5×10 40.5×10 40.5×8',
        ['Confirm reps from "10, 10, 8"'],
      ),
      ('Row 10,10,8rps 40', '40×10 40×10 40×8', []),
      ('Row 10,10,8rps, 40kg', '40×10 40×10 40×8', []),
      ('Row 20.5x25.5, 10,8rps', '20.5×10 25.5×8', []),
      // Nothing shows where the reps begin.
      ('Row 40x10, 10, 8rps', '40×8 10×8', ['Review 10']),
      ('Bench 60, 8rps, 65 x 8', '60×8 60×8 60×8', ['Review 65 x 8']),
      // No number can be the weight of the list.
      ('Row 12,5 10rps', '12×10 12×10 12×10', ['Review 5']),
      ('Row 10,10,8 40rps', '10×40 10×40 10×40', ['Review 10', 'Review 8']),
      // A number followed by another word or sign belongs to the name.
      ('Leg press 45 degree 100, 10rps', '45×10 45×10 45×10', ['Review 100']),
      ('Leg press 45° 100, 10rps', '45×10 45×10 45×10', ['Review 100']),
      ('Row 2 arm 40, 10, 8rps', '2×8 2×8 2×8', ['Review 40', 'Review 10']),
      (
        'Leg press 45 degree 100kg 10,10,8rps',
        '100×10 100×10 100×8',
        ['Review 45'],
      ),
      // These words may join a weight and its reps.
      ('Row 40 for 10, 8rps', '40×10 40×8', []),
      ('Row 40 @ 10, 8rps', '40×10 40×8', []),
      ('Row 40 each 10, 8rps', '40×10 40×8', []),
      ('Row 40 per side, 10, 8rps', '40×10 40×8', []),
      ('Row 40 kilos 10, 8rps', '40×10 40×8', []),
      // A rest time is neither.
      (
        'Row 40kg 10, 90s rest',
        '40×10 40×10 40×10',
        ['Review 90', 'Confirm reps from "10"'],
      ),
      ('Row 40kg 10,10,8rps, 90s rest', '40×10 40×10 40×8', ['Review 90']),
      (
        'Pull-ups 10,10,8 90s rest',
        '10×10 10×10 10×10',
        ['Review 8', 'Review 90', 'Confirm reps from "10"'],
      ),
      ('Bench 60, 8rps, 90s rest', '60×8 60×8 60×8', ['Review 90']),
    ]) {
      test(source, () {
        final read = interpret(source, rules: kilos);
        expect(
          read.sets.map((s) => '${s.weight.value}×${s.reps.value}').join(' '),
          sets,
        );
        expect(read.review, review);
      });
    }
  });
  test('limits heading to matching rows in one session', () {
    final a = interpret(
      'Cable lateral raise 5kg',
      sessionTower: 'Cable tower A',
    );
    final b = interpret('Cable lateral raise cable tower B wrist handles 9kg');
    expect(a.station.origin, 'session');
    expect(b.station.value, 'cable tower B');
    expect(b.attachment.value, 'wrist handles');
    expect(interpret('Cable raise 9kg').station.value, isNull);
    expect(
      interpret('Bench press 9kg', sessionTower: 'Cable tower A').station.value,
      isNull,
    );
    expect(
      interpret(
        'row 2 sets 10kg 12rps',
        rules: {
          ...defaultRules,
          'aliases': {'row': 'Seated row'},
        },
      ).sets.length,
      2,
    );
  });

  testWidgets(
    'inline review shows unresolved fields and preserves the alias source',
    (t) async {
      final annotation = interpret('Row 10kg').toJson();
      Json? corrected;
      var shorthand = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => NoteReading(
                lines: const [
                  {'id': 'heading', 'text': 'Tower B'},
                  {'id': 'row', 'text': 'Row 10kg'},
                  {'id': 'typo', 'text': 'rddhr'},
                ],
                entries: {
                  'row': {'annotation': annotation, 'state': 'suggested'},
                  'typo': {
                    'annotation': interpret('rddhr').toJson(),
                    'state': 'pending',
                  },
                },
                correct: (id) async {
                  expect(id, 'row');
                  corrected = await correctAnnotation(context, annotation);
                },
                retry: (_) => fail('unexpected retry'),
                shorthand: () => shorthand++,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Reps open'), findsOneWidget);
      expect(find.text('Line 2'), findsOneWidget);
      expect(find.text('Line 3'), findsOneWidget);
      expect(find.text('rddhr'), findsOneWidget);
      // A line that is still being read shows no values or questions.
      expect(find.text('Reading…'), findsOneWidget);
      expect(find.text('No sets found in this line'), findsNothing);
      await t.tap(find.text('Shorthand'));
      expect(shorthand, 1);
      await t.tap(find.byTooltip('Correct interpretation').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Seated row');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      final alias = find.text('Save exercise name as an alias');
      await t.ensureVisible(alias);
      await t.pumpAndSettle();
      await t.tap(alias);
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(corrected!['alias'], 'Row');
      expect(corrected!['annotation']['exercise']['value'], 'Seated row');
      expect(corrected!['annotation']['sets'].first['reps']['value'], isNull);
    },
  );

  testWidgets('several questions show as one that opens the correction', (
    t,
  ) async {
    var corrections = 0;
    Future<void> show(String state) => t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: InterpretationRow(
            number: 1,
            source: 'Cable raise 4.5 12',
            entry: {
              'annotation': interpret('Cable raise 4.5 12').toJson(),
              'state': state,
            },
            correct: () => corrections++,
            retry: () {},
          ),
        ),
      ),
    );
    await show('suggested');
    final question = find.text('Weight unit open · 2 more');
    await t.tap(question);
    expect(corrections, 1);
    expect(find.textContaining('Confirm reps'), findsNothing);
    await show('pending');
    expect(question, findsNothing);
    expect(find.textContaining('×'), findsNothing);
  });

  testWidgets('reviewed state is included in the line semantics', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: InterpretationRow(
            number: 1,
            source: 'Row 10kg',
            entry: {
              'annotation': interpret('Row 10kg').toJson(),
              'state': 'reviewed',
            },
            correct: () {},
            retry: () {},
          ),
        ),
      ),
    );
    final line = find.text('Line 1 · Reviewed');
    expect(line, findsOneWidget);
    expect(
      t.getSemantics(line).getSemanticsData().label,
      'Line 1, Row 10kg, Reviewed',
    );
  });
}
