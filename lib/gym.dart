import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'interpretation.dart';
import 'journal_store.dart';
import 'journal_components.dart';

List<String> commaList(String text) => text
    .split(',')
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toSet()
    .toList();

Future<Json?> editStation(
  BuildContext context,
  Json station, {
  List<Json> stations = const [],
}) {
  var name = station['name'] as String? ?? '';
  var aliases = (station['aliases'] as List? ?? []).join(', ');
  var handles = (station['attachments'] as List? ?? []).join(', ');
  var moves = (station['moves'] as List? ?? [])
      .map((v) => "${v['exercise']} | ${v['movement']}")
      .join('\n');
  var increment = "${station['increment'] ?? ''}",
      unit = station['unit'] as String? ?? 'kg';
  String? error;
  return showJournalDialog<Json>(
    context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: Text(station['name'] == null ? 'Add station' : 'Edit station'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            TextFormField(
              initialValue: name,
              decoration: const JournalInput(labelText: 'Station name'),
              onChanged: (v) => name = v.trim(),
            ),
            TextFormField(
              initialValue: aliases,
              decoration: const JournalInput(
                labelText: 'Aliases',
                helperText: 'Separate entries with commas',
              ),
              onChanged: (v) => aliases = v,
            ),
            TextFormField(
              initialValue: handles,
              decoration: const JournalInput(
                labelText: 'Attachments',
                helperText: 'Separate entries with commas',
              ),
              onChanged: (v) => handles = v,
            ),
            TextFormField(
              initialValue: moves,
              maxLines: null,
              decoration: const JournalInput(
                labelText: 'Exercises at this station',
                hintText:
                    'Leg curl | knee flexion\nLeg extension | knee extension',
              ),
              onChanged: (v) => moves = v,
            ),
            TextFormField(
              initialValue: increment,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const JournalInput(
                labelText: 'Increment',
                helperText: 'Optional weight step',
              ),
              onChanged: (v) => increment = v.trim(),
            ),
            DropdownButtonFormField(
              decoration: const JournalInput(labelText: 'Unit'),
              initialValue: unit,
              items: [
                for (final u in ['kg', 'lb'])
                  DropdownMenuItem(value: u, child: Text(u)),
              ],
              onChanged: (v) => unit = v!,
            ),
            if (error != null) JournalNotice(JournalStatus.error, error!),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final step = double.tryParse(increment);
              if (name.isEmpty ||
                  (increment.isNotEmpty &&
                      (step == null || !step.isFinite || step <= 0))) {
                update(
                  () => error = 'Enter a station name and a positive increment, or leave the increment blank.',
                );
                return;
              }
              if (stations.any(
                (other) =>
                    other['id'] != station['id'] &&
                    other['name'].toLowerCase() == name.toLowerCase(),
              )) {
                update(() => error = 'That station name already exists.');
                return;
              }
              final exercises = <Json>[];
              for (final row
                  in moves.split('\n').where((s) => s.trim().isNotEmpty)) {
                final parts = row.split('|').map((s) => s.trim()).toList();
                if (parts.first.isEmpty) {
                  update(() => error = 'Enter an exercise name on each line.');
                  return;
                }
                exercises.add({
                  'exercise': parts.first,
                  'movement': parts.length > 1 ? parts[1] : '',
                });
              }
              Navigator.pop(c, <String, dynamic>{
                ...station,
                'name': name,
                'aliases': commaList(aliases),
                'attachments': commaList(handles),
                'moves': exercises,
                'increment': step,
                'unit': unit,
              });
            },
            child: const Text('Save station'),
          ),
        ],
      ),
    ),
  );
}

class GymProfile extends StatefulWidget {
  const GymProfile({super.key, required this.store});
  final JournalStore store;
  @override
  State<GymProfile> createState() => _GymProfileState();
}

class _GymProfileState extends State<GymProfile> {
  late final ref = widget.store.owner.collection('settings').doc('gym');
  Future<void> edit(List<Json> stations, Json? old) async {
    final s = await editStation(
      context,
      old ?? {'id': widget.store.sessions.doc().id},
      stations: stations,
    );
    if (s == null || !mounted) return;
    final failed = journalFailure(context, 'Could not save this station');
    final next = [
      for (final existing in stations)
        if (existing['id'] != s['id']) existing else s,
      if (old == null) s,
    ];
    unawaited(
      widget.store.writer.set(ref, {'stations': next}).catchError(failed),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gym equipment')),
    body: StreamBuilder(
      stream: ref.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: snapshot.hasError
                ? JournalNotice(
                    JournalStatus.error,
                    failureText(
                      'Gym equipment could not be loaded',
                      snapshot.error!,
                      retry: 'open this screen again',
                    ),
                  )
                : const JournalNotice(JournalStatus.loading, 'Gym equipment'),
          );
        }
        final stations = List<Json>.from(
          snapshot.data?.data()?['stations'] ?? [],
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (stations.isEmpty)
              const JournalNotice(
                JournalStatus.empty,
                'Add the stations at your gym. Routines and swaps use them.',
              ),
            for (final s in stations)
              ListTile(
                contentPadding: EdgeInsets.zero,
                shape: Border(
                  bottom: BorderSide(color: Theme.of(context).dividerColor),
                ),
                leading: const Icon(Icons.fitness_center),
                title: Text(s['name']),
                subtitle: Text(
                  [
                    ...?s['aliases'] as List?,
                    ...s['attachments'],
                    for (final m in s['moves']) m['exercise'],
                    if (s['increment'] != null)
                      "+${s['increment']} ${s['unit']}",
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => edit(stations, s),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => edit(stations, null),
              icon: const Icon(Icons.add),
              label: const Text('Add station'),
            ),
          ],
        );
      },
    ),
  );
}
