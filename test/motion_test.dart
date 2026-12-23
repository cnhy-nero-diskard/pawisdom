import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/history_progress.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_motion.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/main.dart';
import 'package:pawisdom/plan_panel.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/today_editor.dart';

import 'records_harness.dart';

const _off = FakeAccessibilityFeatures(disableAnimations: true);

/// Turns the system's animations off for one test.
void still(WidgetTester t) {
  t.platformDispatcher.accessibilityFeaturesTestValue = _off;
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late int now, deadline;
  setUp(() {
    now = 0;
    deadline = 0;
    messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
      if (call.method == 'schedule') deadline = call.arguments['deadline'];
      return {
        'seconds': 90,
        'deadline': deadline,
        'alerts': true,
        'exact': true,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(RestTimer.channel, null));

  /// The journal over some lifts, on a guided workout with [note].
  Future<void> openJournal(WidgetTester t, TextEditingController note) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 880);
    addTearDown(t.view.reset);
    final store = MemoryStore();
    await t.pumpWidget(
      MaterialApp(
        theme: journalTheme(Brightness.light),
        builder: (context, child) => JournalMotion(child: child!),
        home: JournalShell(
          store: store,
          records: reads(liftNotes()),
          refresh: () {},
          profile: const SizedBox(),
          today: RestTimer(
            owner: 'owner',
            session: 'session',
            now: () => now,
            onStart: () {},
            builder: (rest) => TodayEditor(
              note: note,
              onChanged: (_) {},
              onFinish: () {},
              onRoutine: () {},
              onContext: () {},
              rest: rest,
              exercise: 'Cable raise',
              guidance: PlanPanel(
                item: const {
                  'exercise': 'Cable raise',
                  'station': 'Tower B',
                  'targets': [
                    {'weight': 10, 'unit': 'kg', 'reps': 12},
                  ],
                },
                store: store,
                records: const [],
                gym: const [],
                onChange: (_) {},
                onSwap: () {},
                rest: rest,
              ),
              details: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  /// Shows one frame, then checks that no later frame moves or fades anything.
  Future<void> atOnce(WidgetTester t) async {
    await t.pump();
    expect(t.binding.transientCallbackCount, 0);
  }

  testWidgets('the Today header folds and returns in one frame', (t) async {
    still(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await openJournal(t, note);
    final field = find.byKey(const ValueKey('workout-note'));
    final open = t.getTopLeft(field).dy;

    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await atOnce(t);
    final typing = t.getTopLeft(field).dy;
    expect(typing, lessThan(open));
    await t.pump(const Duration(seconds: 1));
    expect(t.getTopLeft(field).dy, typing);

    t.view.resetViewInsets();
    await atOnce(t);
    expect(t.getTopLeft(field).dy, open);
  });

  testWidgets('destinations and expanding sections change in one frame', (
    t,
  ) async {
    still(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await openJournal(t, note);
    for (final tab in ['History', 'Profile', 'Progress']) {
      await t.tap(find.byKey(ValueKey(tab)));
      await atOnce(t);
      expect(t.widget<JournalHeader>(find.byType(JournalHeader)).title, tab);
    }
    final results = find.descendant(
      of: find.byType(HistoryProgress),
      matching: find.byType(JournalEntry),
    );
    final before = t.widgetList(results).length;
    await t.tap(find.text('+1 rep'));
    await atOnce(t);
    expect(t.widgetList(results).length, greaterThan(before));
  });

  testWidgets('rest starts, counts and ends without animation', (t) async {
    still(t);
    final note = TextEditingController();
    addTearDown(note.dispose);
    await openJournal(t, note);
    expect(find.byType(PlannedSets), findsOneWidget);
    await t.tap(find.text('Rest'));
    // The native timer answers first.
    await t.pump();
    await atOnce(t);
    expect(find.byType(PlannedSets), findsNothing);
    for (final (seconds, label) in [(1, '1:29'), (2, '1:28'), (31, '0:59')]) {
      now = seconds * 1000;
      await t.pump(const Duration(milliseconds: 250));
      expect(find.text(label), findsOneWidget);
      expect(t.binding.transientCallbackCount, 0);
    }
    now = 90000;
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Rest complete'), findsOneWidget);
    expect(find.byType(PlannedSets), findsOneWidget);
    expect(t.binding.transientCallbackCount, 0);
    await t.pump(restNotice);
  });

  testWidgets('the app opens pages, dialogs and sheets in one frame', (
    t,
  ) async {
    still(t);
    // The first page keeps loading here, so nothing settles.
    await t.pumpWidget(const WorkoutJournal());
    final context = t.element(find.byType(Scaffold));
    void complete(String text) => expect(
      ModalRoute.of(t.element(find.text(text)))!.animation!.isCompleted,
      isTrue,
    );
    Future<void> close(String text) async {
      Navigator.pop(t.element(find.text(text)));
      await t.pump();
      expect(find.text(text), findsNothing);
    }

    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const Text('A page')),
    );
    await t.pump();
    complete('A page');
    await close('A page');
    showJournalDialog<void>(context, builder: (_) => const Text('A dialog'));
    await t.pump();
    complete('A dialog');
    await close('A dialog');
    showJournalSheet<void>(
      context,
      title: 'A sheet',
      builder: (_) => const SizedBox(),
    );
    await t.pump();
    complete('A sheet');
    await close('A sheet');
  });

  testWidgets('turning animations off keeps what is on screen', (t) async {
    final note = TextEditingController();
    addTearDown(note.dispose);
    await openJournal(t, note);
    await t.tap(find.byKey(const ValueKey('Progress')));
    await t.pumpAndSettle();
    still(t);
    await t.pumpAndSettle();
    expect(
      t.widget<JournalHeader>(find.byType(JournalHeader)).title,
      'Progress',
    );
  });
}
