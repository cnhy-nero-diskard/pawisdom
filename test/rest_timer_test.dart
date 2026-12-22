import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
            records: Stream.value([]),
            profile: const SizedBox(),
            refresh: () {},
            today: RestTimer(
              owner: 'account',
              session: 'session',
              now: () => 0,
              onStart: () => fail('unexpected set'),
              onStatus: statuses.add,
              builder: (controls, countdown, dismiss) => TodayEditor(
                note: note,
                onChanged: (_) {},
                onFinish: () {},
                onRoutine: () {},
                onContext: () {},
                exercise: 'Bench press',
                target: '60 kg × 8',
                controls: controls,
                countdown: countdown,
                dismissRest: dismiss,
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
      await t.tap(find.byTooltip('Rest duration'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '120');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(deadline, 120000);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = 130000;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(reads, 2);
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
      await t.tap(find.byTooltip('Rest duration'));
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isFalse);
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

  testWidgets('a finished rest replaces the countdown until dismissed', (
    t,
  ) async {
    var now = 0;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      calls.add(call.method);
      return _state(call.method == 'clear' ? 0 : 48000);
    });
    final note = TextEditingController();
    addTearDown(note.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: RestTimer(
            owner: 'owner',
            session: 'session',
            now: () => now,
            onStart: () => fail('unexpected set'),
            builder: (controls, countdown, dismiss) => TodayEditor(
              note: note,
              onChanged: (_) {},
              onFinish: null,
              onRoutine: () {},
              onContext: () {},
              exercise: 'Bench press',
              target: '60 kg × 8',
              controls: controls,
              countdown: countdown,
              dismissRest: dismiss,
              details: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final place = t.getTopLeft(find.text('0:48'));
    now = 48000;
    await t.pump(const Duration(milliseconds: 250));
    await t.pumpAndSettle();
    expect(find.text('0:48'), findsNothing);
    expect(t.getTopLeft(find.text('Rest complete')).dx, place.dx);
    expect(t.getTopLeft(find.text('Rest complete')).dy, closeTo(place.dy, 24));
    expect(find.text('Planned\n60 kg × 8'), findsOneWidget);
    expect(find.text('Rest').hitTestable(), findsOneWidget);
    await t.tap(find.byTooltip('Dismiss rest'));
    await t.pumpAndSettle();
    expect(find.text('Rest complete'), findsNothing);
    expect(calls, ['read', 'clear']);
  });
}

class _Store extends Fake implements JournalStore {}
