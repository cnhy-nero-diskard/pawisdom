import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/plan_panel.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/review.dart';
import 'package:pawisdom/sync_status.dart';
import 'package:pawisdom/today_editor.dart';

import 'journal_harness.dart';

class _Store extends Fake implements JournalStore {}

final store = _Store();
final session = <String, dynamic>{
  'id': 'last',
  'date': Timestamp(1, 0),
  'annotations': annotateLines(
    [
      {
        'id': 'line',
        'revision': 1,
        'text': 'Cable raise tower B wrist handles 10kg 12rps (easy)',
      },
    ],
    defaultRules,
    {},
  ),
};

const idle = RestView(start: SizedBox(), length: SizedBox());

Widget panel(
  ValueChanged<Json> change, {
  VoidCallback? retry,
  VoidCallback? onSwap,
  RestView rest = idle,
  Json plan = const {},
  List<Json>? records,
}) => PlanPanel(
  item: {
    'exercise': 'Cable raise',
    'station': 'Tower B',
    'attachment': 'wrist handles',
    ...plan,
  },
  store: store,
  records: records ?? [session],
  gym: const [],
  onChange: change,
  retry: retry,
  onSwap: onSwap ?? () {},
  rest: rest,
);

Widget reading(String text) {
  final lines = [
    for (final (i, line) in text.split('\n').indexed)
      {'id': '$i', 'revision': 1, 'text': line},
  ];
  return NoteReading(
    lines: lines,
    entries: annotateLines(lines, defaultRules, {}),
    correct: (_) {},
    retry: (_) {},
    shorthand: () {},
  );
}

List<Json> sets(int count) => [
  for (var i = 1; i <= count; i++)
    {'weight': 10, 'unit': 'kg', 'reps': i == count ? 13 : 12},
];

/// Today inside the shell, with an idle rest timer.
Widget today(
  TextEditingController note, {
  Widget details = const SizedBox(),
  bool still = false,
}) => MaterialApp(
  theme: journalTheme(Brightness.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: still),
    child: child!,
  ),
  home: JournalShell(
    store: store,
    records: () => Stream.value([]),
    refresh: () {},
    profile: const SizedBox(),
    today: RestTimer(
      owner: 'owner',
      session: 'session',
      onStart: () {},
      builder: (rest) => TodayEditor(
        note: note,
        onChanged: (_) {},
        onFinish: () {},
        onRoutine: () {},
        onContext: () {},
        rest: rest,
        details: details,
      ),
    ),
  ),
);

void phone(WidgetTester t) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 880);
  addTearDown(t.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    messenger.setMockMethodCallHandler(
      RestTimer.channel,
      (_) async => {
        'deadline': 0,
        'seconds': 90,
        'alerts': true,
        'exact': true,
      },
    );
  });
  tearDown(() => messenger.setMockMethodCallHandler(RestTimer.channel, null));
  void runRest() => messenger.setMockMethodCallHandler(
    RestTimer.channel,
    (_) async => {
      'deadline': 48000,
      'seconds': 90,
      'alerts': true,
      'exact': true,
    },
  );
  for (final mode in Brightness.values) {
    for (final variant in ['blank', 'long', 'guided', 'sets', 'rest']) {
      testWidgets('Today ${mode.name} $variant', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(400, 880);
        addTearDown(t.view.reset);
        final long = variant == 'long';
        final note = TextEditingController(
          text: long
              ? List.generate(24, (i) => 'Row 40kg 10,10,8').join('\n')
              : '',
        );
        addTearDown(note.dispose);
        final planned = variant == 'sets' || variant == 'rest';
        final plan = planned
            ? <String, dynamic>{'targets': sets(3), 'cursor': 1}
            : const <String, dynamic>{};
        if (variant == 'rest') runRest();
        var guided = variant == 'guided' || planned;
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: journalTheme(mode),
            home: JournalShell(
              store: store,
              records: () => Stream.value([]),
              refresh: () {},
              profile: const SizedBox(),
              today: StatefulBuilder(
                builder: (context, update) => RestTimer(
                  owner: 'owner',
                  session: 'session',
                  now: () => 0,
                  onStart: () {},
                  builder: (rest) => TodayEditor(
                    note: note,
                    onChanged: (_) => update(() {}),
                    onFinish: note.text.isEmpty ? null : () {},
                    onRoutine: () => update(() => guided = true),
                    onContext: () {},
                    rest: rest,
                    exercise: guided ? 'Cable raise' : null,
                    target: planned ? '10 kg × 12' : null,
                    position: guided ? '3 of 12' : null,
                    next: guided ? 'Triceps pushdown' : null,
                    onNext: () {},
                    guidance: guided
                        ? panel((_) {}, rest: rest, plan: plan)
                        : null,
                    details: reading(note.text),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/icon/pawisdom_foreground_1024.png'),
            t.element(find.byType(TodayEditor)),
          ),
        );
        await t.pumpAndSettle();
        if (Platform.isLinux) {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/journal/today-${mode.name}-$variant.png',
            ),
          );
        }
        expect(
          find
              .byType(TextField)
              .hitTestable(at: Alignment.topLeft + const Alignment(.1, .2)),
          findsOneWidget,
        );
        if (planned) {
          expect(find.text('Last set was hard').hitTestable(), findsOneWidget);
        } else if (guided) {
          expect(find.text('Accept target').hitTestable(), findsOneWidget);
          expect(find.text('Repeat last time').hitTestable(), findsOneWidget);
          expect(
            find.textContaining('room left').hitTestable(),
            findsOneWidget,
          );
        } else if (long) {
          await t.drag(find.byType(TextField), const Offset(0, -500));
          await t.pumpAndSettle();
          expect(find.text('Finish').hitTestable(), findsOneWidget);
          expect(find.text('Rest').hitTestable(), findsOneWidget);
        } else {
          await t.enterText(find.byType(TextField), 'Bench 60kg 8');
          await t.tap(find.text('Choose routine'));
          await t.pumpAndSettle();
          expect(note.text, 'Bench 60kg 8');
          expect(find.text('Cable raise'), findsOneWidget);
        }
      });
    }
  }
  testWidgets('unavailable history retries, then defer, repeat or accept', (
    t,
  ) async {
    Json? selection;
    var failed = true;
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          backgroundColor: JournalRoles.light.header,
          body: StatefulBuilder(
            builder: (context, update) => panel(
              (value) => selection = value,
              retry: failed ? () => update(() => failed = false) : null,
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('History unavailable · Retry'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Exercise options'));
    await t.pumpAndSettle();
    await t.tap(find.text('Last time'));
    await t.pumpAndSettle();
    expect(find.text('10 kg × 12, 12, 12'), findsOneWidget);
    Navigator.pop(t.element(find.byType(BottomSheet)));
    await t.pumpAndSettle();
    expect(selection, isNull);
    await t.tap(find.text('Repeat last time'));
    expect(selection!['targets'].last['reps'], 12);
    await t.tap(find.text('Accept target'));
    expect(selection!['targets'].last['reps'], 13);
  });
  testWidgets('the title, caret and first line have their own space', (
    t,
  ) async {
    phone(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await t.pumpWidget(today(note));
    await t.pumpAndSettle();
    await t.showKeyboard(find.byType(TextField));
    await t.pump();
    final render = t
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final caret = render.getLocalRectForCaret(const TextPosition(offset: 0));
    final title = t.getBottomLeft(find.text('Workout note'));
    expect(
      render.localToGlobal(caret.topLeft).dy,
      greaterThanOrEqualTo(title.dy + 8),
    );
    expect(caret.height, lessThan(26));
    expect(find.bySemanticsLabel(RegExp('^Workout note')), findsOneWidget);
  });

  testWidgets('the note bar stays put as lines are added', (t) async {
    phone(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await t.pumpWidget(today(note));
    await t.pumpAndSettle();
    final bar = find.byTooltip('Training context');
    final before = t.getTopLeft(bar);
    for (final count in [1, 13, 40]) {
      await t.enterText(
        find.byType(TextField),
        List.filled(count, 'Row').join('\n'),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(bar), before);
      expect(bar.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('sync status waits out ordinary saves and then holds', (t) async {
    Future<void> show({required bool pending, String edit = 'a'}) =>
        t.pumpWidget(
          MaterialApp(
            home: SyncStatus(pending: pending, edit: edit),
          ),
        );
    final status = find.text('Waiting to sync');
    await show(pending: true);
    await t.pump(const Duration(seconds: 3));
    await show(pending: false);
    await t.pump(const Duration(seconds: 5));
    expect(status, findsNothing);
    // Steady typing keeps a save pending, but each edit restarts the wait.
    for (var i = 0; i < 5; i++) {
      await show(pending: true, edit: '$i');
      await t.pump(const Duration(seconds: 3));
      expect(status, findsNothing);
    }
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(status, findsOneWidget);
    await show(pending: true, edit: 'offline');
    await t.pumpAndSettle();
    expect(status, findsOneWidget);
    await show(pending: false);
    await t.pumpAndSettle();
    expect(status, findsNothing);
  });

  testWidgets('the page follows the keyboard without rebuilding the note', (
    t,
  ) async {
    phone(t);
    final note = TextEditingController(text: 'Row 40kg 10,10,8');
    addTearDown(note.dispose);
    var builds = 0;
    await t.pumpWidget(
      today(
        note,
        details: Builder(
          builder: (_) {
            builds++;
            return const SizedBox(height: 40);
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.showKeyboard(find.byType(TextField));
    await t.pump();
    final page = find.byKey(const ValueKey('note-page'));
    final full = t.getSize(page).height;
    final settled = builds;
    var fields = 0;
    final element = t.element(find.byType(TextField));
    debugOnRebuildDirtyWidget = (e, _) {
      if (identical(e, element)) fields++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final heights = <double>[];
    Future<void> slide(Iterable<double> insets) async {
      heights.clear();
      for (final inset in insets) {
        t.view.viewInsets = FakeViewPadding(bottom: inset);
        await t.pump(const Duration(milliseconds: 16));
        heights.add(t.getSize(page).height);
      }
    }

    final frames = [for (var i = 1; i <= 20; i++) i * 16.0];
    await slide(frames);
    debugOnRebuildDirtyWidget = null;
    expect(heights.first, closeTo(full, 24));
    expect(heights.last, lessThan(full / 2));
    for (var i = 1; i < heights.length; i++) {
      expect(heights[i], lessThanOrEqualTo(heights[i - 1]));
      expect(heights[i - 1] - heights[i], lessThan(full / 4));
    }
    expect(builds, settled);
    // Only the switch to typing rebuilds the field, not each of 20 frames.
    expect(fields, lessThanOrEqualTo(2));
    // The page starts to grow back while the keyboard is still leaving.
    await slide(frames.reversed);
    expect(heights.last, greaterThan(heights.first));
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(t.getSize(page).height, full);
    expect(builds, settled);
  });

  testWidgets('animations off switches the page at once', (t) async {
    phone(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await t.pumpWidget(today(note, still: true));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await t.pump();
    final page = find.byKey(const ValueKey('note-page'));
    final height = t.getSize(page).height;
    expect(height, 4 * 36);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('a closed keyboard stays closed after a sheet', (t) async {
    phone(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await t.pumpWidget(today(note));
    await t.pumpAndSettle();
    Future<void> visitSheet() async {
      await t.tap(find.byTooltip('Rest duration'));
      await t.pumpAndSettle();
      Navigator.pop(t.element(find.text('0:40')));
      await t.pumpAndSettle();
    }

    final field = find.byType(TextField);
    await t.tap(field);
    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    t.testTextInput.hide();
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await visitSheet();
    expect(t.testTextInput.isVisible, isFalse);
    // The note still opens the keyboard when it is tapped.
    await t.tap(field);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
  });

  testWidgets('the note stays still as rest starts and ends', (t) async {
    phone(t);
    final note = TextEditingController(text: 'Row');
    addTearDown(note.dispose);
    final resting = ValueNotifier(false);
    addTearDown(resting.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: resting,
            builder: (context, value, _) {
              final rest = value
                  ? RestView(
                      countdown: '0:48',
                      left: .5,
                      start: const SizedBox(),
                      length: TextButton(
                        onPressed: () {},
                        child: const Text('Rest length 1:30'),
                      ),
                    )
                  : idle;
              return TodayEditor(
                note: note,
                onChanged: (_) {},
                onFinish: () {},
                onRoutine: () {},
                onContext: () {},
                rest: rest,
                exercise: 'Cable raise',
                guidance: panel(
                  (_) {},
                  rest: rest,
                  plan: {'targets': sets(3), 'cursor': 1},
                ),
                details: const SizedBox(),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final field = find.byType(TextField);
    final before = t.getTopLeft(field);
    expect(find.text('Last time 12, 12, 12'), findsOneWidget);
    resting.value = true;
    await t.pumpAndSettle();
    expect(find.text('0:48'), findsOneWidget);
    expect(find.text('Planned · set 2 of 3'), findsOneWidget);
    expect(find.text('Last set was hard').hitTestable(), findsOneWidget);
    expect(t.getTopLeft(field), before);
    resting.value = false;
    await t.pumpAndSettle();
    expect(t.getTopLeft(field), before);
  });

  testWidgets('the first rest keeps the note still without history', (t) async {
    phone(t);
    final note = TextEditingController(text: 'Row');
    addTearDown(note.dispose);
    final resting = ValueNotifier(false);
    final cursor = ValueNotifier(0);
    addTearDown(resting.dispose);
    addTearDown(cursor.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: resting,
            builder: (context, value, _) {
              final rest = value
                  ? RestView(
                      countdown: '0:48',
                      left: .5,
                      start: const SizedBox(),
                      length: TextButton(
                        onPressed: () {},
                        child: const Text('Rest length 1:30'),
                      ),
                    )
                  : idle;
              return ValueListenableBuilder<int>(
                valueListenable: cursor,
                builder: (context, current, _) => TodayEditor(
                  note: note,
                  onChanged: (_) {},
                  onFinish: () {},
                  onRoutine: () {},
                  onContext: () {},
                  rest: rest,
                  exercise: 'Cable raise',
                  guidance: panel(
                    (_) {},
                    records: const [],
                    rest: rest,
                    plan: {'targets': sets(3), 'cursor': current},
                  ),
                  details: const SizedBox(),
                ),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final field = find.byType(TextField);
    final before = t.getTopLeft(field);
    expect(find.text('Last time'), findsNothing);
    resting.value = true;
    cursor.value = 1;
    await t.pumpAndSettle();
    expect(find.text('0:48'), findsOneWidget);
    expect(find.text('Planned · set 2 of 3'), findsOneWidget);
    expect(t.getTopLeft(field), before);
    resting.value = false;
    await t.pumpAndSettle();
    expect(t.getTopLeft(field), before);
  });

  testWidgets('a long plan keeps the current set in view', (t) async {
    phone(t);
    final cursor = ValueNotifier(0);
    addTearDown(cursor.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: cursor,
            builder: (context, value, _) =>
                PlannedSets(sets(10), cursor: value),
          ),
        ),
      ),
    );
    final last = find.text('Set 10 · 10 kg');
    expect(last.hitTestable(), findsNothing);
    cursor.value = 9;
    await t.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    expect(
      find.bySemanticsLabel('Set 10 of 10, planned 10 kg × 13, current'),
      findsOneWidget,
    );
  });

  testWidgets('the exercise menu swaps and replaces targets', (t) async {
    phone(t);
    var swaps = 0;
    Json? changed;
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        home: Scaffold(
          body: panel(
            (value) => changed = value,
            onSwap: () => swaps++,
            plan: {'targets': sets(3), 'cursor': 3},
          ),
        ),
      ),
    );
    expect(find.text('All planned sets reached'), findsOneWidget);
    Future<void> choose(String label) async {
      await t.tap(find.byTooltip('Exercise options'));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await choose('Swap exercise');
    expect(swaps, 1);
    await choose('Enter starting targets');
    await t.enterText(find.byType(TextField), '20 kg x 8');
    await t.tap(find.text('Use starting targets'));
    await t.pumpAndSettle();
    expect((changed!['targets'] as List).single['reps'], 8);
  });

  testWidgets('a guided rest fits a narrow screen with large text', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 680);
    addTearDown(t.view.reset);
    final note = TextEditingController();
    addTearDown(note.dispose);
    for (final countdown in [null, '1:48']) {
      final rest = RestView(
        countdown: countdown,
        left: .5,
        start: const FilledButton(onPressed: null, child: Text('Rest')),
        length: TextButton(
          onPressed: () {},
          child: const Text('Rest length 1:30'),
        ),
      );
      for (final plan in [
        const <String, dynamic>{},
        {'targets': sets(3), 'cursor': 1, 'hardProposal': true},
        {'targets': sets(3), 'cursor': 1},
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: journalTheme(Brightness.light),
            home: MediaQuery(
              data: MediaQueryData.fromView(t.view)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: Scaffold(
                body: TodayEditor(
                  note: note,
                  onChanged: (_) {},
                  onFinish: () {},
                  onRoutine: () {},
                  onContext: () {},
                  rest: rest,
                  exercise: 'Single-arm cable lateral raise',
                  position: '10 of 12',
                  next: 'Triceps pushdown with rope',
                  onNext: () {},
                  guidance: panel((_) {}, rest: rest, plan: plan),
                  details: const SizedBox(),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('Finish').hitTestable(), findsOneWidget);
        if (countdown == null) {
          expect(find.text('Rest').hitTestable(), findsOneWidget);
        }
      }
    }
  });
}
