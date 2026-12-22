import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_theme.dart';

import 'journal_harness.dart';

void main() {
  test('a screen reader hears that a value is missing', () {
    expect(journalSpoken('? ? × 12, 12'), 'unknown weight × 12, 12');
    expect(journalSpoken('40 ? × 8, ?'), '40 unknown unit × 8, unknown');
    expect(journalSpoken('? kg × 8'), 'unknown kg × 8');
    expect(journalSpoken('60 kg × 8 · Too heavy?'), isNull);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);
  for (final brightness in Brightness.values) {
    testWidgets('$brightness states, focus, touch targets and reduced motion', (
      t,
    ) async {
      final context = await gallery(t, brightness);
      Future<void> check() async {
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
      }

      expect(
        t.getSemantics(find.text('Tower B')),
        matchesSemantics(
          label: 'Tower B',
          isSelected: true,
          hasSelectedState: true,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      for (final label in ['Tower C', 'Busy · Save']) {
        expect(
          t
              .getSemantics(find.text(label))
              .getSemanticsData()
              .flagsCollection
              .isEnabled
              .name,
          'isFalse',
        );
      }
      await check();
      t.view.viewInsets = const FakeViewPadding(bottom: 240);
      await t.pumpAndSettle();
      expect(
        t.getBottomLeft(find.text('Save changes')).dy,
        lessThan(t.view.physicalSize.height - 240),
      );
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      for (final accept in [false, true]) {
        final result = confirm(context);
        await t.pump();
        await t.pump();
        final dialog = t.element(find.byType(AlertDialog));
        expect(ModalRoute.of(dialog)!.animation!.isCompleted, isTrue);
        expect(Focus.of(t.element(find.text('Cancel'))).hasFocus, isTrue);
        if (accept) {
          await t.sendKeyEvent(LogicalKeyboardKey.tab);
          await t.pump();
        }
        final focused = t.element(find.text(accept ? 'Save' : 'Cancel'));
        expect(Focus.of(focused).hasFocus, isTrue);
        final button =
            focused.findAncestorWidgetOfExactType<FilledButton>()?.style ??
            focused.findAncestorWidgetOfExactType<TextButton>()!.style!;
        expect(button.side!.resolve({WidgetState.focused})!.width, 3);
        await check();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(await result, accept);
      }
      sheet(context);
      await t.pump();
      final panel = t.element(find.text('Choose a station'));
      expect(ModalRoute.of(panel)!.animation!.isCompleted, isTrue);
      await check();
      Navigator.pop(panel);
      await t.pumpAndSettle();
      showJournalFeedback(context, 'Workout finished');
      await t.pump();
      expect(find.text('Workout finished').hitTestable(), findsOneWidget);
      await check();
    });
  }

  for (final scale in [1.5, 1.8]) {
    testWidgets('dialog titles keep whole words at ${scale}x text', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      late BuildContext home;
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              home = context;
              return const Scaffold();
            },
          ),
        ),
      );

      for (final title in ['Review interpretation', 'Swap Hyperextensions']) {
        final result = showJournalChoice<bool>(
          home,
          title: title,
          message: 'Review this workout.',
          choices: [('Close', true)],
        );
        await t.pumpAndSettle();
        final paragraph = t.renderObject<RenderParagraph>(find.text(title));
        final first = title.lastIndexOf(' ') + 1;
        final lineTops = {
          for (var offset = first; offset < title.length; offset++)
            paragraph
                .getBoxesForSelection(
                  TextSelection(baseOffset: offset, extentOffset: offset + 1),
                )
                .single
                .top,
        };
        expect(lineTops, hasLength(1), reason: title);
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();
        expect(await result, isTrue);
      }
    });
  }
}
