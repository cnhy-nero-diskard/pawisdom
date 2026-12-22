import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pawisdom/connection/services.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/main.dart';
import 'package:pawisdom/decisions.dart';
import 'package:pawisdom/model.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'wait_for_text.dart';

class _SwapDecider implements Decider {
  @override
  Future<Decision> decide(DecisionRequest request) async {
    expectSync(request.state['planned_exercise'], 'Bench press');
    return const Decision({
      'fits': YesNoAnswer(.95),
      'replacement': ChoiceAnswer('press/0', .95),
    }, 'test-coach');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'import, choose a station, rest, log actual sets and revisit recovery',
    (t) async {
      await connectEmulators();
      await FirebaseAuth.instance.signOut();
      final user = (await FirebaseAuth.instance.signInAnonymously()).user!;
      final store = JournalStore(user.uid);
      await store.owner.collection('settings').doc('gym').set({
        'stations': [
          {
            'id': 'press',
            'name': 'Chest machine',
            'aliases': [],
            'attachments': [],
            'moves': [
              {'exercise': 'Chest press', 'movement': 'push'},
            ],
          },
          {
            'id': 'b',
            'name': 'Tower B',
            'aliases': [],
            'attachments': ['wrist handles'],
            'increment': 2.5,
            'unit': 'kg',
            'moves': [
              {'exercise': 'Cable row', 'movement': 'pull'},
            ],
          },
        ],
      });
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          darkTheme: journalTheme(Brightness.dark),
          themeAnimationDuration: Duration.zero,
          home: JournalHome(uid: user.uid),
        ),
      );
      await t.pumpAndSettle();
      Future<void> press(Finder f, {double delta = 220}) async {
        // A scroll takes effect on the next frame and ignores taps while it
        // runs, and a keyboard that opens late can push the target back out of
        // view. Bring the target into view until it can take the one tap.
        bool ready() =>
            f.evaluate().isNotEmpty &&
            f.first.hitTestable().evaluate().isNotEmpty;
        final clock = Stopwatch()..start();
        do {
          if (f.evaluate().isEmpty) {
            await t.scrollUntilVisible(
              f,
              delta,
              scrollable: find.byType(Scrollable).hitTestable().first,
            );
          }
          await t.ensureVisible(f.first);
          await t.pumpAndSettle();
        } while (!ready() && clock.elapsed < const Duration(seconds: 10));
        expect(ready(), isTrue, reason: '$f cannot be tapped');
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      Future<void> text(String label, {double delta = 220}) =>
          press(find.text(label), delta: delta);
      Future<void> tab(String name) => press(find.byKey(ValueKey(name)));
      final pasteRoutine = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Paste routine',
      );
      await tab('Profile');
      await text('Import workout notes');
      await waitForText(t, 'Workout notes');
      await t.enterText(
        find.byType(TextField).first,
        '2026-09-01\nCable row tower B wrist handles 10kg 12rps (easy)',
      );
      await text('Preview sessions');
      await text('Approve 1 session');
      await waitForText(t, 'Success · 1 session saved');
      await t.pageBack();
      await t.pumpAndSettle();
      await tab('Today');
      await text('Choose routine');
      await t.enterText(
        pasteRoutine,
        'Bench press\nCable row @ Tower B / wrist handles',
      );
      await text('Review exercises');
      await text('Save and use routine');
      await text('1 of 2');
      await text('Cable row');
      await text('Accept target');
      await text('Rest');
      expect(find.textContaining('Planned · set'), findsOneWidget);
      await text('Last set was hard');
      await text('Accept revision');
      final note = find.byKey(const ValueKey('workout-note'));
      // Compare absolute deadlines so elapsed wall time cannot mask a restart.
      Future<int> deadline() async {
        final timer = t.widget<RestTimer>(find.byType(RestTimer));
        final data = await RestTimer.channel.invokeMapMethod<String, dynamic>(
          'read',
          {'owner': timer.owner, 'session': timer.session},
        );
        return data!['deadline'] as int;
      }

      final before = await deadline();
      await t.ensureVisible(note);
      await t.enterText(note, 'Cable row 10kg 9x8rps');
      await t.pumpAndSettle();
      expect(await deadline(), before);
      expect(before, greaterThan(DateTime.now().millisecondsSinceEpoch));
      expect(JournalRoles.of(t.element(note)).paper, JournalRoles.light.paper);
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await t.pump();
      expect(JournalRoles.of(t.element(note)).paper, JournalRoles.dark.paper);
      expect(
        t.widget<TextField>(note).controller!.text,
        'Cable row 10kg 9x8rps',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      expect(await deadline(), before);
      for (final destination in ['History', 'Progress', 'Profile']) {
        await tab(destination);
        if (destination == 'Profile') {
          await text('Routines');
          await t.enterText(pasteRoutine, 'Leg press');
          await text('Review exercises');
          expect(find.text('Save and use routine'), findsNothing);
          await text('Save routine');
          final library = await store.owner
              .collection('routines')
              .where('name', isEqualTo: 'Leg press')
              .get();
          expect(library.docs, hasLength(1));

          final existing = store.owner.collection('routines').doc('existing');
          await store.writer.set(existing, {
            'name': 'Push day',
            'source': 'Cable row @ Tower B / wrist handles',
            'items': [
              {
                'id': 'existing-item',
                'exercise': 'Cable row',
                'station': 'Tower B',
                'attachment': 'wrist handles',
                'movement': 'pull',
              },
            ],
          });
          await text('Routines');
          await text('Push day');
          await t.enterText(find.byType(TextFormField).first, 'Edited row');
          await text('Save routine');
          final saved = await store.owner
              .collection('routines')
              .where('name', isEqualTo: 'Push day')
              .get(const GetOptions(source: Source.server));
          expect(saved.docs, hasLength(1));
          expect(saved.docs.single.id, existing.id);
          final items = saved.docs.single.data()['items'] as List;
          expect(items.single['exercise'], 'Edited row');
          expect(items.single['station'], 'Tower B');
          expect(items.single['attachment'], 'wrist handles');

          await text('Routines');
          await text('Push day');
          await t.enterText(pasteRoutine, 'Bench press\nDips');
          await text('Review exercises');
          await text('Save routine');
          final revised = await store.owner
              .collection('routines')
              .where('name', isEqualTo: 'Push day')
              .get(const GetOptions(source: Source.server));
          expect(revised.docs, hasLength(1));
          expect(revised.docs.single.id, existing.id);
          expect(
            (revised.docs.single.data()['items'] as List)
                .map((item) => item['exercise'])
                .toList(),
            ['Bench press', 'Dips'],
          );

          await text('Routines');
          await text('Push day');
          await text('New routine');
          expect(t.widget<TextField>(pasteRoutine).controller!.text, '');
          await t.enterText(pasteRoutine, 'Deadlift');
          await text('Review exercises');
          await text('Save routine');
          final separate = await store.owner
              .collection('routines')
              .where('name', isEqualTo: 'Deadlift')
              .get(const GetOptions(source: Source.server));
          expect(separate.docs, hasLength(1));
          expect(separate.docs.single.id, isNot(existing.id));
        }
        await tab('Today');
        expect(
          t.widget<TextField>(note).controller!.text,
          'Cable row 10kg 9x8rps',
        );
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('active-exercise')),
          -240,
          scrollable: find.byType(Scrollable).hitTestable().first,
        );
        expect(find.text('2 of 2'), findsOneWidget);
        expect(
          t.widget<Text>(find.byKey(const ValueKey('active-exercise'))).data,
          'Cable row',
        );
        await t.scrollUntilVisible(
          note,
          240,
          scrollable: find.byType(Scrollable).hitTestable().first,
        );
        await t.pumpAndSettle();
        expect(await deadline(), before);
        expect(before, greaterThan(DateTime.now().millisecondsSinceEpoch));
      }
      // Switch to the remaining exercise and substitute it during the same rest.
      await text('Next · Bench press');
      final previous = decider;
      addTearDown(() => decider = previous);
      decider = _SwapDecider();
      await press(find.byTooltip('Exercise options'));
      await text('Swap exercise');
      await text('Tower B');
      await text('Suggest substitute');
      await text('Use substitute');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('active-exercise'))).data,
        'Chest press',
      );
      expect(await deadline(), before);
      expect(
        t.widget<TextField>(note).controller!.text,
        'Cable row 10kg 9x8rps',
      );
      await text('Finish');
      final dialog = t.element(find.byType(AlertDialog));
      expect(JournalRoles.of(dialog).paper, JournalRoles.dark.paper);
      expect(
        Theme.of(dialog).dialogTheme.backgroundColor,
        JournalRoles.dark.paper,
      );
      await t.pump(kDoubleTapTimeout);
      await text('Finish workout');
      expect(find.byType(AlertDialog), findsNothing);
      await tab('History');
      await text('Cable row 10kg 9x8rps');
      await waitForText(t, 'Read from your note');
      expect(find.textContaining('10 kg × 9'), findsWidgets);
      await text('Add recovery note');
      await t.enterText(find.byType(TextField).last, 'Soreness the next day');
      await text('Save');
      await waitForText(t, 'Soreness the next day');
      await t.pageBack();
      await t.pumpAndSettle();
      await waitForText(t, 'Soreness the next day');
      await text('Soreness the next day');
      await waitForText(t, 'Open linked workout');
      await text('Open linked workout');
      await waitForText(t, 'Cable row 10kg 9x8rps');
      final saved = await store.sessions
          .where('source', isEqualTo: 'Workout note')
          .get(const GetOptions(source: Source.server));
      final data = saved.docs.single.data();
      expect(data['original'], 'Cable row 10kg 9x8rps');
      expect(data['lines'].single['text'], data['original']);
      expect(data['items'].first['replaces'], 'Bench press');
      expect(data['items'].first['exercise'], 'Chest press');
      final a = (data['annotations'] as Map).values.single['annotation'];
      expect(a['sets'].map((s) => s['reps']['value']).toList(), [9, 8]);
      expect(a['station']['value'], 'Tower B');
      expect(a['attachment']['value'], 'wrist handles');
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
    },
  );
}
