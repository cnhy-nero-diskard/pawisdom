import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'journal_store.dart';
import 'training_context.dart';
import 'interpretation.dart';
import 'review.dart';
import 'model.dart';
import 'history_progress.dart';
import 'journal_components.dart';
import 'session_records.dart';
import 'health.dart';

String dateLabel(dynamic timestamp) {
  if (timestamp is! Timestamp) return 'Undated';
  final d = timestamp.toDate().toLocal();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// The full date, or Undated.
String dayLabel(BuildContext context, dynamic timestamp) =>
    timestamp is Timestamp
    ? MaterialLocalizations.of(context).formatFullDate(timestamp.toDate())
    : 'Undated';

/// The date with its month shortened, or Undated.
String shortDay(BuildContext context, dynamic timestamp) =>
    timestamp is Timestamp
    ? MaterialLocalizations.of(context).formatShortDate(timestamp.toDate())
    : 'Undated';

String recordTitle(Json data) => data['kind'] == 'weight'
    ? '${data['weight']} ${data['unit']}'
    : data['label'] ?? data['original'] ?? 'Workout';

class History extends StatelessWidget {
  const History({
    super.key,
    required this.store,
    required this.snapshot,
    required this.onToday,
    required this.onRetry,
    this.progress = false,
  });
  final VoidCallback onToday, onRetry;
  final bool progress;
  final AsyncSnapshot<List<SessionRecord>> snapshot;
  final JournalStore store;

  @override
  Widget build(BuildContext context) {
    // While a retry waits, the snapshot still holds the last error.
    final waiting = snapshot.connectionState == ConnectionState.waiting;
    if (snapshot.hasError && !waiting) {
      return RecordsNotice(
        JournalStatus.error,
        progress: progress,
        onPressed: onRetry,
      );
    }
    if (!snapshot.hasData) {
      return RecordsNotice(JournalStatus.loading, progress: progress);
    }
    final docs = snapshot.requireData;
    if (docs.isEmpty) {
      return RecordsNotice(
        JournalStatus.empty,
        progress: progress,
        onPressed: onToday,
      );
    }
    if (progress) {
      return ListView(
        key: const PageStorageKey('progress'),
        primary: false,
        padding: const EdgeInsets.all(16),
        children: [
          HistoryProgress(
            store: store,
            onToday: onToday,
            records: [for (final d in docs) d.data],
          ),
        ],
      );
    }
    // Day headings and records in one flat list, so only visible rows build.
    final rows = <Object>[];
    DateTime? day;
    for (final doc in docs) {
      final date = doc.data['date'];
      final next = date is Timestamp ? DateUtils.dateOnly(date.toDate()) : null;
      if (rows.isEmpty || next != day) rows.add(dayLabel(context, date));
      day = next;
      rows.add(doc);
    }
    return ListView.builder(
      key: const PageStorageKey('history'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: rows.length,
      itemBuilder: (context, index) => switch (rows[index]) {
        final SessionRecord record => TimelineEntry(
          record,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  SessionDetail(store: store, id: record.data['id']),
            ),
          ),
        ),
        final heading => JournalHeading('$heading'),
      },
    );
  }
}

class TimelineEntry extends StatelessWidget {
  const TimelineEntry(this.record, {super.key, required this.onPressed});
  final SessionRecord record;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final data = record.data;
    return JournalEntry(
      recordTitle(data),
      icon: switch (data['kind']) {
        'weight' => Icons.monitor_weight_outlined,
        'recovery' => Icons.sticky_note_2_outlined,
        'connected' || 'activity' => Icons.directions_run,
        _ => Icons.fitness_center,
      },
      detail: [
        data['source'],
        if (data['durationSeconds'] case final num seconds)
          '${(seconds / 60).round()} min',
        if (record.pending) 'waiting to sync',
      ].whereType<String>().join(' · '),
      onPressed: onPressed,
    );
  }
}

/// Fills a destination while its records load, are missing or can't be read.
class RecordsNotice extends StatelessWidget {
  const RecordsNotice(
    this.status, {
    super.key,
    required this.progress,
    this.onPressed,
  });
  final JournalStatus status;
  final bool progress;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = progress ? 'Progress' : 'History';
    final failed = status == JournalStatus.error;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
      child: Column(
        children: [
          if (status == JournalStatus.loading)
            const SizedBox.square(
              dimension: 72,
              child: CircularProgressIndicator(),
            )
          else
            CircleAvatar(
              radius: 36,
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              child: Icon(
                failed
                    ? Icons.cloud_off_outlined
                    : progress
                    ? Icons.bar_chart
                    : Icons.schedule,
                size: 36,
              ),
            ),
          const SizedBox(height: 16),
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: JournalNotice(status, switch (status) {
              JournalStatus.loading => name,
              JournalStatus.error =>
                '$name could not be loaded. Check your connection, then try again.',
              _ when progress => 'Add weigh-ins or log sets with weights and reps to track changes over time.',
              _ => 'Finish a workout on Today to see it here.',
            }),
          ),
          if (onPressed != null) ...[
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onPressed,
              child: Text(failed ? 'Retry' : 'Go to Today'),
            ),
          ],
        ],
      ),
    );
  }
}

class SessionDetail extends StatelessWidget {
  const SessionDetail({super.key, required this.store, required this.id});
  final JournalStore store;
  final String id;

  Future<void> manageConnected(
    BuildContext context,
    Json data, {
    bool remove = false,
  }) async {
    String label = data['label'] ?? '';
    final accepted = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (c) => AlertDialog(
        title: Text(remove ? 'Remove connected workout?' : 'Activity label'),
        content: remove
            ? const Text('Future refreshes will skip this record.')
            : TextFormField(
                initialValue: label,
                onChanged: (v) => label = v.trim(),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (remove || label.isNotEmpty) Navigator.pop(c, true);
            },
            child: Text(remove ? 'Remove' : 'Save'),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    try {
      if (remove) {
        await removeConnected(store, id);
        if (context.mounted) Navigator.pop(context);
      } else {
        await store.writer.update(store.sessions.doc(id), {
          'editedLabel': label,
          'label': label,
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not update workout: $e')));
      }
    }
  }

  Future<void> reviewLine(
    BuildContext context,
    Json data,
    Json line,
    Json entry, {
    bool retry = false,
  }) async {
    try {
      final rulesRef = store.owner.collection('settings').doc('rules');
      final rules = {...defaultRules, ...?(await rulesRef.get()).data()};
      final gym = List<Json>.from(
        (await store.owner.collection('settings').doc('gym').get())
                .data()?['stations'] ??
            [],
      );
      if (retry) {
        final result = await contextualize(line, entry, rules, gym);
        await updateFinishedAnnotation(
          store.writer,
          store.sessions.doc(id),
          line['id'],
          entry,
          result,
        );
      } else {
        final fresh = interpret(
          line['text'],
          rules: rules,
          sessionTower: entry['scope'],
          equipment: gym,
        ).toJson();
        if (!context.mounted) return;
        final result = await correctAnnotation(context, fresh);
        if (result == null) return;
        await store.writer.commit((batch) {
          batch.update(store.sessions.doc(id), {
            'annotations.${line['id']}': {
              ...entry,
              'annotation': result['annotation'],
              'state': 'reviewed',
            },
          });
          if (result['alias'] case final String alias when alias.isNotEmpty) {
            batch.set(rulesRef, {
              ...rules,
              'revision': rules['revision'] + 1,
              'aliases': {
                ...rules['aliases'],
                alias.toLowerCase(): result['annotation']['exercise']['value'],
              },
            });
          }
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Review unavailable: $e')));
      }
    }
  }

  Future<void> recovery(BuildContext context) async {
    var note = '';
    final value = await showDialog<String>(
      useRootNavigator: false,
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Recovery note'),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Soreness or recovery'),
          maxLines: null,
          onChanged: (s) => note = s,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (note.trim().isNotEmpty) Navigator.pop(c, note.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value == null || !context.mounted) return;
    unawaited(
      store.writer
          .set(store.sessions.doc(), {
            'kind': 'recovery',
            'source': 'Recovery note',
            'parent': id,
            'date': Timestamp.now(),
            'original': value,
          })
          .catchError((Object e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Could not save recovery: $e')),
              );
            }
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record detail')),
      body: StreamBuilder(
        stream: store.sessions.doc(id).snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          if (snapshot.hasError) {
            return const Text('Unable to load this record.');
          }
          if (data == null) {
            return const Center(child: Text('Record unavailable'));
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text("${dateLabel(data['date'])} · ${data['source']}"),
              if (data['kind'] == 'connected' && data['removed'] != true) ...[
                Text(
                  data['label'] ?? 'Workout',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  "Source · ${data['origin']} · ${data['sourceTitle'] ?? data['activity']}",
                ),
                Text("Record ID · ${data['sourceId']}"),
                Text(
                  "${(data['date'] as Timestamp).toDate().toLocal()} – ${(data['end'] as Timestamp).toDate().toLocal()}",
                ),
                Text(
                  "Duration · ${(data['durationSeconds'] / 60).toStringAsFixed(1)} min",
                ),
                if (data['heartSummary'] != null)
                  ExpansionTile(
                    title: Text(data['heartSummary']),
                    subtitle: Text("${data['sampleCount']} heart-rate samples"),
                    children: [
                      StreamBuilder(
                        stream: store.sessions
                            .doc(id)
                            .collection('pulse')
                            .snapshots(),
                        builder: (context, pulses) => Column(
                          children: [
                            for (final chunk in pulses.data?.docs ?? [])
                              for (final v in chunk.data()['samples'])
                                Text(
                                  "${DateTime.fromMillisecondsSinceEpoch(v['at']).toLocal()} · ${v['bpm']} BPM",
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                TextButton(
                  onPressed: () => manageConnected(context, data),
                  child: const Text('Edit activity label'),
                ),
                TextButton(
                  onPressed: () => manageConnected(context, data, remove: true),
                  child: const Text('Remove connected workout'),
                ),
              ],
              SelectableText(data['original'] ?? ''),
              if (data['sourceOrder'] != null)
                Text("Source session ${data['sourceOrder']}"),
              if (data['sourceNote'] != null)
                ExpansionTile(
                  title: const Text('Original paste'),
                  children: [SelectableText(data['sourceNote'])],
                ),
              if (data['kind'] == 'weight')
                Text("Reported · ${data['weight']} ${data['unit']}"),
              for (final line in List<Json>.from(data['lines'] ?? []))
                if (readAnnotations(data['annotations'])[line['id']]
                    case final Json entry)
                  ExpansionTile(
                    title: Text(
                      entry['annotation']['exercise']['value'] ?? line['text'],
                    ),
                    subtitle: Text(setSummary(entry['annotation'])),
                    children: [
                      SelectableText(line['text']),
                      for (final field in ['station', 'attachment', 'setCount'])
                        Text(
                          "$field · ${entry['annotation'][field]['value'] ?? '?'} (${entry['annotation'][field]['origin']})",
                        ),
                      for (final set in entry['annotation']['sets'])
                        Text(
                          [
                            for (final key in ['weight', 'unit', 'reps'])
                              "$key ${set[key]['value'] ?? '?'} · ${set[key]['origin']}",
                          ].join(' / '),
                        ),
                      if (entry['annotation']['comment'] != '')
                        Text(entry['annotation']['comment']),
                      Text(previewText(entry['annotation'])),
                      for (final warning in entry['annotation']['review'])
                        Text(warning),
                      if (['pending', 'retry'].contains(entry['state']))
                        TextButton(
                          onPressed: () => reviewLine(
                            context,
                            data,
                            line,
                            entry,
                            retry: true,
                          ),
                          child: const Text('Retry pending interpretation'),
                        ),
                      TextButton(
                        onPressed: () => reviewLine(context, data, line, entry),
                        child: const Text('Review with current rules'),
                      ),
                    ],
                  ),

              for (final a in data['activities'] ?? [])
                Text(
                  "${a['label']}${a['minutes'] == null ? '' : ' · ${a['minutes']} min'}",
                ),
              for (final o in data['observations'] ?? [])
                Text(observationText(Map<String, dynamic>.from(o))),
              if (data['parent'] != null)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SessionDetail(store: store, id: data['parent']),
                    ),
                  ),
                  child: const Text('Open linked workout'),
                ),
              if (['workout', 'activity', null].contains(data['kind'])) ...[
                TextButton(
                  onPressed: () => recovery(context),
                  child: const Text('Add recovery note'),
                ),
                StreamBuilder(
                  stream: store.sessions
                      .where('parent', isEqualTo: id)
                      .snapshots(),
                  builder: (context, linked) => Column(
                    children: [
                      for (final r in linked.data?.docs ?? [])
                        ListTile(
                          title: Text(r.data()['original']),
                          subtitle: Text(
                            'Recovery · ${dateLabel(r.data()['date'])}',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
