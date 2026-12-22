@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/session_records.dart';

import 'journal_harness.dart';
import 'records_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadJournalFonts);
  Future<void> capture(String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/journal/$name.png'),
  );

  for (final mode in Brightness.values) {
    for (final narrow in [false, true]) {
      final variant = '${mode.name}${narrow ? '-320-at-200' : ''}';
      testWidgets('progress $variant', (t) async {
        await openShell(
          t,
          reads([...liftNotes(), ...manyWeighIns(8)]),
          tab: 'Progress',
          brightness: mode,
          narrow: narrow,
          height: narrow ? 2000 : 1200,
        );
        await t.tap(find.text('+1 rep'));
        await t.pumpAndSettle();
        await capture('progress-$variant');
      });
    }
    testWidgets('progress ${mode.name} many weigh-ins', (t) async {
      await openShell(
        t,
        reads([...liftNotes(), ...manyWeighIns(300)]),
        tab: 'Progress',
        brightness: mode,
      );
      await capture('progress-${mode.name}-many');
    });
    for (final id in ['full', 'pickleball']) {
      testWidgets('record ${mode.name} $id', (t) async {
        final store = MemoryStore([fullWorkout, soreness, pickleball]);
        await openRecord(t, store, id, brightness: mode);
        await capture('record-${mode.name}-$id');
      });
    }
    for (final (state, records)
        in <(String, Stream<List<SessionRecord>> Function())>[
          ('mixed', () => Stream.value(mixedRecords())),
          ('long', () => Stream.value(longRecords(400))),
          ('empty', () => Stream.value([])),
          ('failed', () => Stream.error('unavailable')),
          ('loading', () => StreamController<List<SessionRecord>>().stream),
        ]) {
      testWidgets('history ${mode.name} $state', (t) async {
        await openShell(
          t,
          records,
          tab: 'History',
          brightness: mode,
          settle: state != 'loading',
        );
        if (state == 'loading') await t.pump(const Duration(milliseconds: 500));
        await capture('history-${mode.name}-$state');
      });
    }
  }
}
