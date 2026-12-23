// The journal's Firestore types are sealed, but have no in-memory version.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/connection/generation.dart';
import 'package:pawisdom/health.dart';
import 'package:pawisdom/history.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/journal_components.dart';
import 'package:pawisdom/journal_shell.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/live_note.dart';
import 'package:pawisdom/profile.dart';
import 'package:pawisdom/rest_timer.dart';
import 'package:pawisdom/session_records.dart';

import 'journal_harness.dart';

/// An account's journal in memory. [writes] lists the documents changed
/// through [writer], so a cancelled action leaves it empty.
class MemoryStore extends Fake implements JournalStore {
  MemoryStore([Iterable<Json> records = const []]) {
    for (final record in records) {
      docs['sessions/${record['id']}'] = record;
    }
  }
  final docs = <String, Json>{};
  final writes = <String>[];
  int ids = 0;

  /// Fails a write to the paths it accepts, as an interruption would.
  Object? Function(String path)? interrupt;

  /// Whether there is no connection. Writes then stay on the device, and
  /// their futures wait for [reconnect].
  bool offline = false;
  final pending = <String>{};
  final _waiting = <Completer<void>>[];

  /// Answers reads of some paths with an error, or never.
  Stream<Never>? Function(String path)? reads;

  /// Holds a one-time document read until the test releases it.
  Future<void> Function(String path)? beforeGet;

  Future<void> _settled(Iterable<String> paths) {
    if (!offline) return Future.value();
    pending.addAll(paths);
    _waiting.add(Completer());
    return _waiting.last.future;
  }

  SnapshotMetadata _metadata(String path) =>
      _Metadata(pending.contains(path), offline);

  void reconnect() {
    offline = false;
    pending.clear();
    for (final write in _waiting) {
      write.complete();
    }
    _waiting.clear();
    _changes.add(null);
  }

  @override
  String get localKey => 'demo-project/demo-account';
  final _changes = StreamController<void>.broadcast();

  @override
  final generation = Generation.first();
  @override
  DocumentReference<Json> get draft => owner.collection('state').doc('draft');

  @override
  late final owner = _Doc(this, '');
  @override
  late final sessions = owner.collection('sessions');
  @override
  late final Writer writer = _Writer(this);

  /// Replaces a document, or deletes it when [data] is null.
  void write(String path, Json? data) {
    if (interrupt?.call(path) case final error?) throw error;
    writes.add(path);
    data == null ? docs.remove(path) : docs[path] = data;
    _changes.add(null);
  }

  Stream<T> watch<T>(String path, T Function() read) =>
      reads?.call(path) ??
      Stream.multi((listener) {
        listener.add(read());
        final changes = _changes.stream.listen((_) => listener.add(read()));
        listener.onCancel = changes.cancel;
      });
}

class _Metadata extends Fake implements SnapshotMetadata {
  _Metadata(this.hasPendingWrites, this.isFromCache);
  @override
  final bool hasPendingWrites, isFromCache;
}

class _Writer extends Fake implements Writer {
  _Writer(this.store);
  final MemoryStore store;

  @override
  Future<void> set<T>(
    DocumentReference<T> ref,
    T data, [
    SetOptions? options,
  ]) async {
    final deleted = FieldValue.delete();
    store.write(
      ref.path,
      {if (options != null) ...?store.docs[ref.path], ...data as Json}
        ..removeWhere((_, value) => value == deleted),
    );
    await store._settled([ref.path]);
  }

  @override
  Future<void> commit(void Function(WriteBatch batch) build) async {
    final batch = _Batch();
    build(batch);
    batch.writes.forEach(store.write);
    await store._settled(batch.writes.keys);
  }

  @override
  Future<void> update<T>(
    DocumentReference<T> ref,
    Map<Object, Object?> data,
  ) async {
    store.write(ref.path, {...?store.docs[ref.path], ...data.cast()});
    await store._settled([ref.path]);
  }

  @override
  Future<T> transaction<T>(Future<T> Function(Transaction t) body) =>
      body(_Transaction(store));
}

class _Batch extends Fake implements WriteBatch {
  final writes = <String, Json?>{};

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) =>
      writes[document.path] = data as Json;

  @override
  void delete(DocumentReference<Object?> document) =>
      writes[document.path] = null;
}

class _Transaction extends Fake implements Transaction {
  _Transaction(this.store);
  final MemoryStore store;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async =>
      _Snapshot(ref.id, store.docs[ref.path], store._metadata(ref.path))
          as DocumentSnapshot<T>;

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    store.write(ref.path, data as Json);
    return this;
  }
}

class _Doc extends Fake implements DocumentReference<Json> {
  _Doc(this.store, this.path);
  final MemoryStore store;
  @override
  final String path;
  @override
  String get id => path.split('/').last;

  @override
  CollectionReference<Json> collection(String name) =>
      _Collection(store, path.isEmpty ? name : '$path/$name');

  @override
  Future<DocumentSnapshot<Json>> get([GetOptions? options]) async {
    await store.beforeGet?.call(path);
    return _Snapshot(id, store.docs[path], store._metadata(path));
  }

  @override
  Stream<DocumentSnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => store.watch(
    path,
    () => _Snapshot(id, store.docs[path], store._metadata(path)),
  );
}

class _Collection extends Fake implements CollectionReference<Json> {
  _Collection(this.store, this.path, [this.keep]);
  final MemoryStore store;
  @override
  final String path;
  final bool Function(Json)? keep;

  @override
  DocumentReference<Json> doc([String? id]) =>
      _Doc(store, '$path/${id ?? 'new${store.ids++}'}');

  @override
  Query<Json> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => _Collection(store, path, (data) => data[field] == isEqualTo);

  _Results get results => _Results([
    for (final MapEntry(:key, :value) in store.docs.entries)
      if (key.substring(0, key.lastIndexOf('/')) == path &&
          (keep?.call(value) ?? true))
        _Row(_Doc(store, key), value, store._metadata(key)),
  ], store._metadata(path));

  @override
  Future<QuerySnapshot<Json>> get([GetOptions? options]) async => results;

  @override
  Stream<QuerySnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => store.watch(path, () => results);
}

class _Snapshot extends Fake implements DocumentSnapshot<Json> {
  _Snapshot(this.id, this._data, this.metadata);
  @override
  final SnapshotMetadata metadata;
  @override
  final String id;
  final Json? _data;
  @override
  bool get exists => _data != null;
  @override
  Json? data() => _data;
}

class _Row extends _Snapshot implements QueryDocumentSnapshot<Json> {
  _Row(this.reference, Json data, SnapshotMetadata metadata)
    : super(reference.id, data, metadata);
  @override
  final DocumentReference<Json> reference;
  @override
  Json data() => super.data()!;
}

class _Results extends Fake implements QuerySnapshot<Json> {
  _Results(this.docs, this.metadata);
  @override
  final SnapshotMetadata metadata;
  @override
  final List<QueryDocumentSnapshot<Json>> docs;
}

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
    'annotations': {
      for (final MapEntry(:key, :value) in annotateLines(
        lines,
        defaultRules,
        {},
      ).entries)
        key: {...value, 'state': 'suggested'},
    },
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

/// A workout with a paste, activities, context and an unresolved line.
final fullWorkout = <String, dynamic>{
  ...workout(
    'full',
    'Bench press barbell 60kg 8,8,7rps (easy)\nCable raise 12rps\nElliptical 20 min',
    day(20),
  ),
  'sourceNote': 'Dec 20\nBench press barbell 60kg 8,8,7rps (easy)',
  'activities': [
    {'label': 'Elliptical', 'minutes': 20},
  ],
  'observations': [
    {'when': 'After workout', 'effort': 'Easy', 'note': 'Shoulders tight'},
  ],
};
final soreness = <String, dynamic>{
  'id': 'soreness',
  'kind': 'recovery',
  'source': 'Recovery note',
  'parent': 'full',
  'original': 'Shoulders feel good',
  'date': day(21),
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

/// Weigh-ins every other day, newest first, falling slowly from 74 kg.
List<Json> manyWeighIns(int count) => [
  for (var i = 0; i < count; i++)
    weighIn(
      72.4 + (i * .02) + (i.isEven ? 0 : .3),
      Timestamp.fromDate(DateTime(2026, 12, 20 - i * 2, 7)),
    ),
];

/// Lifts on two stations, one with a rep change and one with a new load, and
/// one that names no station.
List<Json> liftNotes() => [
  workout(
    'lifts-3',
    'Cable raise tower B 10kg 13,12,12rps (easy)\nCable raise tower A 40kg 15rps\nSquats 80kg 5rps',
    day(20),
  ),
  workout(
    'lifts-2',
    'Cable raise cable tower B 10kg 12,12,12rps\nCable raise tower A 35kg 15rps',
    day(13),
  ),
  workout('lifts-1', 'Cable raise tower B 10kg 12,12,10rps', day(6)),
];

Stream<List<SessionRecord>> Function() reads(List<Json> records) {
  final ordered = orderedRecords([for (final r in records) record(r)]);
  return () => Stream.value(ordered);
}

/// A stream that never answers, as while a read is under way.
Stream<Never> silence() => StreamController<Never>().stream;

/// Answers the native rest timer: [deadline] is in milliseconds.
void mockRest(
  WidgetTester t, {
  int deadline = 0,
  bool alerts = true,
  bool exact = true,
  Object? problem,
}) {
  var until = deadline;
  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(RestTimer.channel, (call) async {
    if (problem != null) throw problem;
    if (call.method == 'schedule') until = call.arguments['deadline'];
    return {'seconds': 90, 'deadline': until, 'alerts': alerts, 'exact': exact};
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(RestTimer.channel, null),
  );
}

/// [journal] in a navigator of its own, as JournalHome has it. Its pages open
/// there, and most of its dialogs above it on the navigator of the app.
Widget nestedJournal(Widget journal) {
  final navigator = GlobalKey<NavigatorState>();
  final routes = NavigatorPopHandler<Object?>(
    onPopWithResult: (result) => navigator.currentState?.pop(result),
    child: Navigator(
      key: navigator,
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => journal),
    ),
  );
  return Builder(
    builder: (context) => RestAnnouncementScope(
      visible: ModalRoute.isCurrentOf(context) != false,
      child: routes,
    ),
  );
}

/// The whole journal over [store], opened on Today.
Future<void> openJournal(
  WidgetTester t,
  MemoryStore store, {
  Brightness brightness = Brightness.light,
  bool narrow = false,
  double height = 880,
  bool settle = true,
}) async {
  final connection = ConnectedWorkouts(store);
  addTearDown(connection.dispose);
  await showScreen(
    t,
    nestedJournal(
      JournalShell(
        store: store,
        records: () => sessionRecords(store),
        refresh: () {},
        today: LiveNote(store: store),
        profileBuilder: (selected) =>
            Profile(store: store, connection: connection, selected: selected),
      ),
    ),
    brightness: brightness,
    narrow: narrow,
    height: height,
    settle: settle,
  );
}

/// The journal shell opened on [tab].
Future<void> openShell(
  WidgetTester t,
  Stream<List<SessionRecord>> Function() records, {
  required String tab,
  Brightness brightness = Brightness.light,
  bool narrow = false,
  bool settle = true,
  double height = 880,
  JournalStore? store,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(narrow ? 320 : 400, height);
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
        store: store ?? MemoryStore(),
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

/// One record's page over [store].
Future<void> openRecord(
  WidgetTester t,
  MemoryStore store,
  String id, {
  Brightness brightness = Brightness.light,
  bool narrow = false,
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
      home: SessionDetail(key: UniqueKey(), store: store, id: id),
    ),
  );
  await t.pumpAndSettle();
}
