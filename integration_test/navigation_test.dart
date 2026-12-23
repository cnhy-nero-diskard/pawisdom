import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/connection/services.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'detail routes restore both reading positions and Profile entries return',
    (t) async {
      await connectEmulators();
      await services.auth.signOut();
      final user = (await services.auth.signInAnonymously()).user!;
      final store = JournalStore(user.uid);
      final batch = services.firestore.batch();
      for (var i = 0; i < 30; i++) {
        batch.set(store.sessions.doc(), {
          'kind': 'weight',
          'source': 'Weigh-in',
          'original': 'reading $i',
          'date': Timestamp.fromDate(DateTime(2026, 1, i + 1)),
          'weight': 60 + i,
          'unit': 'kg',
        });
      }
      await batch.commit();
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: JournalHome(uid: user.uid),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tab(String name) async {
        await t.tap(find.byKey(ValueKey(name)));
        await t.pumpAndSettle();
      }

      for (final name in ['Progress', 'History']) {
        await tab(name);
        if (name == 'Progress') {
          await t.tap(find.text('30 weigh-ins'));
          await t.pumpAndSettle();
        }
        final list = find.byKey(PageStorageKey(name.toLowerCase()));
        await t.drag(list, const Offset(0, -600));
        await t.pumpAndSettle();
        double offset() => t
            .state<ScrollableState>(
              find
                  .descendant(of: list, matching: find.byType(Scrollable))
                  .first,
            )
            .position
            .pixels;
        final before = offset();
        expect(before, greaterThan(0));
        await t.tap(find.byType(JournalEntry).hitTestable().first);
        await t.pumpAndSettle();
        expect(find.text('Record detail'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(offset(), before);
      }
      await tab('Profile');
      for (final label in [
        'Routines',
        'Gym equipment',
        'Personal shorthand',
        'Connected workouts',
        'Import workout notes',
        'Import weigh-ins',
        'AI settings',
        'App updates',
        'Account and project',
      ]) {
        final entry = find.text(label);
        await t.scrollUntilVisible(
          entry,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(entry);
        await t.tap(entry);
        await t.pumpAndSettle();
        if (label == 'Personal shorthand') {
          expect(find.byType(AlertDialog), findsOneWidget);
          await t.tap(find.text('Cancel'));
        } else {
          expect(find.widgetWithText(AppBar, label), findsOneWidget);
          await t.pageBack();
        }
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('Profile')), findsOneWidget);
        expect(entry, findsOneWidget);
      }

      await tab('Today');
      final rebuilt = <Object>{};
      debugOnRebuildDirtyWidget = (e, _) => rebuilt.add(e.widget.runtimeType);
      await t.tap(find.text('Context'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      debugOnRebuildDirtyWidget = null;
      expect(rebuilt, contains(AlertDialog));
      expect(
        rebuilt,
        isNot(contains(JournalShell)),
        reason: 'the dialog rebuilt the journal beneath it',
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
