import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'journal_harness.dart';
import 'surfaces.dart';

/// A project, package or app ID or an address has no better place to break.
final identifier = RegExp(r'\w[.:]\w+[.:/]\w|^demo-');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);

  for (final MapEntry(key: name, value: sections) in const {
    'profile': ['Training', 'Data', 'Settings'],
    'routines-saved': ['Build a routine', 'Saved routines'],
  }.entries) {
    testWidgets('a screen reader can jump between sections of $name', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      final stage = Stage(t, Brightness.light);
      await surfaces[name]!(stage);
      for (final section in sections) {
        final node = t.getSemantics(find.text(section));
        expect(node.flagsCollection.isHeader, isTrue, reason: section);
      }
      semantics.dispose();
      await stage.close();
    });
  }

  for (final mode in Brightness.values) {
    for (final MapEntry(key: name, value: open) in surfaces.entries) {
      testWidgets('$name fits 320 dp at 200% text in ${mode.name}', (t) async {
        final stage = Stage(t, mode);
        await open(stage);
        expect(t.takeException(), isNull);
        final texts = t.renderObjectList<RenderParagraph>(
          find.byElementPredicate((e) => e.renderObject is RenderParagraph),
        );
        expect(
          [
            // The timeline previews a long note. Its record shows it in full.
            if (name != 'history-mixed')
              for (final text in texts)
                if (text.didExceedMaxLines) text.text.toPlainText(),
          ],
          isEmpty,
          reason: 'text cut short',
        );
        expect(
          [
            for (final text in texts)
              if (text.getMinIntrinsicWidth(double.infinity) >
                  text.size.width + 1)
                text.text.toPlainText(),
          ].where((text) => !identifier.hasMatch(text)),
          isEmpty,
          reason: 'words broken across lines',
        );
        await expectLater(t, meetsGuideline(textContrastGuideline));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await stage.close();
      });
    }

    testWidgets('a long station name can be corrected and saved with the '
        'keyboard open at 320 dp and 200% text in ${mode.name}', (t) async {
      final stage = Stage(t, mode);
      await surfaces['gym-long-name']!(stage);
      final field = find.byType(TextFormField).first;
      const visible = Rect.fromLTRB(
        0,
        0,
        320,
        Stage.phone - Stage.keyboardHeight,
      );
      void inSight(Finder target) {
        final box = t.getRect(target);
        expect(visible.expandToInclude(box), visible, reason: '$target');
        expect(target.hitTestable(), findsOneWidget);
      }

      Rect caret() {
        final text = t.renderObject<RenderEditable>(
          find.descendant(
            of: field,
            matching: find.byElementPredicate(
              (e) =>
                  e is RenderObjectElement && e.renderObject is RenderEditable,
            ),
          ),
        );
        return text.localToGlobal(
              text.getLocalRectForCaret(text.selection!.extent).topLeft,
            ) &
            text.getLocalRectForCaret(text.selection!.extent).size;
      }

      final cancel = find.text('Cancel');
      final save = find.text('Save station');
      expect(visible.contains(caret().center), isTrue);
      inSight(cancel);
      inSight(save);

      // Another station has this name. The reason scrolls into sight.
      await t.enterText(field, 'Tower B');
      await t.tap(save);
      await stage.settled();
      final error = find.text('Error · That station name already exists.');
      inSight(error);
      inSight(cancel);
      inSight(save);
      expect(
        t.getRect(error).overlaps(t.getRect(find.byType(OverflowBar))),
        isFalse,
      );

      await t.enterText(field, 'Tower C');
      await stage.settled();
      expect(visible.contains(caret().center), isTrue);
      await t.tap(save);
      await stage.settled();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Tower C'), findsOneWidget);
      await stage.close();
    });
  }
}
