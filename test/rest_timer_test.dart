import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/today_editor.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/updates/checks.dart';
import 'package:pawisdom/updates/settings.dart';

Map<String, dynamic> _state(int deadline) => {
  'seconds': 90,
  'deadline': deadline,
  'alerts': true,
  'exact': true,
  'announced': 0,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(RestTimer.channel, null);
    messenger.setMockMethodCallHandler(updatesChannel, null);
  });

  testWidgets('a restored empty draft stays unsafe until rest expires', (
    tester,
  ) async {
    final delayedRead = Completer<Map<String, dynamic>?>();
    var now = 100000;
    var status = RestStatus.unknown;
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      expect(call.method, 'read');
      return delayedRead.future;
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final key = GlobalKey<UpdateState>();
    await tester.pumpWidget(
      MaterialApp(
        home: UpdateHost(
          key: key,
          checks: Checks(enabled: false),
          child: Scaffold(
            body: RestTimer(
              owner: 'project/account',
              session: 'restored-session',
              onStart: () {},
              now: () => now,
              onStatus: (value) => status = value,
            ),
          ),
        ),
      ),
    );
    final update = key.currentState!;
    // The restored draft is empty and ready; only an authoritative idle rest
    // status can make it safe for an update prompt or installer handoff.
    update.workout = () => restBlocksUpdates(status);
    expect(status, RestStatus.unknown);
    expect(update.safe, isFalse);

    delayedRead.complete(_state(now + 1000));
    await tester.pump();
    await tester.pump();
    expect(status, RestStatus.running);
    expect(update.safe, isFalse);

    now += 1000;
    await tester.pump(const Duration(milliseconds: 250));
    expect(status, RestStatus.idle);
    expect(update.safe, isTrue);
  });

  testWidgets('a failed rest read stays unsafe until retry succeeds', (
    tester,
  ) async {
    var reads = 0;
    var status = RestStatus.unknown;
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      expect(call.method, 'read');
      if (reads++ == 0) throw PlatformException(code: 'offline');
      return _state(0);
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final key = GlobalKey<UpdateState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: UpdateHost(
          key: key,
          checks: Checks(enabled: false),
          child: Scaffold(
            body: RestTimer(
              owner: 'project/account',
              session: 'restored-session',
              onStart: () {},
              onStatus: (value) => status = value,
            ),
          ),
        ),
      ),
    );
    final update = key.currentState!..workout = () => restBlocksUpdates(status);
    await tester.pumpAndSettle();
    expect(status, RestStatus.unavailable);
    expect(update.safe, isFalse);
    expect(find.text('Retry rest timer'), findsOneWidget);

    await tester.tap(find.text('Retry rest timer'));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(status, RestStatus.idle);
    expect(update.safe, isTrue);
  });

  testWidgets(
    'unknown status refreshes safely on mount and session replacement',
    (tester) async {
      final reads = <Completer<Map<String, dynamic>?>>[];
      final session = ValueNotifier('first');
      var status = RestStatus.unknown;
      messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
        expect(call.method, 'read');
        final read = Completer<Map<String, dynamic>?>();
        reads.add(read);
        return read.future;
      });
      messenger.setMockMethodCallHandler(updatesChannel, (call) async {
        if (call.method == 'startup') return false;
        if (call.method == 'state') {
          return {'installed': 8, 'attempt': 0, 'skip': 0};
        }
        return null;
      });
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final key = GlobalKey<UpdateState>();
      await tester.pumpWidget(
        MaterialApp(
          home: UpdateHost(
            key: key,
            checks: Checks(enabled: true, reader: (_) async => null),
            child: Scaffold(
              appBar: AppBar(actions: const [UpdateSettings()]),
              body: Builder(
                builder: (context) {
                  final update = UpdateHost.of(context)!;
                  return ValueListenableBuilder<String>(
                    valueListenable: session,
                    builder: (context, value, _) => RestTimer(
                      key: ValueKey(value),
                      owner: 'project/account',
                      session: value,
                      onStart: () {},
                      onStatus: (value) {
                        status = value;
                        update.refresh();
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      expect(status, RestStatus.unknown);
      expect(reads, hasLength(1));
      expect(find.byTooltip('Settings'), findsOneWidget);

      reads.first.complete(_state(0));
      await tester.pump();
      await tester.pump();
      expect(status, RestStatus.idle);

      session.value = 'replacement';
      await tester.pump();
      expect(status, RestStatus.unknown);
      expect(reads, hasLength(2));
      expect(tester.takeException(), isNull);

      reads.last.complete(_state(0));
      await tester.pump();
      await tester.pump();
      expect(status, RestStatus.idle);
      expect(tester.takeException(), isNull);
      session.dispose();
    },
  );
  testWidgets(
    'typing at 320 dp and 200% keeps one running timer and the caret',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 680);
      addTearDown(t.view.reset);
      final statuses = <RestStatus>[];
      final requests = <String>[];
      messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
        requests.add(call.method);
        return _state(48000);
      });
      final note = TextEditingController();
      addTearDown(note.dispose);
      final details = ValueNotifier('Pending');
      addTearDown(details.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: JournalShell(
            store: _Store(),
            records: () => Stream.value([]),
            profile: const SizedBox(),
            refresh: () {},
            today: RestTimer(
              owner: 'account',
              session: 'session',
              now: () => 0,
              onStart: () => fail('unexpected set'),
              onStatus: statuses.add,
              builder: (rest) => TodayEditor(
                note: note,
                onChanged: (_) {},
                onFinish: () {},
                onRoutine: () {},
                onContext: () {},
                exercise: 'Bench press',
                target: '60 kg × 8',
                rest: rest,
                details: ValueListenableBuilder(
                  valueListenable: details,
                  builder: (_, value, _) => Text(value),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final field = find.byType(TextField);
      await t.ensureVisible(field);
      await t.showKeyboard(field);
      final value = TextEditingValue(
        text: List.filled(16, 'Bench').join('\n'),
        selection: const TextSelection.collapsed(offset: 11),
        composing: const TextRange(start: 6, end: 11),
      );
      t.testTextInput.updateEditingValue(value);
      t.view.viewInsets = const FakeViewPadding(bottom: 320);
      await t.pumpAndSettle();
      // The keyboard covers the navigation bar.
      expect(
        t.getTopLeft(find.byKey(const ValueKey('History'))).dy,
        greaterThanOrEqualTo(680 - 320),
      );
      for (final label in ['Bench press', '0:48', '60 kg × 8', 'Finish']) {
        expect(find.text(label), findsOneWidget);
      }
      final editable = t.state<EditableTextState>(find.byType(EditableText));
      final render = editable.renderEditable;
      Offset caret() => render.localToGlobal(
        render.getLocalRectForCaret(value.selection.extent).bottomLeft,
      );
      final before = caret();
      expect(before.dy, inInclusiveRange(65, 360 - 48));
      details.value = 'Reviewed';
      await t.pumpAndSettle();
      expect(caret(), before);
      expect(editable.widget.focusNode.hasFocus, isTrue);
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(note.value, value);
      expect(
        find.byKey(const ValueKey('History')).hitTestable(),
        findsOneWidget,
      );
      expect(requests, ['read']);
      expect(statuses, [RestStatus.unknown, RestStatus.running]);
    },
  );

  testWidgets(
    'duration changes adjust the original deadline and resume never logs a set',
    (t) async {
      var deadline = 90000;
      var now = 10000;
      var reads = 0;
      messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
        if (call.method == 'read') reads++;
        if (call.method == 'schedule') deadline = call.arguments['deadline'];
        return _state(deadline);
      });
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RestTimer(
              owner: 'owner',
              session: 'session',
              now: () => now,
              onStart: () => fail('unexpected set'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Rest length'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '120');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(deadline, 120000);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = 130000;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(reads, 3);
      expect(find.text('Rest complete'), findsOneWidget);
    },
  );

  testWidgets('presets save in one tap and custom rests are validated', (
    t,
  ) async {
    var state = _state(90000);
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      state = {
        ...state,
        if (call.method == 'duration') 'seconds': call.arguments['seconds'],
        if (call.method == 'schedule') 'deadline': call.arguments['deadline'],
      };
      return state;
    });
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: RestTimer(
            owner: 'owner',
            session: 'session',
            now: () => 10000,
            onStart: () => fail('unexpected set'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> open() async {
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is Tooltip && w.message == 'Rest duration',
        ),
      );
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isFalse);
      expect(find.bySemanticsLabel('Custom seconds'), findsOneWidget);
    }

    await open();
    for (final label in ['0:40', '1:00', '1:30', '2:00', '3:00', '5:00']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.widgetWithText(FilledButton, '1:30'), findsOneWidget);
    await t.tap(find.text('0:40'));
    await t.pumpAndSettle();
    expect(find.text('Rest duration'), findsNothing);
    expect((state['seconds'], state['deadline']), (40, 40000));

    await open();
    await t.enterText(find.byType(TextFormField), '0');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Enter 1 to 3600 seconds.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '75');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(state['seconds'], 75);
  });

  testWidgets('idle rest duration uses its current spoken label', (t) async {
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      return _state(0);
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RestTimer(
            owner: 'owner',
            session: 'session',
            now: () => 100000,
            onStart: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Rest\n1 minute 30 seconds'), findsOneWidget);
  });

  group('a finished rest', () {
    late int now, deadline;
    late List<String> calls;
    var spoken = false;
    setUp(() => spoken = false);

    Future<void> open(WidgetTester t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(400, 880);
      addTearDown(t.view.reset);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      calls = [];
      messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
        calls.add(call.method);
        return {..._state(deadline), 'spoken': spoken};
      });
      final note = TextEditingController(text: 'Bench');
      addTearDown(note.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: Scaffold(
            body: RestTimer(
              owner: 'owner',
              session: 'session',
              now: () => now,
              onStart: () => calls.add('start'),
              builder: (rest) => TodayEditor(
                note: note,
                onChanged: (_) {},
                onFinish: () {},
                onRoutine: () {},
                onContext: () {},
                exercise: 'Bench press',
                target: '60 kg × 8',
                rest: rest,
                details: const SizedBox(),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    final notice = find.text('Rest complete');
    Future<void> expire(WidgetTester t) async {
      now = deadline;
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
    }

    testWidgets('shows briefly in the header line and moves nothing', (
      t,
    ) async {
      now = 0;
      deadline = 48000;
      await open(t);
      expect(find.text('0:48'), findsOneWidget);
      await expire(t);
      expect(find.text('0:48'), findsNothing);
      expect(notice, findsOneWidget);
      expect(find.byTooltip('Dismiss rest'), findsNothing);
      // It shares Finish's line, so it can't push the note down.
      expect(
        t.getCenter(notice).dy,
        closeTo(t.getCenter(find.text('Finish')).dy, 4),
      );
      expect(t.getSize(notice).height, lessThan(32));
      expect(find.text('Rest').hitTestable(), findsOneWidget);
      final field = t.getTopLeft(find.byType(TextField));
      await t.pump(restNotice);
      await t.pumpAndSettle();
      expect(notice, findsNothing);
      expect(find.byTooltip('Routine').hitTestable(), findsOneWidget);
      expect(t.getTopLeft(find.byType(TextField)), field);
      // Clearing the native timer would also cancel a late alert.
      expect(calls, ['read']);

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(calls, ['read', 'read']);
      expect(notice, findsNothing);
    });

    testWidgets('takes the countdown\'s place while typing', (t) async {
      now = 0;
      deadline = 48000;
      await open(t);
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = const FakeViewPadding(bottom: 320);
      await t.pumpAndSettle();
      final field = t.getTopLeft(find.byType(TextField));
      await expire(t);
      expect(notice, findsOneWidget);
      expect(find.text('Bench press').hitTestable(), findsOneWidget);
      expect(t.getTopLeft(find.byType(TextField)), field);
      await t.pump(restNotice);
      await t.pumpAndSettle();
      expect(notice, findsNothing);
      expect(t.getTopLeft(find.byType(TextField)), field);
    });

    /// What a screen reader hears from the app over a rest of 90 seconds.
    Future<List<String>> listenToRest(WidgetTester t) async {
      now = 0;
      deadline = 90000;
      final semantics = t.ensureSemantics();
      final heard = <String>[];
      messenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        (message) async {
          heard.add('$message');
          return null;
        },
      );
      addTearDown(
        () => messenger.setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
      );
      // Android speaks a live region when it appears or its label changes.
      var regions = <int, String>{};
      void listen() {
        final next = <int, String>{};
        bool visit(SemanticsNode node) {
          if (node.flagsCollection.isLiveRegion) {
            next[node.id] = node.label;
            if (node.label.isNotEmpty && regions[node.id] != node.label) {
              heard.add(node.label);
            }
          }
          node.visitChildren(visit);
          return true;
        }

        visit(
          t
              .binding
              .renderViews
              .single
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!,
        );
        regions = next;
      }

      Future<void> tick(int milliseconds) async {
        now += milliseconds;
        await t.pump(Duration(milliseconds: milliseconds));
        listen();
      }

      Future<void> keyboard(bool open) async {
        t.view.viewInsets = open
            ? const FakeViewPadding(bottom: 320)
            : FakeViewPadding.zero;
        for (var frame = 0; frame < 10; frame++) {
          await t.pump(const Duration(milliseconds: 50));
          listen();
        }
      }

      await open(t);
      listen();
      final read = <String>{};
      for (var second = 0; second < 89; second++) {
        if (second == 30) {
          await t.showKeyboard(find.byType(TextField));
          await keyboard(true);
        }
        if (second == 60) await keyboard(false);
        await tick(1000);
        final left = RegExp(r'Rest, [\w ]+ left');
        read.add(
          left.stringMatch(
            t.getSemantics(find.text(restClock(89 - second))).label,
          )!,
        );
      }
      expect(read, hasLength(89));
      expect(
        read,
        containsAll([
          'Rest, 1 minute 1 second left',
          'Rest, 1 minute left',
          'Rest, 59 seconds left',
        ]),
      );
      expect(heard, isEmpty);

      await tick(1000);
      await tick(200);
      // The header is laid out again, which must not repeat the notice.
      await keyboard(true);
      await keyboard(false);
      expect(notice, findsOneWidget);
      // Focus that leaves the countdown must not find it a second time.
      expect(
        find.bySemanticsLabel('Rest complete'),
        spoken ? findsNothing : findsOneWidget,
      );
      await t.pump(restNotice);
      await t.pumpAndSettle();
      listen();
      expect(notice, findsNothing);
      semantics.dispose();
      return heard;
    }

    testWidgets('is announced once, after a silent rest', (t) async {
      expect(await listenToRest(t), ['Rest complete']);
      expect(calls, ['read']);
    });

    testWidgets('leaves the announcement to an alert that speaks', (t) async {
      spoken = true;
      expect(await listenToRest(t), isEmpty);
      expect(calls, ['read']);
    });

    testWidgets('cancels a late alert once a screen reader heard it', (
      t,
    ) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      expect(await listenToRest(t), ['Rest complete']);
      expect(calls, ['read', 'clear']);
    });

    testWidgets('waits for the app to return', (t) async {
      now = 0;
      deadline = 48000;
      await open(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await expire(t);
      await t.pump(restNotice);
      expect(notice, findsNothing);
      now += 60000;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(notice, findsOneWidget);
      await t.pump(restNotice);
      await t.pumpAndSettle();
      expect(notice, findsNothing);
    });

    testWidgets('gives way to a new rest', (t) async {
      now = 0;
      deadline = 48000;
      await open(t);
      await expire(t);
      deadline = 96000;
      await t.tap(find.text('Rest'));
      await t.pumpAndSettle();
      expect(notice, findsNothing);
      expect(find.text('0:48'), findsOneWidget);
      expect(calls, ['read', 'start', 'schedule']);
    });

    testWidgets('from an earlier day is not announced', (t) async {
      now = const Duration(days: 1).inMilliseconds;
      deadline = 48000;
      await open(t);
      expect(notice, findsNothing);
    });
  });

  group('a rest that finishes while Today is covered', () {
    late int now, deadline;
    late List<String> calls;
    var alertHeard = false;

    Future<void> open(WidgetTester t, {bool screenReader = true}) async {
      now = 0;
      deadline = 1000;
      calls = [];
      alertHeard = false;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(accessibleNavigation: screenReader);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
        calls.add(call.method);
        return {
          ..._state(deadline),
          'spoken': false,
          'announced': call.method == 'read' && alertHeard ? deadline : 0,
        };
      });
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: Builder(
            builder: (context) => RestAnnouncementScope(
              visible: ModalRoute.isCurrentOf(context) != false,
              child: Navigator(
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => JournalShell(
                    store: _Store(),
                    records: () => Stream.value([]),
                    refresh: () {},
                    profile: const SizedBox(),
                    today: RestTimer(
                      owner: 'owner',
                      session: 'session',
                      now: () => now,
                      onStart: () {},
                      builder: (rest) => Column(
                        children: [
                          RestAnnouncement(rest),
                          if (rest.running) rest.countdown(),
                          if (rest.complete) const Text('Rest complete'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> expire(WidgetTester t) async {
      now = deadline;
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      expect(calls, ['read']);
    }

    Future<void> returnToToday(WidgetTester t) async {
      await t.tap(find.byKey(const ValueKey('Today')));
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(calls, ['read', 'read', 'clear']);
    }

    testWidgets('keeps the alert pending on another tab', (t) async {
      await open(t);
      await t.tap(find.byKey(const ValueKey('History')));
      await t.pumpAndSettle();
      await expire(t);
      await returnToToday(t);
    });

    testWidgets('keeps the alert pending behind a dialog', (t) async {
      await open(t);
      final shell = t.element(find.byType(JournalShell));
      final dialog = showJournalDialog<void>(
        shell,
        builder: (_) => const AlertDialog(title: Text('Covered dialog')),
      );
      await t.pumpAndSettle();
      await expire(t);
      Navigator.of(shell, rootNavigator: true).pop();
      await dialog;
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(calls, ['read', 'read', 'clear']);
    });

    testWidgets('keeps the alert pending behind a pushed page', (t) async {
      await open(t);
      final shell = t.element(find.byType(JournalShell));
      Navigator.of(shell, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covered page')),
        ),
      );
      await t.pumpAndSettle();
      await expire(t);
      Navigator.of(shell, rootNavigator: true).pop();
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(calls, ['read', 'read', 'clear']);
    });

    testWidgets('keeps the alert pending behind a journal page', (t) async {
      await open(t);
      final shell = t.element(find.byType(JournalShell));
      Navigator.of(shell).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covered journal page')),
        ),
      );
      await t.pumpAndSettle();
      await expire(t);
      Navigator.of(shell).pop();
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(calls, ['read', 'read', 'clear']);
    });

    testWidgets('does not repeat an alert heard on another tab', (t) async {
      final semantics = t.ensureSemantics();
      await open(t);
      await t.tap(find.byKey(const ValueKey('History')));
      await t.pumpAndSettle();
      await expire(t);
      alertHeard = true;
      await t.tap(find.byKey(const ValueKey('Today')));
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RestAnnouncement),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.liveRegion == true,
          ),
        ),
        findsNothing,
      );
      expect(calls, ['read', 'read']);
      semantics.dispose();
    });

    testWidgets('shows a silent notice after a phone alert while locked', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      await open(t, screenReader: false);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await expire(t);
      expect(find.text('Rest complete'), findsNothing);

      alertHeard = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Rest complete'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RestAnnouncement),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.liveRegion == true,
          ),
        ),
        findsNothing,
      );
      expect(calls, ['read', 'read']);
      semantics.dispose();
    });
  });
}

class _Store extends Fake implements JournalStore {}
