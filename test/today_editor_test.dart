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

Widget panel(ValueChanged<Json> change, {VoidCallback? retry}) => PlanPanel(
  item: const {
    'exercise': 'Cable raise',
    'station': 'Tower B',
    'attachment': 'wrist handles',
  },
  store: store,
  records: [session],
  gym: const [],
  onChange: change,
  retry: retry,
  actions: [
    TextButton(onPressed: () {}, child: const Text('Routine · 3 of 12')),
    TextButton(onPressed: () {}, child: const Text('Swap exercise')),
  ],
  resting: false,
);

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
  for (final mode in Brightness.values) {
    for (final variant in ['blank', 'long', 'guided']) {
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
        var guided = variant == 'guided';
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: journalTheme(mode),
            home: JournalShell(
              store: store,
              records: Stream.value([]),
              refresh: () {},
              profile: const SizedBox(),
              today: StatefulBuilder(
                builder: (context, update) => RestTimer(
                  owner: 'owner',
                  session: 'session',
                  onStart: () {},
                  builder: (controls, countdown) => TodayEditor(
                    note: note,
                    onChanged: (_) => update(() {}),
                    onFinish: note.text.isEmpty ? null : () {},
                    onRoutine: () => update(() => guided = true),
                    controls: controls,
                    countdown: countdown,
                    exercise: guided ? 'Cable raise' : null,
                    guidance: guided ? panel((_) {}) : null,
                    details: Column(
                      children: [
                        for (var i = 0; i < (long ? 50 : 1); i++)
                          const Text('Interpretations'),
                      ],
                    ),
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
        if (guided) {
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
    await t.tap(find.text('Last time'));
    await t.pumpAndSettle();
    expect(find.textContaining('10 kg × 12'), findsWidgets);
    Navigator.pop(t.element(find.byType(BottomSheet)));
    await t.pumpAndSettle();
    expect(selection, isNull);
    await t.tap(find.text('Repeat last time'));
    expect(selection!['targets'].last['reps'], 12);
    await t.tap(find.text('Accept target'));
    expect(selection!['targets'].last['reps'], 13);
  });
}
