import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/connection/config.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/services.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/decisions.dart';
import 'package:pawisdom/ai_settings.dart';
import 'package:pawisdom/guidance.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/main.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/model.dart';

const line = 'Bench press 10kg 12rps (easy)';

/// Holds every model answer until the test releases it.
class HeldDecider implements Decider {
  final calls = <Completer<Decision>>[];

  @override
  Future<Decision> decide(DecisionRequest request) {
    final call = Completer<Decision>();
    calls.add(call);
    return call.future;
  }

  void answer(int call, String model) => calls[call].complete(
    Decision({
      'observation_0': const YesNoAnswer(0.95),
      'kind_0': const ChoiceAnswer('effort', 0.9),
    }, model),
  );
}

// Emulator mode never reads it; the session only needs a connected record.
final record = ConnectionRecord.connect(
  null,
  ClientConfig(
    projectId: 'demo-fitness-journal',
    projectNumber: '123456789',
    appId: '1:123456789:android:abcdef',
    apiKey: 'AIza${'D' * 35}',
  ),
).markJournalOpened();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late HeldDecider held;
  late ConnectionSession session;
  late List<ConnectionRecord> saved;
  late int restarts;
  late JournalStore store;

  setUp(() async {
    await connectEmulators();
    await FirebaseAuth.instance.signOut();
    final user = (await FirebaseAuth.instance.signInAnonymously()).user!;
    store = JournalStore(user.uid);
    held = HeldDecider();
    decider = held;
    saved = [];
    restarts = 0;
    session = ConnectionSession(
      record: record,
      save: (r) async => saved.add(r),
      waitForPendingWrites: () => services.firestore.waitForPendingWrites(),
      restart: () async => restarts++,
      timeout: const Duration(seconds: 2),
    );
  });

  tearDown(() => services.firestore.enableNetwork());

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: ConnectionScope(session: session, child: const AuthGate()),
      ),
    );
    await settle(t, () => find.byType(JournalHome).evaluate().isNotEmpty);
  }

  /// Types into the note, once the draft has loaded and it accepts input.
  Future<void> enter(WidgetTester t, String text) async {
    final field = find.byKey(const ValueKey('workout-note'));
    await settle(
      t,
      () =>
          field.evaluate().isNotEmpty &&
          t.widget<TextField>(field).enabled != false,
    );
    await t.enterText(field, text);
  }

  Future<void> type(WidgetTester t, String text) async {
    await enter(t, text);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
  }

  Future<void> accountSettings(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('Profile')));
    await t.pumpAndSettle();
    final account = find.text('Account and project');
    await t.scrollUntilVisible(
      account,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(account);
    await t.tap(account);
    await t.pumpAndSettle();
    expect(find.text(session.projectId), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  }

  Future<void> disconnect(WidgetTester t) async {
    await accountSettings(t);
    await t.tap(find.text('Disconnect project'));
    await t.pumpAndSettle();
    expect(find.text('Disconnect ${session.projectId}?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Disconnect'));
    await settle(
      t,
      () =>
          session.stage == DisconnectStage.kept ||
          session.stage == DisconnectStage.disconnecting,
    );
  }

  Future<void> tab(WidgetTester t, String name) async {
    await t.tap(find.byKey(ValueKey(name)));
    await t.pumpAndSettle();
  }

  testWidgets(
    'sign out keeps the project and starts the next account with a clean journal',
    (t) async {
      await store.sessions.doc().set({
        'original': 'Private record',
        'source': 'Workout note',
      });
      await saveJevKey(store, 'fixture-only-ABCD');
      await store.draft.set({
        'id': 'private-session',
        'started': Timestamp.now(),
        'items': routineRows('Private exercise', [], () => 'selected'),
        'activeId': 'selected',
        'lines': [
          {'id': 'line', 'revision': 1, 'text': 'Private draft'},
        ],
      });
      await open(t);
      await t.pumpAndSettle();
      expect(find.text('Private draft'), findsWidgets);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('active-exercise'))).data,
        'Private exercise',
      );
      await t.ensureVisible(find.text('Rest'));
      await t.tap(find.text('Rest'));
      await t.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^1:\d\d$')), findsOneWidget);
      await tab(t, 'History');
      expect(find.text('Private record'), findsOneWidget);
      await accountSettings(t);
      await t.tap(find.text('Sign out'));
      await settle(t, () => find.text('Sign in').evaluate().isNotEmpty);
      expect(saved, isEmpty);
      expect(restarts, 0);
      expect(find.text('Account and project'), findsNothing);
      final next = (await services.auth.signInAnonymously()).user!;
      expect(next.uid, isNot(store.owner.id));
      final rest = find.widgetWithText(FilledButton, 'Rest');
      await settle(
        t,
        () =>
            rest.evaluate().isNotEmpty &&
            t.widget<FilledButton>(rest).onPressed != null,
      );
      expect(find.text('1:30'), findsOneWidget);
      expect(
        t.widget<RestTimer>(find.byType(RestTimer)).owner,
        JournalStore(next.uid).localKey,
      );
      expect(find.text('Private draft'), findsNothing);
      expect(find.text('Private exercise'), findsNothing);
      expect(find.text('Choose routine'), findsOneWidget);
      await tab(t, 'History');
      expect(find.text('Go to Today'), findsOneWidget);
      expect(find.text('Private record'), findsNothing);
      await tab(t, 'Profile');
      final ai = find.text('AI settings');
      await t.ensureVisible(ai);
      await t.tap(ai);
      // The page loads its key, and must not show the first account's meanwhile.
      await settle(t, () {
        expect(find.text('••••ABCD'), findsNothing);
        return find.text('No key saved').evaluate().isNotEmpty;
      });
    },
  );

  for (final action in ['disconnect', 'sign out']) {
    testWidgets('$action disposes an open detail and all hidden destinations', (
      t,
    ) async {
      await store.sessions.doc().set({
        'original': 'Private record',
        'source': 'Workout note',
      });
      await open(t);
      await t.pumpAndSettle();
      await type(t, 'Private draft');
      await tab(t, 'History');
      await t.tap(find.text('Private record'));
      await t.pumpAndSettle();
      expect(find.text('Record detail'), findsOneWidget);
      if (action == 'disconnect') {
        expect(await session.disconnect(), isTrue);
        await settle(t, () => find.byType(Disconnecting).evaluate().isNotEmpty);
      } else {
        await services.auth.signOut();
        await settle(t, () => find.text('Sign in').evaluate().isNotEmpty);
      }
      expect(find.byType(JournalHome, skipOffstage: false), findsNothing);
      expect(find.byType(RestTimer, skipOffstage: false), findsNothing);
      for (final label in [
        'Record detail',
        'Private draft',
        'Private record',
      ]) {
        expect(find.text(label, skipOffstage: false), findsNothing);
      }
    });
  }

  Future<Json?> draftAnnotation() async {
    final draft = await store.draft.get(const GetOptions(source: Source.cache));
    final annotations = Map<String, dynamic>.from(
      draft.data()?['annotations'] ?? {},
    );
    return annotations.isEmpty ? null : annotations.values.single;
  }

  testWidgets('a delayed model answer after a kept disconnect writes nothing, '
      'and a second disconnect runs nothing twice', (t) async {
    await open(t);
    await services.firestore.disableNetwork();
    await type(t, line);
    await settle(t, () => held.calls.length == 1);
    final first = session.generation;

    await disconnect(t);
    expect(session.stage, DisconnectStage.kept);
    expect(first.isOpen, isFalse);
    expect(session.generation.number, 2);
    await settle(
      t,
      () => find
          .textContaining('this account’s changes synced')
          .evaluate()
          .isNotEmpty,
    );
    expect(saved, isEmpty);

    // The kept connection resumes the pending line once.
    await settle(t, () => held.calls.length == 2);
    held.answer(0, 'stale-model');
    await pumpFor(t, const Duration(seconds: 1));
    expect((await draftAnnotation())!['state'], 'pending');

    held.answer(1, 'fresh-model');
    await settle(
      t,
      () => find.textContaining('via fresh-model').evaluate().isNotEmpty,
    );
    final fresh = (await draftAnnotation())!;
    expect(fresh['annotation']['context']['model'], 'fresh-model');

    // Still offline: the second disconnect keeps the connection again.
    await disconnect(t);
    expect(session.stage, DisconnectStage.kept);
    expect(session.generation.number, 3);
    await pumpFor(t, const Duration(seconds: 2));
    expect(held.calls, hasLength(2));

    await services.firestore.enableNetwork();
    await services.firestore.waitForPendingWrites();
    await disconnect(t);
    expect(session.stage, DisconnectStage.disconnecting);
    expect(saved.single.phase, ConnectionPhase.disconnecting);
    expect(restarts, 1);
    expect(find.byType(JournalHome), findsNothing);
    final server = await store.draft.get(
      const GetOptions(source: Source.server),
    );
    final annotation = Map<String, dynamic>.from(server.data()!['annotations'])
        .values
        .single;
    expect(annotation['annotation']['context']['model'], 'fresh-model');
  });

  testWidgets(
    'a debounced preview cancelled by disconnect never asks a model',
    (t) async {
      await open(t);
      await enter(t, line);
      // Settling here can outlast the 800 ms debounce on a slow device, so
      // disconnect at once, while the preview timer is still waiting.
      expect(held.calls, isEmpty);
      unawaited(session.disconnect());
      await settle(t, () => session.stage == DisconnectStage.disconnecting);
      await pumpFor(t, const Duration(seconds: 2));
      expect(held.calls, isEmpty);
      final server = await store.draft.get(
        const GetOptions(source: Source.server),
      );
      expect(
        Map<String, dynamic>.from(server.data()!['annotations']).values.single,
        containsPair('state', 'pending'),
      );
    },
  );

  testWidgets('a finished session listener racing disconnect resumes once', (
    t,
  ) async {
    final finished = store.sessions.doc();
    final lines = <Json>[
      {'id': 'line', 'revision': 1, 'text': line},
    ];
    await finished.set({
      'id': finished.id,
      'original': line,
      'lines': lines,
      'date': Timestamp.now(),
      'source': 'Workout note',
      'annotations': annotateLines(lines, defaultRules, {}),
      'interpretationRules': defaultRules,
      'awaitingModel': true,
    });
    await open(t);
    await settle(t, () => held.calls.length == 1);

    // An unrelated offline edit keeps the disconnect from settling.
    await services.firestore.disableNetwork();
    unawaited(
      store.writer.set(store.owner.collection('settings').doc('gym'), {
        'stations': [],
      }),
    );
    await disconnect(t);
    expect(session.stage, DisconnectStage.kept);
    held.answer(0, 'stale-model');
    await pumpFor(t, const Duration(seconds: 1));
    var cached = await finished.get(const GetOptions(source: Source.cache));
    expect(cached.data()!['awaitingModel'], isTrue);
    expect(cached.data()!['annotations']['line']['state'], 'pending');

    // Offline, the kept journal ignores cached snapshots; online, it resumes.
    expect(held.calls, hasLength(1));
    await services.firestore.enableNetwork();
    await settle(t, () => held.calls.length == 2);
    held.answer(1, 'fresh-model');
    final done = await finished
        .snapshots()
        .firstWhere((d) => d.data()?['awaitingModel'] == false)
        .timeout(const Duration(seconds: 30));
    expect(
      done.data()!['annotations']['line']['annotation']['context']['model'],
      'fresh-model',
    );
    await pumpFor(t, const Duration(seconds: 2));
    expect(held.calls, hasLength(2));
  });

  testWidgets(
    'an old signed-out account queue survives disconnect and recovers',
    (t) async {
      await services.auth.signOut();
      final emailA =
          'legacy-${DateTime.now().microsecondsSinceEpoch}@example.com';
      final accountA = await services.auth.createUserWithEmailAndPassword(
        email: emailA,
        password: 'demo-password-1',
      );
      final uidA = accountA.user!.uid;
      final ref = services.firestore
          .collection('users')
          .doc(uidA)
          .collection('state')
          .doc('legacy-recovery');

      await services.firestore.disableNetwork();
      final localWrite = ref.snapshots().firstWhere(
        (snapshot) => snapshot.data()?['draft'] == 'legacy offline draft',
      );
      final pendingWrite = ref.set({'draft': 'legacy offline draft'});
      expect(
        (await localWrite.timeout(const Duration(seconds: 10))).data(),
        containsPair('draft', 'legacy offline draft'),
      );

      // Simulate a pre-migration build that signed out without a write barrier.
      await services.auth.signOut();
      await services.auth.signInAnonymously();
      final migrated = ConnectionRecord.migrate(
        null,
        record.config!,
      ).completeMigration();
      session = ConnectionSession(
        record: migrated,
        save: (r) async => saved.add(r),
        waitForPendingWrites: () => services.firestore.waitForPendingWrites(),
        restart: () async => restarts++,
        timeout: const Duration(seconds: 3),
      );

      expect(await session.disconnect(), isTrue);
      expect(session.record.phase, ConnectionPhase.disconnecting);
      expect(session.record.persistenceSafetyEstablished, isFalse);
      expect(saved.single.phase, ConnectionPhase.disconnecting);

      // Cleanup signs out the active account but deliberately retains Firestore
      // persistence; the queued mutation remains associated with account A.
      await services.auth.signOut();
      final disconnected = session.record.finishDisconnect();
      expect(disconnected.persistenceSafetyEstablished, isFalse);
      await services.firestore.enableNetwork();
      await services.auth.signInWithEmailAndPassword(
        email: emailA,
        password: 'demo-password-1',
      );
      await services.firestore.waitForPendingWrites().timeout(
        const Duration(seconds: 30),
      );
      await pendingWrite.timeout(const Duration(seconds: 30));
      expect(
        (await ref.get(const GetOptions(source: Source.server))).data(),
        containsPair('draft', 'legacy offline draft'),
      );

      final reconnected = ConnectionRecord.connect(
        disconnected,
        record.config!,
      ).markJournalOpened();
      expect(reconnected.persistenceSafetyEstablished, isFalse);
      session = ConnectionSession(
        record: reconnected,
        save: (r) async => saved.add(r),
        waitForPendingWrites: () => services.firestore.waitForPendingWrites(),
        restart: () async => restarts++,
        timeout: const Duration(seconds: 3),
      );
      expect(await session.disconnect(), isTrue);
      expect(session.record.phase, ConnectionPhase.disconnecting);
      expect(session.record.persistenceSafetyEstablished, isFalse);
    },
  );
}

/// Pumps frames until [done] holds. Progress indicators never settle, so this
/// replaces pumpAndSettle while a disconnect runs.
Future<void> settle(
  WidgetTester t,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final clock = Stopwatch()..start();
  while (!done()) {
    if (clock.elapsed > timeout) fail('Timed out waiting for the app');
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpFor(WidgetTester t, Duration duration) async {
  final clock = Stopwatch()..start();
  while (clock.elapsed < duration) {
    await t.pump(const Duration(milliseconds: 100));
  }
}
