import 'package:material_ui/material_ui.dart';

import 'journal_components.dart';
import 'interpretation.dart';
import 'journal_theme.dart';
import 'model.dart';
import 'progress.dart';

String setSummary(Json a) =>
    loadRuns(
          a['sets'] as List? ?? [],
          (s) => "${s['weight']['value'] ?? '?'} ${s['unit']['value'] ?? '?'}",
        )
        .map(
          (r) =>
              "${r.$1} × ${r.$2.map((s) => s['reps']['value'] ?? '?').join(', ')}",
        )
        .join('  ·  ');

Future<Json?> editRules(BuildContext context, Json current) {
  var sets = '${current['sets'] ?? 3}',
      reps = '${current['reps'] ?? ''}',
      warmup = '${current['warmupMinutes'] ?? 20}';
  var unit = current['unit'] ?? '';
  var aliases = (current['aliases'] as Map? ?? {}).entries
      .map((e) => '${e.key} = ${e.value}')
      .join('\n');
  String? error;
  return showDialog<Json>(
    useRootNavigator: false,
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: const Text('Personal shorthand'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            TextFormField(
              initialValue: sets,
              decoration: const JournalInput(labelText: 'Default sets'),
              onChanged: (v) => sets = v,
            ),
            TextFormField(
              initialValue: reps,
              decoration: const JournalInput(
                labelText: 'Default reps (optional)',
              ),
              onChanged: (v) => reps = v,
            ),
            TextFormField(
              initialValue: unit,
              decoration: const JournalInput(
                labelText: 'Default unit (kg, lb or blank)',
              ),
              onChanged: (v) => unit = v.trim().toLowerCase(),
            ),
            TextFormField(
              initialValue: warmup,
              decoration: const JournalInput(
                labelText: 'Usual warm-up minutes',
              ),
              onChanged: (v) => warmup = v,
            ),
            TextFormField(
              initialValue: aliases,
              maxLines: null,
              decoration: const JournalInput(
                labelText: 'Aliases',
                hintText: 'nickname = exercise, one per line',
              ),
              onChanged: (v) => aliases = v,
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
              final count = int.tryParse(sets),
                  rep = int.tryParse(reps),
                  minutes = int.tryParse(warmup);
              final names = <String, String>{};
              for (final row
                  in aliases.split('\n').where((s) => s.trim().isNotEmpty)) {
                final parts = row.split('=').map((s) => s.trim()).toList();
                if (parts.length != 2 || parts.any((s) => s.isEmpty)) {
                  update(
                    () => error = 'Enter each alias as nickname = exercise.',
                  );
                  return;
                }
                names[parts[0].toLowerCase()] = parts[1];
              }
              if (count == null ||
                  count < 1 ||
                  count > 100 ||
                  (reps.isNotEmpty && (rep == null || rep < 1)) ||
                  minutes == null ||
                  minutes <= 0 ||
                  !['', 'kg', 'lb'].contains(unit)) {
                update(
                  () => error = 'Check the set count, reps, unit and duration.',
                );
                return;
              }
              Navigator.pop(c, <String, dynamic>{
                'sets': count,
                'reps': rep,
                'unit': unit == '' ? null : unit,
                'warmupMinutes': minutes,
                'aliases': names,
                'revision': (current['revision'] ?? 0) + 1,
              });
            },
            child: const Text('Save rules'),
          ),
        ],
      ),
    ),
  );
}

Future<Json?> correctAnnotation(BuildContext context, Json original) {
  final name = original['exercise']['value'] as String? ?? '';
  var exercise = name,
      station = original['station']['value'] as String? ?? '',
      handle = original['attachment']['value'] as String? ?? '';
  var saveAlias = false;
  final reported = Map<String, dynamic>.from(original['context'] ?? {});
  var comment = original['comment'] as String? ?? '';
  var values = (original['sets'] as List)
      .map(
        (s) =>
            "${s['weight']['value'] ?? '?'} ${s['unit']['value'] ?? '?'} × ${s['reps']['value'] ?? '?'}",
      )
      .join('\n');
  String? error;
  Json reviewed(Object? value) => {
    'value': value,
    'source': 'Reviewed by user',
    'origin': value == null ? 'unknown' : 'confirmed',
  };
  return showDialog<Json>(
    useRootNavigator: false,
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: const Text('Review interpretation'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            TextFormField(
              initialValue: exercise,
              decoration: const JournalInput(labelText: 'Exercise'),
              onChanged: (v) => exercise = v.trim(),
            ),
            TextFormField(
              initialValue: station,
              decoration: const JournalInput(labelText: 'Station or setup'),
              onChanged: (v) => station = v.trim(),
            ),
            TextFormField(
              initialValue: handle,
              decoration: const JournalInput(labelText: 'Attachment'),
              onChanged: (v) => handle = v.trim(),
            ),
            TextFormField(
              initialValue: values,
              maxLines: null,
              decoration: const JournalInput(
                labelText: 'Sets · weight unit × reps',
                hintText: '20 kg × 12',
              ),
              onChanged: (v) => values = v,
            ),
            TextFormField(
              initialValue: comment,
              maxLines: null,
              decoration: const JournalInput(labelText: 'Comment'),
              onChanged: (v) => comment = v,
            ),
            for (final field in ['effort', 'during', 'after'])
              TextFormField(
                initialValue: reported[field] ?? '',
                decoration: JournalInput(
                  labelText: {
                    'effort': 'Effort',
                    'during': 'During exercise',
                    'after': 'After exercise',
                  }[field],
                ),
                onChanged: (v) => reported[field] = v.trim(),
              ),
            CheckboxListTile(
              value: saveAlias,
              onChanged: (v) => update(() => saveAlias = v!),
              title: const Text('Save exercise name as an alias'),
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
              final sets = <Json>[];
              for (final row
                  in values.split('\n').where((s) => s.trim().isNotEmpty)) {
                final m = RegExp(
                  r'^\s*(\d+(?:\.\d+)?|\?)\s*(kg|lb|\?)\s*[x×]\s*(\d+|\?)\s*$',
                  caseSensitive: false,
                ).firstMatch(row);
                if (m == null) {
                  update(
                    () => error = 'Use weight unit × reps on each line. Use ? for an open field.',
                  );
                  return;
                }
                sets.add({
                  'weight': reviewed(num.tryParse(m[1]!)),
                  'unit': reviewed(m[2] == '?' ? null : m[2]!.toLowerCase()),
                  'reps': reviewed(int.tryParse(m[3]!)),
                });
              }
              final corrected = {
                ...original,
                'exercise': reviewed(exercise.isEmpty ? null : exercise),
                'station': reviewed(station.isEmpty ? null : station),
                'attachment': reviewed(handle.isEmpty ? null : handle),
                'sets': sets,
                'setCount': reviewed(sets.length),
                'context': reported,
                'comment': comment,
                'review': <String>[],
              };
              Navigator.pop(c, <String, dynamic>{
                'annotation': corrected,
                'alias': saveAlias ? original['exercise']['source'] : null,
              });
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    ),
  );
}

/// Shows how each line of the note was read, under the line it came from.
class NoteReading extends StatelessWidget {
  const NoteReading({
    super.key,
    required this.lines,
    required this.entries,
    required this.correct,
    required this.retry,
    required this.shorthand,
  });
  final List<Json> lines;
  final Map<String, Json> entries;
  final ValueChanged<String> correct;
  final ValueChanged<Json> retry;
  final VoidCallback shorthand;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Read from your note',
                  style: theme.textTheme.titleLarge!.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: shorthand,
              child: const Text('Shorthand'),
            ),
          ],
        ),
        for (final (index, line) in lines.indexed)
          if (entries[line['id']] case final entry?)
            InterpretationRow(
              key: ValueKey(line['id']),
              number: index + 1,
              source: line['text'],
              entry: entry,
              correct: () => correct(line['id']),
              retry: () => retry(line),
            ),
      ],
    );
  }
}

class InterpretationRow extends StatelessWidget {
  const InterpretationRow({
    super.key,
    required this.number,
    required this.source,
    required this.entry,
    required this.correct,
    required this.retry,
  });
  final int number;
  final String source;
  final Json entry;
  final VoidCallback correct, retry;

  @override
  Widget build(BuildContext context) {
    final a = entry['annotation'] as Json;
    final state = entry['state'];
    final summary = [
      setSummary(a),
      a['comment'],
      previewText(a),
    ].whereType<String>().where((v) => v.isNotEmpty).join('\n');
    final questions = List<String>.from(a['review']);
    final theme = Theme.of(context);
    final roles = JournalRoles.of(context);
    final quiet = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: roles.divider.withValues(alpha: .4)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  a['exercise']['value'] ?? source,
                  style: theme.textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                state == 'reviewed'
                    ? 'Line $number · Reviewed'
                    : 'Line $number',
                semanticsLabel:
                    'Line $number, $source${state == 'reviewed' ? ', Reviewed' : ''}',
                style: theme.textTheme.bodySmall!.merge(quiet),
              ),
              IconButton(
                tooltip: 'Correct interpretation',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: correct,
              ),
            ],
          ),
          // The first local guess can be wrong, so it waits for the reading.
          if (state == 'pending')
            Semantics(liveRegion: true, child: Text('Reading…', style: quiet))
          else ...[
            Text(summary.isEmpty ? 'No sets found in this line' : summary),
            if (questions.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: roles.warning,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: correct,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 20),
                  label: Text(
                    questions.length == 1
                        ? questions.first
                        : '${questions.first} · ${questions.length - 1} more',
                  ),
                ),
              ),
          ],
          if (state == 'retry')
            JournalRow(
              'Retry interpretation',
              icon: Icons.refresh,
              onPressed: retry,
            ),
        ],
      ),
    );
  }
}
