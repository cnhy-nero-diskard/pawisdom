import 'package:material_ui/material_ui.dart';

import 'journal_components.dart';
import 'journal_store.dart';

class ObservationForm extends StatefulWidget {
  const ObservationForm({super.key, required this.lines});
  final List<Fields> lines;

  @override
  State<ObservationForm> createState() => _ObservationFormState();
}

class _ObservationFormState extends State<ObservationForm> {
  String? line;
  String when = 'After workout';
  String effort = '';
  String before = '';
  String after = '';
  String note = '';
  String? error;

  Fields? reading(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final bpm = RegExp(
      r'^(\d+)\s*(?:bpm)?$',
      caseSensitive: false,
    ).firstMatch(text);
    return bpm == null ? {'zone': text} : {'bpm': int.parse(bpm[1]!)};
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Training context'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            DropdownButtonFormField<String>(
              itemHeight: null,
              initialValue: line ?? '',
              decoration: const JournalInput(labelText: 'Attach to'),
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: '', child: Text('Workout')),
                for (final item in widget.lines.where(
                  (l) => l['text'].toString().isNotEmpty,
                ))
                  DropdownMenuItem(
                    value: item['id'] as String,
                    child: Text(item['text'], overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => line = v,
            ),
            DropdownButtonFormField<String>(
              initialValue: when,
              isExpanded: true,
              itemHeight: null,
              decoration: const JournalInput(labelText: 'Timing'),
              items: [
                for (final value in [
                  'Before workout',
                  'During workout',
                  'After workout',
                ])
                  DropdownMenuItem(value: value, child: Text(value)),
              ],
              onChanged: (v) => when = v!,
            ),
            TextField(
              decoration: const JournalInput(labelText: 'Effort'),
              onChanged: (v) => effort = v,
            ),
            TextField(
              decoration: const JournalInput(labelText: 'Before · BPM or zone'),
              onChanged: (v) => before = v,
            ),
            TextField(
              decoration: const JournalInput(labelText: 'After · BPM or zone'),
              onChanged: (v) => after = v,
            ),
            TextField(
              decoration: const JournalInput(labelText: 'Observation'),
              maxLines: null,
              onChanged: (v) => note = v,
            ),
            if (error != null) JournalNotice(JournalStatus.error, error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if ([effort, before, after, note].every((v) => v.trim().isEmpty)) {
              setState(
                () => error = 'Enter an effort, a reading or an observation.',
              );
              return;
            }
            Navigator.pop(context, <String, dynamic>{
              'lineId': line,
              'when': when,
              'reportedAt': DateTime.now().toIso8601String(),
              'effort': effort.trim(),
              'before': reading(before),
              'after': reading(after),
              'note': note.trim(),
              'lineText': widget.lines
                  .where((l) => l['id'] == line)
                  .firstOrNull?['text'],
            });
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

String observationText(Fields fields) {
  String rate(Map value) =>
      value.containsKey('bpm') ? '${value['bpm']} BPM' : value['zone'];
  return [
    fields['when'],
    fields['lineText'],
    fields['effort'],
    if (fields['before'] != null) 'Before: ${rate(fields['before'])}',
    if (fields['after'] != null) 'After: ${rate(fields['after'])}',
    fields['note'],
  ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
}
