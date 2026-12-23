import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'guidance.dart';
import 'interpretation.dart';
import 'journal_store.dart';
import 'journal_components.dart';

class RoutineEditor extends StatefulWidget {
  const RoutineEditor({
    super.key,
    required this.store,
    required this.gym,
    this.browse = false,
  });
  final bool browse;
  final JournalStore store;
  final List<Json> gym;
  @override
  State<RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<RoutineEditor> {
  final paste = TextEditingController(), name = TextEditingController();
  final scroll = ScrollController();
  List<Json> rows = [];
  DocumentReference<Fields>? editing;
  String? error;
  late final library = widget.store.owner.collection('routines');
  late final saved = library.snapshots();
  @override
  void dispose() {
    paste.dispose();
    name.dispose();
    scroll.dispose();
    super.dispose();
  }

  void choose(List<Json> chosen) => Navigator.pop(context, [
    for (final r in chosen) {...r, 'id': library.doc().id},
  ]);

  /// What stopped the last action, beside its button.
  Widget? get problem => error == null
      ? null
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: JournalNotice(JournalStatus.error, error!),
        );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: JournalFit(widget.browse ? 'Routines' : 'Choose routine'),
    ),
    body: ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        const JournalHeading('Build a routine'),
        const SizedBox(height: 8),
        TextField(
          controller: paste,
          minLines: 3,
          maxLines: null,
          decoration: JournalInput(
            labelText: 'Paste routine',
            hintText: 'Cable row @ Tower B / wrist handles',
            helperText:
                'One exercise per line. Station and attachment are optional.',
          ),
        ),
        if (editing != null)
          TextButton(
            onPressed: () => setState(() {
              editing = null;
              name.clear();
              paste.clear();
              rows = [];
              error = null;
            }),
            child: const Text('New routine'),
          ),
        OutlinedButton(
          onPressed: () => setState(() {
            rows = routineRows(paste.text, widget.gym, () => library.doc().id);
            error = rows.isEmpty ? 'Paste at least one exercise first.' : null;
          }),
          child: const Text('Review exercises'),
        ),
        if (rows.isEmpty) ?problem,
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 16),
          JournalField('Routine name', controller: name),
          const SizedBox(height: 16),
          for (final r in rows)
            RoutineExercise(key: ValueKey(r['id']), row: r, gym: widget.gym),
          ?problem,
          FilledButton(
            onPressed: () {
              if (rows.any((r) => r['exercise'].isEmpty)) {
                setState(
                  () => error = 'Enter an exercise name for every item.',
                );
                return;
              }
              final ref = editing ?? library.doc();
              final title = name.text.trim().isEmpty
                  ? rows.first['exercise']
                  : name.text.trim();
              final failed = journalFailure(
                context,
                'Could not save this routine',
              );
              unawaited(
                widget.store.writer
                    .set(ref, {
                      'name': title,
                      'items': rows,
                      'source': paste.text,
                    })
                    .catchError(failed),
              );
              if (widget.browse) {
                Navigator.pop(context);
              } else {
                choose(rows);
              }
            },
            child: Text(
              widget.browse ? 'Save routine' : 'Save and use routine',
            ),
          ),
        ],
        const SizedBox(height: 16),
        const Divider(height: 1),
        const JournalHeading('Saved routines'),
        StreamBuilder(
          stream: saved,
          builder: (context, snapshot) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (snapshot.hasError)
                JournalNotice(
                  JournalStatus.error,
                  failureText(
                    'Saved routines could not be loaded',
                    snapshot.error!,
                    retry: 'open this screen again',
                  ),
                )
              else if (!snapshot.hasData)
                const JournalNotice(JournalStatus.loading, 'Saved routines')
              else if (snapshot.requireData.docs.isEmpty)
                const JournalNotice(
                  JournalStatus.empty,
                  'Routines you build and save appear here.',
                ),
              for (final doc in snapshot.data?.docs ?? [])
                RoutineCard(
                  name: doc.data()['name'],
                  items: List<Json>.from(doc.data()['items']),
                  icon: widget.browse
                      ? Icons.edit_outlined
                      : Icons.chevron_right,
                  onTap: () {
                    final data = doc.data();
                    final items = List<Json>.from(data['items']);
                    if (!widget.browse) return choose(items);
                    setState(() {
                      editing = doc.reference;
                      name.text = data['name'];
                      paste.text = data['source'] ?? '';
                      error = null;
                      rows = [
                        for (final item in items)
                          {...item, 'id': library.doc().id},
                      ];
                    });
                    // The editor is above the list of saved routines.
                    scroll.jumpTo(0);
                  },
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A saved routine, with its first exercises on a line each.
class RoutineCard extends StatelessWidget {
  const RoutineCard({
    super.key,
    required this.name,
    required this.items,
    required this.icon,
    required this.onTap,
  });
  final String name;
  final List<Json> items;
  final IconData icon;
  final VoidCallback onTap;

  static const preview = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final quiet = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final large = journalLarge(context);
    // A last line saying "1 more" would take the room of that exercise.
    final shown = items.length <= preview + 1 ? items.length : preview;
    final count = items.length == 1
        ? '1 exercise'
        : '${items.length} exercises';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.dividerColor.withValues(alpha: .6)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: text.titleMedium!.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(count, style: text.labelLarge!.merge(quiet)),
                          ],
                        ),
                      ),
                      Icon(icon, color: theme.colorScheme.primary),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final item in items.take(shown))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: large
                          // The station moves below its exercise.
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item['exercise']),
                                if ((item['station'] ?? '') != '')
                                  Text(item['station'], style: quiet),
                              ],
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 12,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(item['exercise']),
                                ),
                                if ((item['station'] ?? '') != '')
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      item['station'],
                                      textAlign: TextAlign.end,
                                      style: quiet,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  if (shown < items.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '+ ${items.length - shown} more',
                        style: text.labelLarge!.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RoutineExercise extends StatelessWidget {
  const RoutineExercise({super.key, required this.row, required this.gym});
  final Json row;
  final List<Json> gym;
  @override
  Widget build(BuildContext context) => StatefulBuilder(
    builder: (context, update) => Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          spacing: 14,
          children: [
            TextFormField(
              maxLines: null,
              initialValue: row['exercise'],
              decoration: JournalInput(labelText: 'Exercise'),
              onChanged: (v) => row['exercise'] = v.trim(),
            ),
            DropdownButtonFormField<String>(
              initialValue: row['station'],
              isExpanded: true,
              itemHeight: null,
              decoration: JournalInput(labelText: 'Station'),
              items: [
                for (final s in {
                  '',
                  row['station'] as String,
                  ...gym.map((s) => s['name'] as String),
                })
                  DropdownMenuItem(
                    value: s,
                    child: Text(s.isEmpty ? 'Unspecified' : s),
                  ),
              ],
              onChanged: (v) => update(() {
                row['station'] = v;
                row['attachment'] = '';
                final station = gym.where((s) => s['name'] == v).firstOrNull;
                row['movement'] =
                    (station?['moves'] as List? ?? [])
                        .where((m) => same(m['exercise'], row['exercise']))
                        .firstOrNull?['movement'] ??
                    '';
              }),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(row['station']),
              initialValue: row['attachment'],
              isExpanded: true,
              itemHeight: null,
              decoration: JournalInput(labelText: 'Attachment'),
              items: [
                for (final h in {
                  '',
                  row['attachment'] as String,
                  ...List<String>.from(
                    gym
                            .where((s) => s['name'] == row['station'])
                            .firstOrNull?['attachments'] ??
                        [],
                  ),
                })
                  DropdownMenuItem(
                    value: h,
                    child: Text(h.isEmpty ? 'Unspecified' : h),
                  ),
              ],
              onChanged: (v) => row['attachment'] = v,
            ),
          ],
        ),
      ),
    ),
  );
}
