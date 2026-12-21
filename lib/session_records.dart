import 'package:cloud_firestore/cloud_firestore.dart';

import 'journal_store.dart';

typedef SessionRecord = ({Fields data, bool pending});

Stream<List<SessionRecord>> sessionRecords(JournalStore store) =>
    store.sessions.snapshots(includeMetadataChanges: true).map((snapshot) {
      return orderedRecords([
        for (final doc in snapshot.docs)
          (
            data: {...doc.data(), 'id': doc.id},
            pending: doc.metadata.hasPendingWrites,
          ),
      ]);
    });

List<SessionRecord> orderedRecords(List<SessionRecord> records) =>
    records.where((r) => r.data['removed'] != true).toList()..sort((a, b) {
      final first = a.data['date'] as Timestamp?;
      final second = b.data['date'] as Timestamp?;
      if (first != null) return second?.compareTo(first) ?? -1;
      if (second != null) return 1;
      final batch = (a.data['batchId'] ?? '').toString().compareTo(
        (b.data['batchId'] ?? '').toString(),
      );
      if (batch != 0) return batch;
      return (a.data['sourceOrder'] as int? ?? 0).compareTo(
        b.data['sourceOrder'] as int? ?? 0,
      );
    });
