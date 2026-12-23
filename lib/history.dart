import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'journal_store.dart';
import 'training_context.dart';
import 'interpretation.dart';
import 'review.dart';
import 'model.dart';
import 'history_progress.dart';
import 'journal_components.dart';
import 'session_records.dart';
import 'health.dart';
import 'progress.dart';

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
      return HistoryProgress(store: store, onToday: onToday, records: docs);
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
      titleLines: 2,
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
            JournalMark(
              failed
                  ? Icons.cloud_off_outlined
                  : progress
                  ? Icons.bar_chart
                  : Icons.schedule,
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

/// Asks for a value, which can't be blank. Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String field,
  required String missing,
  String initial = '',
  bool long = false,
}) {
  var value = initial;
  String? error;
  return showJournalDialog<String>(
    context,
    useRootNavigator: false,
    builder: (_) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: TextFormField(
          autofocus: true,
          initialValue: initial,
          maxLines: long ? null : 1,
          decoration: JournalInput(labelText: field, errorText: error),
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (value.trim().isEmpty) {
                update(() => error = missing);
              } else {
                Navigator.pop(context, value.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

/// Where an interpreted value came from, in the reader's words.
String originText(dynamic origin) => switch (origin) {
  'explicit' => 'from your note',
  'session' => 'from the station heading',
  'selected' => 'from your routine',
  'confirmed' => 'confirmed by you',
  'rule' => 'from your shorthand',
  'inferred' => 'assumed',
  _ => 'not recorded',
};

/// Reads as `60 kg × 8 (from your note)`, or names each part's origin when
/// they differ.
String setText(Json set) {
  final parts = ['weight', 'unit', 'reps'];
  String value(String part) => '${set[part]['value'] ?? '?'}';
  final origins = {for (final part in parts) originText(set[part]['origin'])};
  final source = origins.length == 1
      ? origins.single
      : [for (final part in parts) '$part ${originText(set[part]['origin'])}']
            .join(', ');
  return '${value('weight')} ${value('unit')} × ${value('reps')} ($source)';
}

class SessionDetail extends StatefulWidget {
  const SessionDetail({super.key, required this.store, required this.id});
  final JournalStore store;
  final String id;

  @override
  State<SessionDetail> createState() => _SessionDetailState();
}

class _SessionDetailState extends State<SessionDetail> {
  JournalStore get store => widget.store;
  String get id => widget.id;
  late final record = store.sessions.doc(id).snapshots();
  late final linked = store.sessions.where('parent', isEqualTo: id).snapshots();

  Future<void> manageConnected(
    BuildContext context,
    Json data, {
    bool remove = false,
  }) async {
    String? label = data['label'] ?? '';
    if (remove) {
      final confirmed = await showJournalConfirmation(
        context,
        title: 'Remove connected workout?',
        message: 'Future refreshes will skip this record.',
        action: 'Remove',
        useRootNavigator: false,
      );
      if (confirmed != true) return;
    } else {
      label = await askText(
        context,
        title: 'Activity label',
        field: 'Label',
        initial: label!,
        missing: 'Enter a label.',
      );
      if (label == null) return;
    }
    if (!context.mounted) return;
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
        journalFailure(context, 'Could not update this workout')(e);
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
        journalFailure(context, 'Could not review this line')(e);
      }
    }
  }

  Future<void> recovery(BuildContext context) async {
    final value = await askText(
      context,
      title: 'Recovery note',
      field: 'Soreness or recovery',
      missing: 'Enter how you recovered.',
      long: true,
    );
    if (value == null || !context.mounted) return;
    final failed = journalFailure(context, 'Could not save the recovery note');
    unawaited(
      store.writer
          .set(store.sessions.doc(), {
            'kind': 'recovery',
            'source': 'Recovery note',
            'parent': id,
            'date': Timestamp.now(),
            'original': value,
          })
          .catchError(failed),
    );
  }

  void open(BuildContext context, String id) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SessionDetail(store: store, id: id),
    ),
  );

  List<Widget> connected(BuildContext context, Json data) {
    final start = (data['date'] as Timestamp).toDate();
    final end = (data['end'] as Timestamp).toDate();
    String time(DateTime at) => TimeOfDay.fromDateTime(at).format(context);
    return [
      JournalHeading(data['label'] ?? 'Workout'),
      Text('Duration · ${nice(data['durationSeconds'] / 60)} min'),
      Text(
        '${time(start)} – '
        '${DateUtils.isSameDay(start, end) ? '' : '${shortDay(context, data['end'])}, '}'
        '${time(end)}',
      ),
      Text(
        "Source · ${data['origin']} · ${data['sourceTitle'] ?? data['activity']}",
      ),
      Text("Record ID · ${data['sourceId']}"),
      const SizedBox(height: 16),
      if (data['heartSummary'] != null)
        HeartDetail(store: store, id: id, data: data),
      JournalRow(
        'Edit activity label',
        icon: Icons.edit_outlined,
        onPressed: () => manageConnected(context, data),
      ),
      JournalRow(
        'Remove connected workout',
        icon: Icons.delete_outline,
        onPressed: () => manageConnected(context, data, remove: true),
      ),
    ];
  }

  Widget interpretation(
    BuildContext context,
    Json data,
    Json line,
    Json entry,
  ) {
    final a = entry['annotation'];
    final questions = List<String>.from(a['review']);
    final unread = ['pending', 'retry'].contains(entry['state']);
    final reading = [
      a['comment'],
      previewText(a),
    ].whereType<String>().where((v) => v.isNotEmpty);
    return JournalDisclosure(
      a['exercise']['value'] ?? line['text'],
      detail: setSummary(a),
      badge: entry['state'] == 'reviewed'
          ? 'Reviewed'
          : unread || questions.isNotEmpty
          ? 'To review'
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          SourceNote(line['text']),
          for (final (field, name) in [
            ('station', 'Station'),
            ('attachment', 'Attachment'),
            ('setCount', 'Sets'),
          ])
            Text(
              [
                name,
                if (a[field]['value'] != null) a[field]['value'],
                originText(a[field]['origin']),
              ].join(' · '),
            ),
          for (final text in [
            for (final (index, set) in (a['sets'] as List).indexed)
              'Set ${index + 1} · ${setText(set)}',
          ])
            Text(text, semanticsLabel: journalSpoken(text)),
          for (final text in reading) Text(text),
          for (final question in questions)
            JournalNotice(JournalStatus.warning, question),
          if (unread)
            JournalRow(
              'Retry pending interpretation',
              icon: Icons.refresh,
              onPressed: () =>
                  reviewLine(context, data, line, entry, retry: true),
            ),
          JournalRow(
            'Review with current rules',
            icon: Icons.edit_outlined,
            onPressed: () => reviewLine(context, data, line, entry),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const JournalFit('Record detail')),
    body: StreamBuilder(
      stream: record,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (snapshot.hasError || data == null || data['removed'] == true) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: snapshot.hasError
                ? JournalNotice(
                    JournalStatus.error,
                    failureText(
                      'This record could not be loaded',
                      snapshot.error!,
                      retry: 'open it again',
                    ),
                  )
                : snapshot.hasData
                ? const JournalNotice(
                    JournalStatus.warning,
                    'This record is no longer available.',
                  )
                : const JournalNotice(JournalStatus.loading, 'Record'),
          );
        }
        final kind = data['kind'];
        final original = data['original'] as String? ?? '';
        final annotations = readAnnotations(data['annotations']);
        final readings = [
          for (final line in List<Json>.from(data['lines'] ?? []))
            if (annotations[line['id']] case final Json entry) (line, entry),
        ];
        final activities = data['activities'] as List? ?? [];
        final observations = data['observations'] as List? ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text("${dayLabel(context, data['date'])} · ${data['source']}"),
            if (kind == 'connected') ...connected(context, data),
            if (kind == 'weight') ...[
              const JournalHeading('Reported weight'),
              JournalMetric('${data['weight']}', '${data['unit']}'),
            ],
            if (original.isNotEmpty) ...[
              JournalHeading(switch (kind) {
                'weight' => 'Original entry',
                'recovery' => 'Recovery note',
                _ => 'Original note',
              }),
              SourceNote(original),
            ],
            if (data['sourceOrder'] != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text("Source session ${data['sourceOrder']}"),
              ),
            if (data['sourceNote'] case final String paste) ...[
              const SizedBox(height: 16),
              JournalDisclosure('Original paste', child: SourceNote(paste)),
            ],
            if (readings.isNotEmpty) ...[
              const JournalHeading('Read from your note'),
              for (final (line, entry) in readings)
                interpretation(context, data, line, entry),
            ],
            if (activities.isNotEmpty) ...[
              const JournalHeading('Activities'),
              for (final a in activities)
                Text(
                  "${a['label']}${a['minutes'] == null ? '' : ' · ${a['minutes']} min'}",
                ),
            ],
            if (observations.isNotEmpty) ...[
              const JournalHeading('Training context'),
              for (final o in observations)
                Text(observationText(Map<String, dynamic>.from(o))),
            ],
            if (data['parent'] case final String parent) ...[
              const SizedBox(height: 16),
              JournalRow(
                'Open linked workout',
                icon: Icons.link,
                onPressed: () => open(context, parent),
              ),
            ],
            if (['workout', 'activity', null].contains(kind)) ...[
              const JournalHeading('Recovery'),
              StreamBuilder(
                stream: linked,
                builder: (context, linked) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (linked.hasError)
                      JournalNotice(
                        JournalStatus.error,
                        failureText(
                          'Recovery notes could not be loaded',
                          linked.error!,
                          retry: 'open this record again',
                        ),
                      ),
                    for (final r in linked.data?.docs ?? [])
                      JournalEntry(
                        r.data()['original'],
                        detail: shortDay(context, r.data()['date']),
                        icon: Icons.sticky_note_2_outlined,
                        onPressed: () => open(context, r.id),
                      ),
                  ],
                ),
              ),
              JournalRow(
                'Add recovery note',
                icon: Icons.add,
                onPressed: () => recovery(context),
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// Text exactly as it was written or pasted.
class SourceNote extends StatelessWidget {
  const SourceNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 3,
        ),
      ),
    ),
    padding: const EdgeInsetsDirectional.only(start: 12, top: 4, bottom: 4),
    child: SelectableText(text),
  );
}
