import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/connection/config.dart';
import 'package:pawisdom/connection/record.dart';
import 'package:pawisdom/connection/session.dart';
import 'package:pawisdom/updates/checks.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/updates/download.dart';
import 'package:pawisdom/updates/release.dart';
import 'package:pawisdom/updates/settings.dart';

class _Store extends Fake implements JournalStore {}

class _Transfer extends Download {
  _Transfer(super.release);
  final finish = Completer<File>();
  @override
  Future<File> fetch(void Function(int, int?) progress, {File? target}) =>
      finish.future;
}

class _UnavailableJournal extends StatefulWidget {
  const _UnavailableJournal({required this.update, required this.draft});
  final UpdateState update;
  final Stream<void> draft;

  @override
  State<_UnavailableJournal> createState() => _UnavailableJournalState();
}

class _UnavailableJournalState extends State<_UnavailableJournal> {
  late final StreamSubscription<void> subscription;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    subscription = widget.draft.listen(
      (_) {},
      onError: (Object _) {
        widget.update.workout = () => true;
        if (mounted) setState(() => failed = true);
      },
    );
  }

  @override
  void dispose() {
    subscription.cancel();
    widget.update.workout = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: const [UpdateSettings()]),
    body: Text(failed ? 'Draft read failed before first snapshot' : 'Loading'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, int> prefs;
  late DateTime now;
  late int calls;
  late Future<Release?> Function(int) reader;
  Checks checks({bool enabled = true}) => Checks(
    enabled: enabled,
    now: () => now,
    reader: (code) {
      calls++;
      expect(code, 8);
      return reader(code);
    },
  );
  setUp(() {
    calls = 0;
    now = DateTime.utc(2026);
    prefs = {'installed': 8, 'attempt': 0, 'skip': 0};
    reader = (_) async => const Release('1.2.3', 9, '**plain notes**');
    messenger.setMockMethodCallHandler(updatesChannel, (call) async {
      if (call.method == 'startup') return false;
      if (call.method == 'state') return prefs;
      prefs[call.method] = call.arguments;
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(updatesChannel, null));
  test('private builds never request updates', () async {
    final c = checks(enabled: false);
    await c.check();
    await c.check(manual: true);
    expect(calls, 0);
    expect(prefs['attempt'], 0);
  });
  test(
    'coalesce, persist, respect rollback and allow exact 24 hours',
    () async {
      final c = checks();
      await Future.wait([c.check(), c.check(), c.check(manual: true)]);
      expect(calls, 1);
      final start = now;
      now = start.subtract(const Duration(days: 2));
      await checks().check();
      now = start.add(const Duration(hours: 24, milliseconds: -1));
      await checks().check();
      expect(calls, 1);
      await c.check(manual: true);
      expect(calls, 2);
      now = now.add(const Duration(milliseconds: 1));
      await checks().check();
      expect(calls, 3);
    },
  );
  Future<UpdateState> launch(
    WidgetTester tester, {
    bool busy = false,
    bool edit = false,
    Download Function(Release) create = Download.new,
  }) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final key = GlobalKey<UpdateState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: UpdateHost(
          key: key,
          createDownload: create,
          checks: checks(),
          child: Scaffold(
            appBar: AppBar(actions: const [UpdateSettings()]),
            body: TextField(autofocus: edit),
          ),
        ),
      ),
    );
    key.currentState!.workout = () => busy;
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  final notes = find.text('**plain notes**');
  Future<UpdateState> shell(
    WidgetTester t, {
    Download Function(Release) create = Download.new,
  }) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final key = GlobalKey<UpdateState>();
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: UpdateHost(
          key: key,
          checks: checks(),
          createDownload: create,
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => JournalShell(
                store: _Store(),
                records: () => Stream.value([]),
                refresh: () {},
                today: const TextField(),
                profile: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AppUpdates()),
                    ),
                    child: const Text('App updates'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return key.currentState!;
  }

  Future<void> visit(WidgetTester t, String name) async {
    await t.tap(find.byKey(ValueKey(name)));
    await t.pumpAndSettle();
  }

  for (final tab in ['History', 'Progress', 'Profile']) {
    testWidgets('one eligible prompt on $tab', (t) async {
      final result = Completer<Release?>();
      reader = (_) => result.future;
      final state = await shell(t);
      await visit(t, tab);
      result.complete(const Release('1.2.3', 9, '**plain notes**'));
      await t.pumpAndSettle();
      expect(notes, findsOneWidget);
      await t.tap(find.text('Later'));
      await t.pumpAndSettle();
      state.refresh();
      await visit(t, 'Today');
      expect(notes, findsNothing);
      expect(calls, 1);
    });
  }

  testWidgets(
    'editing, unknown rest and active workouts defer the same offer',
    (t) async {
      final result = Completer<Release?>();
      reader = (_) => result.future;
      final state = await shell(t);
      await t.enterText(find.byType(TextField), 'draft');
      result.complete(const Release('1.2.3', 9, '**plain notes**'));
      await t.pumpAndSettle();
      expect(notes, findsNothing);
      state.workout = () => restBlocksUpdates(RestStatus.unknown);
      await visit(t, 'History');
      expect(notes, findsNothing);
      state.workout = () => true;
      await visit(t, 'Profile');
      expect(notes, findsNothing);
      await t.tap(find.text('App updates'));
      await t.pumpAndSettle();
      await t.tap(find.text('View update details'));
      await t.pumpAndSettle();
      expect(find.textContaining('**plain notes**'), findsOneWidget);
      expect(find.text('Download'), findsNothing);
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      state.workout = () => false;
      state.refresh();
      await t.pumpAndSettle();
      expect(notes, findsOneWidget);
    },
  );

  testWidgets(
    'manual check in Profile and one cancellable transfer across tabs',
    (t) async {
      reader = (_) async =>
          calls == 1 ? null : const Release('1.2.3', 9, '**plain notes**');
      late _Transfer job;
      final state = await shell(
        t,
        create: (release) => job = _Transfer(release),
      );
      await visit(t, 'Profile');
      await t.tap(find.text('App updates'));
      await t.pumpAndSettle();
      await t.tap(find.text('Check for updates'));
      await t.pumpAndSettle();
      await t.tap(find.text('Download'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      state.received = 42;
      state.total = 100;
      state.refresh();
      for (final tab in ['Today', 'History', 'Progress', 'Profile']) {
        await visit(t, tab);
        expect(state.transfer, same(job));
        expect(find.text('Downloading · 42%'), findsOneWidget);
        expect(find.text('Cancel').hitTestable(), findsOneWidget);
      }
      await t.tap(find.text('Cancel'));
      expect(job.cancelled, isTrue);
      job.finish.complete(File('fixture'));
      await t.pumpAndSettle();
      expect(state.transfer, isNull);
    },
  );

  testWidgets(
    'Later lasts until next eligible launch, Skip persists but Settings bypasses',
    (tester) async {
      await launch(tester);
      expect(notes, findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      await launch(tester);
      expect(notes, findsNothing);
      now = now.add(const Duration(days: 1));
      await launch(tester);
      await tester.tap(find.text('Skip this version'));
      await tester.pumpAndSettle();
      now = now.add(const Duration(days: 1));
      await launch(tester);
      expect(notes, findsNothing);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check for updates'));
      await tester.pumpAndSettle();
      expect(notes, findsOneWidget);
    },
  );
  testWidgets('wait for a workout to finish', (tester) async {
    final state = await launch(tester, busy: true);
    expect(notes, findsNothing);
    state.workout = () => false;
    state.refresh();
    await tester.pumpAndSettle();
    expect(notes, findsOneWidget);
  });
  testWidgets(
    'a timed-out sign-out leaves read-only update recovery available',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final key = GlobalKey<UpdateState>();
      final draft = Stream<void>.error(StateError('permission-denied'));
      final pendingWrites = Completer<void>();
      final session = ConnectionSession(
        record: ConnectionRecord.connect(
          null,
          const ClientConfig(
            projectId: 'demo-pawisdom-a',
            projectNumber: '123456789012',
            appId: '1:123456789012:android:0123456789abcdef',
            apiKey: 'test',
          ),
        ).markJournalOpened(),
        save: (_) async {},
        waitForPendingWrites: () => pendingWrites.future,
        restart: () async {},
        timeout: const Duration(milliseconds: 1),
      );
      addTearDown(session.dispose);
      final signedIn = ValueNotifier(true);
      addTearDown(signedIn.dispose);
      Widget app() => MaterialApp(
        theme: journalTheme(Brightness.light),
        home: UpdateHost(
          key: key,
          checks: checks(),
          child: ConnectionScope(
            session: session,
            child: ValueListenableBuilder<bool>(
              valueListenable: signedIn,
              builder: (context, isSignedIn, _) => isSignedIn
                  ? _UnavailableJournal(
                      update: UpdateHost.of(context)!,
                      draft: draft,
                    )
                  : Scaffold(
                      appBar: AppBar(actions: const [UpdateSettings()]),
                      body: const Text('Sign in'),
                    ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final state = key.currentState!;
      expect(
        find.text('Draft read failed before first snapshot'),
        findsOneWidget,
      );
      expect(state.safe, isFalse);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check for updates'));
      await tester.pumpAndSettle();
      expect(state.offer, isNotNull);
      expect(notes, findsNothing, reason: 'unknown journal state stays unsafe');
      expect(
        find.textContaining('choose View update details in Settings'),
        findsOneWidget,
      );

      var signOutCalled = false;
      final signOut = session.signOut(() async {
        signOutCalled = true;
        signedIn.value = false;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2));
      expect(await signOut, isFalse);
      expect(session.stage, DisconnectStage.kept);
      expect(session.closed, isFalse);
      expect(signOutCalled, isFalse);
      expect(signedIn.value, isTrue);
      expect(pendingWrites.isCompleted, isFalse);
      expect(state.safe, isFalse, reason: 'the failed draft stays unsafe');
      expect(
        find.text('Draft read failed before first snapshot'),
        findsOneWidget,
        reason: 'a refused sign-out keeps the connected journal mounted',
      );

      state.downloaded = state.offer;
      final platformCalls = <String>[];
      messenger.setMockMethodCallHandler(updatesChannel, (call) async {
        platformCalls.add(call.method);
        return null;
      });
      await state.resumeInstall();
      expect(
        platformCalls,
        isEmpty,
        reason: 'unknown workout state blocks installation',
      );
      expect(state.installing, isFalse);
      expect(notes, findsNothing, reason: 'automatic prompts remain deferred');

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View update details'));
      expect(state.showing, isTrue);
      expect(state.offer, isNotNull);
      await tester.pumpAndSettle();
      expect(find.textContaining('**plain notes**'), findsOneWidget);
      expect(
        find.textContaining('restore Firebase project access'),
        findsOneWidget,
      );
      expect(find.text('Download'), findsNothing);
      expect(find.text('Install'), findsNothing);
      expect(find.text('Skip this version'), findsNothing);
      expect(
        state.offer,
        isNotNull,
        reason: 'read-only viewing retains the offer',
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      pendingWrites.complete();
      session.dismiss();
      final recoveredSignOut = session.signOut(() async {
        signOutCalled = true;
        signedIn.value = false;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2));
      expect(await recoveredSignOut, isTrue);
      await tester.pumpAndSettle();
      expect(signOutCalled, isTrue);
      expect(signedIn.value, isFalse);
      expect(state.safe, isTrue);
      expect(notes, findsOneWidget);
    },
  );
  testWidgets('defer during editing', (tester) async {
    await launch(tester, edit: true);
    await tester.enterText(find.byType(TextField), 'unsaved');
    expect(notes, findsNothing);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(notes, findsOneWidget);
  });

  testWidgets(
    'a manual check supersedes a queued offer and cancellation owns cleanup',
    (tester) async {
      const release = Release('1.2.3', 9, '**plain notes**');
      final manual = Completer<Release?>();
      reader = (code) => calls == 1 ? Future.value(release) : manual.future;
      final jobs = <_Transfer>[];
      final state = await launch(
        tester,
        busy: true,
        create: (r) {
          final job = _Transfer(r);
          jobs.add(job);
          return job;
        },
      );
      expect(calls, 1);
      expect(notes, findsNothing);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check for updates'));
      await tester.pump();
      expect(state.checking, isTrue);

      state.workout = () => false;
      state.refresh();
      await tester.pump();
      expect(
        notes,
        findsNothing,
        reason: 'the old queued offer was invalidated',
      );

      manual.complete(release);
      await tester.pumpAndSettle();
      expect(notes, findsOneWidget);
      await tester.tap(find.text('Download'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(jobs, hasLength(1));
      expect(state.transfer, same(jobs.single));
      expect(notes, findsNothing, reason: 'no second update prompt is shown');

      final actions = <String>[];
      messenger.setMockMethodCallHandler(updatesChannel, (call) async {
        actions.add(call.method);
        if (call.method == 'state') return prefs;
        if (call.method == 'verify') return true;
        return null;
      });
      await state.check(requested: true);
      await state.download(release);
      expect(calls, 2, reason: 'checks are ignored during a transfer');
      expect(jobs, hasLength(1));
      expect(actions, isEmpty, reason: 'no second operation touched the APK');

      await tester.tap(find.byTooltip('Cancel download (0 KB)'));
      jobs.single.finish.complete(File('fixture'));
      await tester.pumpAndSettle();
      expect(state.transfer, isNull);
      expect(actions, ['cleanup']);
      expect(find.textContaining('Download failed'), findsNothing);
      expect(notes, findsNothing);
    },
  );

  testWidgets('manual discovery cannot race a retained APK install', (
    tester,
  ) async {
    const release = Release('1.2.3', 9, '**plain notes**');
    const next = Release('1.2.4', 10, 'next notes');
    final manual = Completer<Release?>();
    reader = (code) => calls == 1 ? Future.value(release) : manual.future;
    late _Transfer job;
    final state = await launch(tester, create: (r) => job = _Transfer(r));
    final actions = <String>[];
    messenger.setMockMethodCallHandler(updatesChannel, (call) async {
      actions.add(call.method);
      if (call.method == 'state') return prefs;
      if (call.method == 'verify') return true;
      if (call.method == 'allowed') return true;
      return null;
    });

    await tester.tap(find.text('Download'));
    await tester.pump();
    job.finish.complete(File('fixture'));
    await tester.pumpAndSettle();
    expect(state.downloaded, same(release));
    expect(
      find.text('Pawisdom 1.2.3 downloaded and verified.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check for updates'));
    await tester.pump();
    expect(state.checking, isTrue);
    await state.resumeInstall();
    expect(state.installing, isFalse);
    expect(actions, ['verify', 'state']);

    manual.complete(next);
    await tester.pumpAndSettle();
    expect(find.text('next notes'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume update'));
    await tester.pumpAndSettle();
    expect(actions, ['verify', 'state', 'allowed', 'verify', 'install']);
  });

  testWidgets(
    'workout beginning during download defers installation until explicit resume',
    (tester) async {
      late _Transfer job;
      final state = await launch(tester, create: (r) => job = _Transfer(r));
      final actions = <String>[];
      messenger.setMockMethodCallHandler(updatesChannel, (call) async {
        actions.add(call.method);
        return call.method == 'install' ? null : true;
      });
      await tester.tap(find.text('Download'));
      await tester.pump(const Duration(milliseconds: 500));
      state.workout = () => true;
      job.finish.complete(File('fixture'));
      await tester.pumpAndSettle();
      expect(actions, ['verify']);
      expect(find.text('Install'), findsNothing);
      state.workout = () => false;
      state.refresh();
      await tester.pumpAndSettle();
      expect(actions, ['verify']);
      await tester.tap(find.text('Install'));
      await tester.pumpAndSettle();
      expect(actions, ['verify', 'allowed', 'verify', 'install']);
    },
  );

  testWidgets('a declined install says so and can be retried', (tester) async {
    late _Transfer job;
    final state = await shell(tester, create: (r) => job = _Transfer(r));
    final actions = <String>[];
    var allowed = false;
    messenger.setMockMethodCallHandler(updatesChannel, (call) async {
      actions.add(call.method);
      return switch (call.method) {
        'verify' => true,
        'allowed' => allowed,
        _ => null,
      };
    });
    await tester.tap(find.text('Download'));
    await tester.pump(const Duration(milliseconds: 500));
    job.finish.complete(File('fixture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Install'));
    // The progress ring keeps turning behind the question.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Allow Pawisdom to install updates?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(actions, isNot(contains('install')));
    expect(state.downloaded, isNotNull);

    // The reason stays on the App updates page after the message has gone.
    await visit(tester, 'Profile');
    await tester.tap(find.text('App updates'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Warning · Install permission was not granted. Retry from Settings.',
      ),
      findsOneWidget,
    );
    allowed = true;
    await tester.tap(find.text('Resume update'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Warning ·'), findsNothing);
  });
}
