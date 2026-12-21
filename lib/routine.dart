import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'guidance.dart';
import 'interpretation.dart';
import 'journal_store.dart';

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
        if (error != null) Text(error!),
        TextField(
          controller: paste,
          minLines: 3,
          maxLines: null,
          decoration: const InputDecoration(
            labelText: 'Paste routine',
            hintText:
                'One exercise per line, optionally @ station / attachment',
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
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Routine name'),
          ),
          for (final r in rows)
            Card(
              key: ValueKey(r['id']),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextFormField(
                      initialValue: r['exercise'],
                      decoration: const InputDecoration(labelText: 'Exercise'),
                      onChanged: (v) => r['exercise'] = v.trim(),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: r['station'],
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Station'),
                      items: [
                        for (final s in {
                          '',
                          r['station'] as String,
                          ...widget.gym.map((s) => s['name'] as String),
                        })
                          DropdownMenuItem(
                            value: s,
                            child: Text(s.isEmpty ? 'Unspecified' : s),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        r['station'] = v;
                        r['attachment'] = '';
                        final station = widget.gym
                            .where((s) => s['name'] == v)
                            .firstOrNull;
                        r['movement'] =
                            (station?['moves'] as List? ?? [])
                                .where(
                                  (m) => same(m['exercise'], r['exercise']),
                                )
                                .firstOrNull?['movement'] ??
                            '';
                      }),
                    ),
                    DropdownButtonFormField<String>(
                      key: ValueKey(r['station']),
                      initialValue: r['attachment'],
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Attachment',
                      ),
                      items: [
                        for (final h in {
                          '',
                          r['attachment'] as String,
                          ...List<String>.from(
                            widget.gym
                                    .where((s) => s['name'] == r['station'])
                                    .firstOrNull?['attachments'] ??
                                [],
                          ),
                        })
                          DropdownMenuItem(
                            value: h,
                            child: Text(h.isEmpty ? 'Unspecified' : h),
                          ),
                      ],
                      onChanged: (v) => r['attachment'] = v,
                    ),
                  ],
                ),
              ),
            ),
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
        StreamBuilder(
          stream: library.snapshots(),
          builder: (context, snapshot) => Column(
            children: [
              for (final doc in snapshot.data?.docs ?? [])
                ListTile(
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
