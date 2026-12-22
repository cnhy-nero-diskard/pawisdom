import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';

class _Store extends Fake implements JournalStore {}

void main() {
  for (final mode in Brightness.values) {
    testWidgets(
      'labeled tabs, draft focus and empty returns at 320 dp in $mode',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 680));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final focus = FocusNode();
        addTearDown(focus.dispose);
        var refreshes = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: journalTheme(mode),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: JournalShell(
                today: TextField(focusNode: focus),
                profile: const Text('My settings'),
                store: _Store(),
                records: () => Stream.value([]),
                refresh: () => refreshes++,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        void selected(String tab) {
          if (tab != 'Today') {
            expect(
              t.widget<JournalHeader>(find.byType(JournalHeader)).title,
              tab,
            );
          }
          final node = t.getSemantics(find.byKey(ValueKey(tab)));
          expect(node.label, tab);
          expect(node.flagsCollection.isSelected, Tristate.isTrue);
        }

        Future<void> visit(String tab) async {
          await t.tap(find.byKey(ValueKey(tab)));
          await t.pumpAndSettle();
          selected(tab);
        }

        void resume() {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }

        selected('Today');
        await t.enterText(find.byType(TextField), 'draft');
        expect(focus.hasFocus, isTrue);
        for (final tab in ['Progress', 'History']) {
          await visit(tab);
          expect(focus.hasFocus, isFalse);
          expect(
            find.textContaining(
              tab == 'Progress' ? 'weigh-ins' : 'Finish a workout',
            ),
            findsOneWidget,
          );
          await visit(tab);
          expect(refreshes, tab == 'History' ? 1 : 0);
          resume();
          expect(refreshes, tab == 'History' ? 2 : 0);
          final back = find.text('Go to Today');
          await t.ensureVisible(back);
          await t.tap(back);
          await t.pumpAndSettle();
          selected('Today');
          expect(find.text('draft'), findsOneWidget);
        }
        await visit('Profile');
        resume();
        expect(refreshes, 2);
        expect(t.takeException(), isNull);
      },
    );
  }
}
