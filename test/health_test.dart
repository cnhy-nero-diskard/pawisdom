import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/health.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  setUpAll(loadJournalFonts);
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late MemoryStore store;
  late Map<String, Object> device;
  late List<String> calls;

  /// What the user answers when Android asks for a permission.
  late bool grant;
  late List<Object?> workouts;
  PlatformException? failure;
  Completer<void>? statusRequested;
  Completer<Map<String, Object>>? statusResponse;

  setUp(() {
    store = MemoryStore();
    device = {
      'available': true,
      'enabled': false,
      'exercise': false,
      'heart': false,
    };
    calls = [];
    grant = true;
    workouts = [
      {
        'origin': 'com.example.watch',
        'sourceId': 'run-1',
        'start': DateTime(2026, 12, 20, 9).millisecondsSinceEpoch,
        'end': DateTime(2026, 12, 20, 10).millisecondsSinceEpoch,
        'type': 56,
        'title': null,
        'activity': 'Running',
        'samples': const <Object?>[],
        'heartPermitted': false,
      },
    ];
    failure = null;
    statusRequested = null;
    statusResponse = null;
    messenger.setMockMethodCallHandler(ConnectedWorkouts.channel, (call) async {
      calls.add(call.method);
      if (failure case final failure?) throw failure;
      switch (call.method) {
        case 'status':
          if (statusResponse case final response?) {
            statusRequested!.complete();
            return response.future;
          }
          return device;
        case 'requestExercise':
          device['exercise'] = grant;
        case 'requestHeart':
          device['heart'] = grant;
        case 'enable':
          device['enabled'] = (call.arguments as Map)['value'];
        case 'read':
          return workouts;
      }
      return null;
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(ConnectedWorkouts.channel, null),
  );

  Future<ConnectedWorkouts> open(WidgetTester t, {bool narrow = false}) async {
    final connection = ConnectedWorkouts(store);
    addTearDown(connection.dispose);
    await connection.status();
    await showScreen(t, HealthSettings(connection: connection), narrow: narrow);
    return connection;
  }

  Finder access(String name, String state) => find.descendant(
    of: find.ancestor(of: find.text(name), matching: find.byType(Column)).first,
    matching: find.text(state, findRichText: true),
  );

  final toggle = find.byType(SwitchListTile);

  testWidgets('imports with exercise access while heart rate stays optional', (
    t,
  ) async {
    await open(t);
    expect(access('Exercise sessions', 'Not allowed'), findsOne);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(access('Exercise sessions', 'Allowed'), findsOne);
    expect(access('Heart rate', 'Optional · not allowed'), findsOne);
    expect(find.text('Success · Refreshed 1 connected workout.'), findsOne);
    expect(calls, isNot(contains('requestHeart')));
    expect(store.writes, hasLength(1));

    await t.tap(find.text('Allow optional heart-rate reads'));
    await t.pumpAndSettle();
    expect(access('Heart rate', 'Allowed'), findsOne);
    expect(find.text('Allow optional heart-rate reads'), findsNothing);
  });

  testWidgets('denied access imports nothing and says how to go on', (t) async {
    grant = false;
    await open(t);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(find.textContaining('Warning · Exercise access is not'), findsOne);
    expect(find.textContaining('log activities in Today'), findsOne);
    expect(t.widget<SwitchListTile>(toggle).value, isFalse);
    expect(calls, isNot(contains('read')));
    expect(store.writes, isEmpty);
  });

  testWidgets('refresh reports revoked exercise access and clears old result', (
    t,
  ) async {
    device.addAll({'enabled': true, 'exercise': true});
    final connection = await open(t);
    await connection.refresh();
    await t.pumpAndSettle();
    expect(find.text('Success · Refreshed 1 connected workout.'), findsOne);

    device['exercise'] = false;
    statusRequested = Completer<void>();
    statusResponse = Completer<Map<String, Object>>();
    final refresh = connection.refresh();
    await statusRequested!.future;
    await t.pump();
    expect(find.text('Success · Refreshed 1 connected workout.'), findsNothing);
    expect(connection.message, isNull);

    statusResponse!.complete(device);
    await refresh;
    await t.pumpAndSettle();
    expect(
      find.textContaining('Warning · Exercise access is not allowed'),
      findsOne,
    );
    expect(find.textContaining('Allow it in Health Connect'), findsOne);
    expect(calls.where((method) => method == 'read'), hasLength(1));
  });

  testWidgets('a device without Health Connect keeps manual entry', (t) async {
    device['available'] = false;
    await open(t);
    expect(find.textContaining('unavailable on this device'), findsOne);
    expect(find.textContaining('log activities in Today'), findsOne);
    expect(t.widget<SwitchListTile>(toggle).onChanged, isNull);
    expect(find.text('Access'), findsNothing);
  });

  testWidgets('turning the import off stops reading', (t) async {
    device.addAll({'enabled': true, 'exercise': true});
    final connection = await open(t);
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(connection.enabled, isFalse);
    expect(find.text('Refresh workouts'), findsNothing);
    await connection.refresh();
    expect(calls, isNot(contains('read')));
    expect(store.writes, isEmpty);
  });

  testWidgets('tells empty, offline and failed reads apart', (t) async {
    device.addAll({'enabled': true, 'exercise': true});
    workouts = [];
    await open(t);
    Future<void> refresh() async {
      await t.tap(find.text('Refresh workouts'));
      await t.pumpAndSettle();
    }

    await refresh();
    expect(find.textContaining('No entries · Health Connect has'), findsOne);

    workouts = [
      {
        'origin': 'com.example.watch',
        'sourceId': 'run-2',
        'start': 0,
        'end': 60000,
        'type': 56,
        'activity': 'Running',
      },
    ];
    store.interrupt = (_) =>
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    await refresh();
    expect(find.textContaining('Warning · You are offline.'), findsOne);
    store.interrupt = (_) => StateError('secret detail');
    await refresh();
    expect(find.textContaining('Error · Connected workouts could'), findsOne);
    expect(find.textContaining('secret detail'), findsNothing);
    expect(store.writes, isEmpty);
  });

  testWidgets('a failed check is not reported as a missing app', (t) async {
    failure = PlatformException(code: 'health', message: 'binder died');
    await open(t);
    expect(find.textContaining('Error · Health Connect could not'), findsOne);
    expect(find.textContaining('unavailable on this device'), findsNothing);
    failure = null;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(find.text('Access'), findsOne);
    expect(find.textContaining('Error ·'), findsNothing);
  });

  testWidgets('fits a narrow screen with large text', (t) async {
    device.addAll({'enabled': true, 'exercise': true});
    await open(t, narrow: true);
    await t.drag(find.byType(ListView), const Offset(0, -1000));
    await t.pumpAndSettle();
    expect(find.text('Refresh workouts').hitTestable(), findsOne);
    expect(t.takeException(), isNull);
  });
}
