import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/history.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/rest_timer.dart';

class _Store extends Fake implements JournalStore {}

JournalShell _shell() => JournalShell(
  today: const SizedBox(),
  profile: const SizedBox(),
  store: _Store(),
  records: () => Stream.value([]),
  refresh: () {},
);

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

    testWidgets('status icons stand out from every tab in $mode', (t) async {
      t.view.padding = const FakeViewPadding(top: 72);
      addTearDown(t.view.reset);
      Future<void> open(Widget page) =>
          t.pumpWidget(MaterialApp(theme: journalTheme(mode), home: page));
      Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;
      final readable = switch (mode) {
        Brightness.light => Brightness.dark,
        Brightness.dark => Brightness.light,
      };

      // Android keeps the icons of the last page that chose any, which is
      // the green header of the page before the journal.
      await open(Scaffold(appBar: AppBar()));
      expect(icons(), Brightness.light);
      await open(_shell());
      for (final tab in Destination.values) {
        await t.tap(find.byKey(ValueKey(tab.label)));
        await t.pumpAndSettle();
        expect(icons(), readable, reason: tab.label);
      }

      final shell = t.element(find.byType(JournalShell));
      unawaited(
        Navigator.push<void>(
          shell,
          MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar())),
        ),
      );
      await t.pumpAndSettle();
      expect(icons(), Brightness.light);
      Navigator.pop(shell);
      await t.pumpAndSettle();
      expect(icons(), readable);
    });
  }

  testWidgets('a dialog over the journal rebuilds no other tab', (t) async {
    final shell = _shell();
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Builder(
          builder: (context) => RestAnnouncementScope(
            visible: ModalRoute.isCurrentOf(context) != false,
            child: shell,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    final rebuilt = <Type>[];
    debugOnRebuildDirtyWidget = (e, _) => rebuilt.add(e.widget.runtimeType);
    final page = t.element(find.byType(JournalShell));
    unawaited(
      showJournalDialog<void>(page, builder: (_) => const AlertDialog()),
    );
    await t.pumpAndSettle();
    Navigator.pop(page);
    await t.pumpAndSettle();
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, contains(AlertDialog));
    expect(rebuilt, isNot(contains(History)));
  });
}
