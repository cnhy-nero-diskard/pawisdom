import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/history.dart';
import 'package:pawisdom/journal_store.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/session_records.dart';

class _Store extends Fake implements JournalStore {}

void main() {
  testWidgets(
    'visible sessions keep date, batch and source order and sync status',
    (t) async {
      final records = orderedRecords([
        (data: <String, dynamic>{'removed': true}, pending: false),
        for (final (batch, order) in [('b', 1), ('a', 2), ('a', 1)])
          (
            data: <String, dynamic>{
              'batchId': batch,
              'sourceOrder': order,
              'label': '$batch$order',
            },
            pending: false,
          ),
        for (final time in [1, 3, 2])
          (
            data: <String, dynamic>{
              'date': Timestamp(time, 0),
              'label': 'day$time',
              'source': 'Workout note',
            },
            pending: time == 3,
          ),
      ]);
      expect(records.map((r) => r.data['label']), [
        'day3',
        'day2',
        'day1',
        'a1',
        'a2',
        'b1',
      ]);
      await t.pumpWidget(
        MaterialApp(
          theme: journalTheme(Brightness.light),
          home: Scaffold(
            body: History(
              onToday: () {},
              onRetry: () {},
              store: _Store(),
              snapshot: AsyncSnapshot.withData(ConnectionState.active, records),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('Workout note · waiting to sync'),
        findsOneWidget,
      );
    },
  );
}
