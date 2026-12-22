import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/session_records.dart';

class _Store extends Fake implements JournalStore {}

Timestamp day(int day, {int month = 12, int year = 2026, int hour = 9}) =>
    Timestamp.fromDate(DateTime(year, month, day, hour));

SessionRecord record(Json data, {bool pending = false}) =>
    (data: {'id': '${data.hashCode}', ...data}, pending: pending);

/// A finished workout, read the way Today reads it.
Json workout(String id, String note, dynamic date) {
  final lines = [
    for (final (i, text) in note.split('\n').indexed)
      {'id': '$id-$i', 'revision': 1, 'text': text},
  ];
  return {
    'id': id,
    'kind': 'workout',
    'source': 'Workout note',
    'date': date,
    'original': note,
    'lines': lines,
    'annotations': annotateLines(lines, defaultRules, {}),
  };
}

Json weighIn(num weight, Timestamp? date, {String unit = 'kg'}) => {
  'id': 'weight-$weight-${date?.seconds}',
  'kind': 'weight',
  'source': 'Arboleaf',
  'original': '$weight · $unit',
  'weight': weight,
  'unit': unit,
  'date': date,
};

final pickleball = <String, dynamic>{
  'id': 'pickleball',
  'kind': 'connected',
  'source': 'Health Connect',
  'origin': 'com.example.watch',
  'sourceId': 'session-1',
  'sourceTitle': 'Racket sport',
  'activity': 'Racket sport',
  'label': 'Pickleball',
  'date': day(19, hour: 18),
  'end': Timestamp.fromDate(DateTime(2026, 12, 19, 19, 15)),
  'durationSeconds': 4500,
  'heartSummary': '98–164 BPM',
  'sampleCount': 3,
};

/// Several kinds of record over three days, and two undated notes.
List<SessionRecord> mixedRecords() => orderedRecords([
  record(
    workout('push', 'Bench press 60kg 8rps\nElliptical 20 min', day(20)),
    pending: true,
  ),
  record(weighIn(72.4, day(20, hour: 7))),
  record(pickleball),
  record({
    'id': 'recovery',
    'kind': 'recovery',
    'source': 'Recovery note',
    'original': 'Shoulders feel good',
    'date': day(19, hour: 8),
  }),
  record(workout('pull', 'Seated row tower A 40kg 10rps', day(18))),
  for (final order in [2, 1])
    record({
      ...workout('old$order', 'Old squats $order', null),
      'source': 'Historical note',
      'batchId': 'batch',
      'sourceOrder': order,
    }),
]);

/// Four records on each of [days] days.
List<SessionRecord> longRecords(int days) => orderedRecords([
  for (var i = 0; i < days; i++)
    for (var hour = 8; hour < 12; hour++)
      record({
        'id': '$i-$hour',
        'kind': 'workout',
        'source': 'Workout note',
        'original': 'Session $i at $hour',
        'date': Timestamp.fromDate(DateTime(2026, 12, 20 - i, hour)),
      }),
]);

/// The journal shell opened on [tab].
Future<void> openShell(
  WidgetTester t,
  Stream<List<SessionRecord>> Function() records, {
  required String tab,
  Brightness brightness = Brightness.light,
  bool narrow = false,
  bool settle = true,
  JournalStore? store,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = narrow ? const Size(320, 880) : const Size(400, 880);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: journalTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(narrow ? 2 : 1),
        ),
        child: child!,
      ),
      home: JournalShell(
        store: store ?? _Store(),
        records: records,
        refresh: () {},
        today: const Text('My note'),
        profile: const SizedBox(),
      ),
    ),
  );
  await t.pump();
  await t.tap(find.byKey(ValueKey(tab)));
  await t.pump();
  await t.runAsync(
    () => precacheImage(
      const AssetImage('assets/icon/pawisdom_foreground_1024.png'),
      t.element(find.byType(JournalHeader)),
    ),
  );
  settle ? await t.pumpAndSettle() : await t.pump();
}
