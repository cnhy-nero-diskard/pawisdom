import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/connection/generation.dart';
import 'package:pawisdom/failure.dart';
import 'package:pawisdom/gym.dart';
import 'package:pawisdom/import_notes.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/routine.dart';
import 'package:pawisdom/swap.dart';
import 'package:pawisdom/training_context.dart';
import 'package:pawisdom/weights.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

const _secret = 'demo-secret-key';

/// A Firestore error whose own text must never reach the screen.
FirebaseException refusal([String code = 'permission-denied']) =>
    FirebaseException(
      plugin: 'cloud_firestore',
      code: code,
      message: 'users/demo-uid: token $_secret',
    );

String countdown(int seconds) =>
    'Continuing workout in $seconds ${seconds == 1 ? 'second' : 'seconds'}';

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target.first);
  await t.pumpAndSettle();
  await t.tap(target.first);
  await t.pumpAndSettle();
}

/// The words of every notice on screen.
List<String> notices(WidgetTester t) => [
  for (final notice in t.widgetList<JournalNotice>(find.byType(JournalNotice)))
    '${notice.status.name} · ${notice.message}',
];

void private() {
  expect(find.textContaining(_secret), findsNothing);
  expect(find.textContaining('demo-uid'), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('failures name the action and what to do next', () {
    String text(Object error) => failureText('Could not save it', error);
    expect(
      text(refusal('unavailable')),
      'Could not save it. Check your connection, then try again.',
    );
    expect(text(refusal()), contains('can open the Firebase project'));
    expect(text(refusal('resource-exhausted')), contains('quota'));
    expect(text(const GenerationClosed()), contains('disconnecting'));
    expect(text(StateError(_secret)), 'Could not save it. Try again.');
    expect(
      failureText('Could not read it', 'x', retry: 'reopen Pawisdom'),
      'Could not read it. Reopen Pawisdom.',
    );
  });

  group('finishing a workout', () {
    late MemoryStore store;
    setUp(() => store = MemoryStore());
    const waiting =
        'Workout finished. Saved on this device and waiting to sync.';

    Future<void> finish(WidgetTester t) async {
      await tap(t, 'Finish');
      await t.pump(kDoubleTapTimeout);
      await t.tap(find.text('Finish workout'));
      await t.pump();
      await t.pump();
    }

    Future<void> write(WidgetTester t) async {
      mockRest(t);
      await openJournal(t, store);
      await t.enterText(
        find.byKey(const ValueKey('workout-note')),
        'Bench press 60kg 8rps',
      );
      await t.pumpAndSettle();
    }

    testWidgets('leaves a screen reader time to hear the question', (t) async {
      final semantics = t.ensureSemantics();
      Future<void> ask({required bool reader}) async {
        t.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(accessibleNavigation: reader);
        await write(t);
        await t.tap(find.text('Finish'));
        await t.pump(const Duration(milliseconds: 400));
      }

      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await ask(reader: false);
      expect(find.bySemanticsLabel(countdown(5)), findsOne);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text('Finish this workout?'), findsNothing);

      await ask(reader: true);
      expect(find.bySemanticsLabel(countdown(30)), findsOne);
      await t.pump(const Duration(seconds: 29));
      expect(find.bySemanticsLabel(countdown(1)), findsOne);
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(find.text('Finish this workout?'), findsNothing);
      expect(find.text('Bench press 60kg 8rps'), findsOne);
      semantics.dispose();
    });

    testWidgets('online only confirms it', (t) async {
      await write(t);
      await finish(t);
      expect(find.text('Workout finished'), findsOne);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.text(waiting), findsNothing);
    });

    testWidgets('offline says it is saved here and waits to sync', (t) async {
      store.offline = true;
      await write(t);
      await finish(t);
      expect(find.text(waiting), findsOne);
      expect(find.byType(JournalNotice), findsNothing);
      expect(find.textContaining('Could not'), findsNothing);
      expect(find.text('Bench press 60kg 8rps'), findsNothing);
      await t.pumpAndSettle();
      await tap(t, 'History');
      final row = find.textContaining('waiting to sync');
      expect(row.hitTestable(), findsWidgets);
      expect(find.text('Bench press 60kg 8rps'), findsOne);
      store.reconnect();
      await t.pumpAndSettle(const Duration(seconds: 5));
      expect(row, findsNothing);
      expect(find.text('Bench press 60kg 8rps'), findsOne);
    });

    testWidgets('offline finish replaces a visible station failure', (t) async {
      store.interrupt = (_) => refusal();
      mockRest(t);
      await openJournal(t, store);
      await tap(t, 'Profile');
      await tap(t, 'Gym equipment');
      await tap(t, 'Add station');
      await t.enterText(find.byType(TextFormField).first, 'Tower B');
      await tap(t, 'Save station');
      final failure = find.textContaining('Could not save this station.');
      expect(failure, findsOne);

      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('Today')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('workout-note')),
        'Bench press 60kg 8rps',
      );
      await t.pumpAndSettle();
      store
        ..interrupt = null
        ..offline = true;
      await finish(t);

      expect(find.text(waiting), findsOne);
      expect(failure, findsNothing);
    });

    testWidgets('says so later when the connection just dropped', (t) async {
      await write(t);
      // Let the reading of the line finish while still online.
      await t.pump(const Duration(seconds: 1));
      store.offline = true;
      await finish(t);
      expect(find.text('Workout finished'), findsOne);
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      expect(find.text(waiting), findsOne);
    });

    testWidgets('a refusal reads differently and returns the note', (t) async {
      await write(t);
      store.interrupt = (_) => refusal();
      await finish(t);
      await t.pumpAndSettle();
      expect(notices(t).single, startsWith('error · Could not finish this'));
      expect(find.text('Bench press 60kg 8rps'), findsWidgets);
      expect(find.text(waiting), findsNothing);
      private();
    });
  });

  testWidgets('Today tells opening from a failed read', (t) async {
    mockRest(t);
    final read = StreamController<Never>();
    final store = MemoryStore()
      ..reads = (path) => path == 'state/draft' ? read.stream : null;
    await openJournal(t, store, settle: false);
    expect(find.bySemanticsLabel('Opening your workout'), findsOne);
    expect(notices(t), isEmpty);
    read.addError(refusal('unavailable'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Opening your workout'), findsNothing);
    expect(notices(t), [
      'error · Could not load your workout. Check your connection, then '
          'reopen Pawisdom.',
    ]);
    private();
  });

  group('supporting screens', () {
    for (final (name, open, loading, empty)
        in <(String, Widget Function(MemoryStore), String, String)>[
          (
            'gym equipment',
            (store) => GymProfile(store: store),
            'loading · Gym equipment',
            'empty · Add the stations at your gym',
          ),
          (
            'saved routines',
            (store) => RoutineEditor(store: store, gym: const [], browse: true),
            'loading · Saved routines',
            'empty · Routines you build and save',
          ),
        ]) {
      testWidgets('$name: loading, empty and failed', (t) async {
        await showScreen(t, open(MemoryStore()..reads = (_) => silence()));
        expect(notices(t), [loading]);
        await showScreen(
          t,
          KeyedSubtree(key: UniqueKey(), child: open(MemoryStore())),
        );
        expect(notices(t).single, startsWith(empty));
        await showScreen(
          t,
          KeyedSubtree(
            key: UniqueKey(),
            child: open(MemoryStore()..reads = (_) => Stream.error(refusal())),
          ),
        );
        expect(notices(t).single, startsWith('error · '));
        expect(notices(t).single, contains('open this screen again'));
        private();
      });
    }

    testWidgets('a failed save stays until it is closed', (t) async {
      final store = MemoryStore()..interrupt = (_) => refusal();
      await showScreen(t, GymProfile(store: store));
      await tap(t, 'Add station');
      await t.enterText(find.byType(TextFormField).first, 'Tower B');
      await tap(t, 'Save station');
      final failure = find.textContaining('Could not save this station.');
      expect(failure, findsOne);
      private();
      await t.pump(const Duration(minutes: 5));
      expect(failure, findsOne);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      expect(failure, findsNothing);
    });

    testWidgets('a routine that fails to save says so after closing', (
      t,
    ) async {
      final store = MemoryStore()..interrupt = (_) => refusal('unavailable');
      await showScreen(
        t,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RoutineEditor(store: store, gym: const [], browse: true),
                ),
              ),
              child: const Text('Routines'),
            ),
          ),
        ),
      );
      await tap(t, 'Routines');
      await tap(t, 'Review exercises');
      expect(
        notices(t),
        contains('error · Paste at least one exercise first.'),
      );
      await t.enterText(find.byType(TextField).first, 'Cable row');
      await tap(t, 'Review exercises');
      expect(notices(t), hasLength(1));
      await tap(t, 'Save routine');
      expect(find.byType(RoutineEditor), findsNothing);
      expect(find.textContaining('Could not save this routine.'), findsOne);
      private();
    });

    testWidgets(
      'opening a saved routine clears the previous validation error',
      (t) async {
        final store = MemoryStore()
          ..docs['routines/push-day'] = {
            'name': 'Push day',
            'source': 'Cable row',
            'items': [
              {
                'id': 'row',
                'exercise': 'Cable row',
                'station': '',
                'attachment': '',
              },
            ],
          };
        await showScreen(
          t,
          RoutineEditor(store: store, gym: const [], browse: true),
        );
        await tap(t, 'Review exercises');
        expect(
          notices(t),
          contains('error · Paste at least one exercise first.'),
        );
        await tap(t, 'Push day');
        expect(notices(t), isEmpty);
        expect(find.byType(RoutineExercise), findsOne);
        expect(find.text('Save routine'), findsOne);
      },
    );

    testWidgets('a record that fails to load or save says what to do', (
      t,
    ) async {
      await openRecord(
        t,
        MemoryStore()..reads = (_) => Stream.error(refusal('unavailable')),
        'full',
      );
      expect(notices(t), [
        'error · This record could not be loaded. Check your connection, then '
            'open it again.',
      ]);
      final store = MemoryStore([fullWorkout, pickleball])
        ..interrupt = (_) => refusal();
      await openRecord(t, store, 'full');
      await tap(t, 'Add recovery note');
      await tap(t, 'Save');
      expect(find.text('Enter how you recovered.'), findsOne);
      await t.enterText(find.byType(TextFormField), 'Sore');
      await tap(t, 'Save');
      expect(find.textContaining('Could not save the recovery'), findsOne);
      private();
      await t.tap(find.byTooltip('Close'));
      await openRecord(t, store, 'pickleball');
      await tap(t, 'Edit activity label');
      await t.enterText(find.byType(TextFormField), ' ');
      await tap(t, 'Save');
      expect(find.text('Enter a label.'), findsOne);
      await t.enterText(find.byType(TextFormField), 'Tennis');
      await tap(t, 'Save');
      expect(find.textContaining('Could not update this workout'), findsOne);
      private();
    });

    testWidgets('interrupted imports keep their details private', (t) async {
      final store = MemoryStore()..interrupt = (_) => refusal('unavailable');
      await showScreen(t, HistoricalImport(store: store));
      await tap(t, 'Preview sessions');
      expect(notices(t), ['error · Paste at least one session first.']);
      await t.enterText(find.byType(TextField), 'Bench press 60kg 8rps');
      await tap(t, 'Preview sessions');
      expect(
        notices(t).last,
        startsWith('error · Could not save this preview'),
      );
      await tap(t, 'Approve 1 session');
      expect(notices(t).last, startsWith('error · Save interrupted. Check'));
      private();

      await showScreen(t, WeightImport(store: store));
      await t.enterText(
        find.byType(TextField),
        'Date,Weight,Unit\n2026-01-01,70,kg',
      );
      await tap(t, 'Preview CSV');
      await tap(t, 'Save 1 valid reading');
      expect(notices(t).last, startsWith('error · Save interrupted. Check'));
      private();
    });

    testWidgets('training context asks for something to add', (t) async {
      await showScreen(t, const Scaffold(body: ObservationForm(lines: [])));
      await tap(t, 'Add');
      expect(notices(t), [
        'error · Enter an effort, a reading or an observation.',
      ]);
    });

    testWidgets('a swap without stations says where to add them', (t) async {
      await showScreen(t, const Scaffold());
      const item = <String, dynamic>{'exercise': 'Row', 'station': 'Tower B'};
      chooseSwap(t.element(find.byType(Scaffold)), item, [], [], (_) {});
      await t.pumpAndSettle();
      expect(notices(t).single, contains('Gym equipment in Profile'));
    });

    testWidgets('the rest timer says when it fails or cannot alert', (t) async {
      mockRest(t, alerts: false);
      await openJournal(t, MemoryStore());
      expect(find.text('Rest alerts are off · Enable'), findsOne);
      mockRest(t, problem: StateError(_secret));
      await openJournal(t, MemoryStore());
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(notices(t), [
        'error · The rest timer did not respond. Your note is safe.',
      ]);
      expect(find.text('Retry rest timer'), findsOne);
      private();
    });
  });
}
