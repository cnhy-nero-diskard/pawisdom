import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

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
  List<Json> rows = [];
  DocumentReference<Fields>? editing;
  String? error;
  late final library = widget.store.owner.collection('routines');
  @override
  void dispose() {
    paste.dispose();
    name.dispose();
    super.dispose();
  }

  void choose(List<Json> chosen) => Navigator.pop(context, [
    for (final r in chosen) {...r, 'id': library.doc().id},
  ]);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.browse ? 'Routines' : 'Choose routine')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (error != null) JournalNotice(JournalStatus.error, error!),
        Text('Build a routine', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        TextField(
          controller: paste,
          minLines: 3,
          maxLines: null,
          decoration: const JournalInput(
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
          }),
          child: const Text('Review exercises'),
        ),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 16),
          JournalField('Routine name', controller: name),
          const SizedBox(height: 16),
          for (final r in rows)
            RoutineExercise(key: ValueKey(r['id']), row: r, gym: widget.gym),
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
              final messenger = ScaffoldMessenger.of(context);
              unawaited(
                widget.store.writer
                    .set(ref, {
                      'name': title,
                      'items': rows,
                      'source': paste.text,
                    })
                    .catchError((Object e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Could not save routine: $e')),
                      );
                    }),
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
        const Divider(height: 32),
        Text('Saved routines', style: Theme.of(context).textTheme.titleLarge),
        StreamBuilder(
          stream: library.snapshots(),
          builder: (context, snapshot) => Column(
            children: [
              for (final doc in snapshot.data?.docs ?? [])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    widget.browse ? Icons.edit_outlined : Icons.list_alt,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  title: Text(doc.data()['name']),
                  subtitle: Text(
                    (doc.data()['items'] as List)
                        .map((i) => i['exercise'])
                        .join(' · '),
                  ),
                  onTap: () {
                    final data = doc.data();
                    final items = List<Json>.from(data['items']);
                    if (!widget.browse) return choose(items);
                    setState(() {
                      editing = doc.reference;
                      name.text = data['name'];
                      paste.text = data['source'] ?? '';
                      rows = [
                        for (final item in items)
                          {...item, 'id': library.doc().id},
                      ];
                    });
                  },
                ),
            ],
          ),
        ),
      ],
    ),
  );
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
              decoration: const JournalInput(labelText: 'Exercise'),
              onChanged: (v) => row['exercise'] = v.trim(),
            ),
            DropdownButtonFormField<String>(
              initialValue: row['station'],
              isExpanded: true,
              itemHeight: null,
              decoration: const JournalInput(labelText: 'Station'),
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
              decoration: const JournalInput(labelText: 'Attachment'),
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
