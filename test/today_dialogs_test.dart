import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/interpretation.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

const _keyboard = FakeViewPadding(bottom: 320);
final _note = find.byKey(const ValueKey('workout-note'));

/// A workout under way, with one exercise from a routine when [guided].
MemoryStore _workout({bool guided = false}) {
  final lines = [
    {'id': 'line', 'revision': 1, 'text': 'Row 40kg 10rps'},
  ];
  return MemoryStore()
    ..docs['settings/gym'] = {
      'stations': [
        {
          'id': 'b',
          'name': 'Tower B',
          'aliases': <String>[],
          'attachments': <String>[],
          'increment': 2.5,
          'unit': 'kg',
          'moves': [
            {'exercise': 'Cable raise', 'movement': 'shoulders'},
          ],
        },
      ],
    }
    ..docs['state/draft'] = {
      'id': 'draft',
      'items': [
        if (guided)
          {
            'id': 'one',
            'exercise': 'Cable raise',
            'station': 'Tower B',
            'attachment': '',
            'movement': 'shoulders',
          },
      ],
      'activeId': guided ? 'one' : null,
      'busy': <String>[],
      'started': day(20),
      'lines': lines,
      'annotations': annotateLines(lines, defaultRules, {}),
      'observations': <Json>[],
    };
}

Future<void> _tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

/// Leaves no timer of the journal running.
Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 1));
}

void main() {
  setUpAll(loadJournalFonts);

  for (final (name, guided, open, close) in [
    ('Training context', false, [find.text('Context')], 'Cancel'),
    ('Finish', false, [find.text('Finish')], 'Continue workout'),
    ('Starting targets', true, [find.text('Enter starting targets')], 'Cancel'),
    (
      'Swap',
      true,
      [find.byTooltip('Exercise options'), find.text('Swap exercise')],
      'Cancel',
    ),
  ]) {
    testWidgets('a closed keyboard stays closed after $name', (t) async {
      mockRest(t);
      await openJournal(t, _workout(guided: guided));
      await t.tap(_note);
      t.view.viewInsets = _keyboard;
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      t.testTextInput.hide();
      t.view.resetViewInsets();
      await t.pumpAndSettle();

      for (final target in open) {
        await _tap(t, target);
      }
      await _tap(t, find.text(close));
      expect(find.text(close), findsNothing);
      expect(t.testTextInput.isVisible, isFalse);

      // The note still opens the keyboard when it is tapped.
      await _tap(t, _note);
      expect(t.testTextInput.isVisible, isTrue);
      await _close(t);
    });
  }

  testWidgets('Today keeps its size behind the keyboard of a dialog', (
    t,
  ) async {
    mockRest(t);
    await openJournal(t, _workout());
    final note = find.byKey(const ValueKey('note-page'), skipOffstage: false);
    final finish = find.text('Finish', skipOffstage: false);
    (Size, Offset) layout() => (t.getSize(note), t.getTopLeft(finish));
    final before = layout();
    await _tap(t, find.text('Context'));
    await t.showKeyboard(find.byType(TextField).last);
    t.view.viewInsets = _keyboard;
    await t.pumpAndSettle();
    expect(layout(), before);
    expect(
      t.widget<Scaffold>(find.byType(Scaffold).first).resizeToAvoidBottomInset,
      isFalse,
    );
    await _close(t);
  });
}
