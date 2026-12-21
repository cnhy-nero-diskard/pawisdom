import 'package:material_ui/material_ui.dart';

import 'guidance.dart';
import 'history.dart';
import 'journal_components.dart';
import 'interpretation.dart';
import 'journal_store.dart';
import 'progress.dart';

class PlanPanel extends StatelessWidget {
  const PlanPanel({
    super.key,
    required this.item,
    required this.store,
    required this.records,
    required this.gym,
    required this.onChange,
    required this.actions,
    required this.resting,
    this.retry,
  });
  final List<Widget> actions;
  final bool resting;
  final VoidCallback? retry;
  final Json item;
  final JournalStore store;
  final List<Json> records, gym;
  final void Function(Json) onChange;

  Future<void> starting(BuildContext context) async {
    var text = '';
    String? error;
    final sets = await showDialog<List<Json>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          scrollable: true,
          title: const Text('Starting targets'),
          content: TextField(
            maxLines: null,
            decoration: InputDecoration(
              labelText: 'One set per line',
              hintText: '10 kg × 12',
              errorText: error,
            ),
            onChanged: (v) => text = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final values = <Json>[];
                for (final row in text.trim().split('\n')) {
                  final m = RegExp(
                    r'^\s*(\d+(?:\.\d+)?)\s*(kg|lb)\s*[x×]\s*(\d+)\s*$',
                    caseSensitive: false,
                  ).firstMatch(row);
                  if (m == null || int.parse(m[3]!) < 1) {
                    update(() => error = 'Use weight, kg or lb, × and reps.');
                    return;
                  }
                  values.add({
                    'weight': num.parse(m[1]!),
                    'unit': m[2]!.toLowerCase(),
                    'reps': int.parse(m[3]!),
                  });
                }
                Navigator.pop(c, values);
              },
              child: const Text('Use starting targets'),
            ),
          ],
        ),
      ),
    );
    if (sets != null) onChange({...item, 'targets': sets, 'cursor': 0});
  }

  @override
  Widget build(BuildContext context) {
    final history = comparableResults(records, item);
    final station = gym
        .where((s) => same(s['name'], item['station']))
        .firstOrNull;
    final proposal = progression(history, station);
    final targets = List<Json>.from(item['targets'] ?? []);
    final cursor = item['cursor'] as int? ?? 0;
    final scheme = Theme.of(context).colorScheme;
    final setup = [
      item['station'],
      item['attachment'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final revised = easeRemaining(targets, cursor);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (setup.isNotEmpty) Text(setup),
          if (retry != null)
            JournalRow(
              'History unavailable · Retry',
              icon: Icons.refresh,
              onPressed: retry,
            ),
          if (targets.isEmpty && retry == null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: DefaultTextStyle(
                style: Theme.of(context).textTheme.bodyMedium!
                    .copyWith(color: scheme.onPrimaryContainer),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (history.isNotEmpty)
                      Text(
                        'Proposed · ${targetsText(proposal['targets'])}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    Text(proposal['reason']),
                    if (history.isEmpty)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.onPrimaryContainer,
                        ),
                        onPressed: () => starting(context),
                        child: const Text('Enter starting targets'),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        children: [
                          if (proposal['increase'] == true)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: scheme.onPrimaryContainer,
                                foregroundColor: scheme.primaryContainer,
                              ),
                              onPressed: () => onChange({
                                ...item,
                                'targets': proposal['targets'],
                                'cursor': 0,
                              }),
                              child: const Text('Accept target'),
                            ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.onPrimaryContainer,
                            ),
                            onPressed: () => onChange({
                              ...item,
                              'targets': history.first['sets'],
                              'repeat': true,
                              'cursor': 0,
                            }),
                            child: const Text('Repeat last time'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          if (targets.isNotEmpty) ...[
            if (!resting || cursor >= targets.length)
              Text(
                cursor < targets.length
                    ? 'Set ${cursor + 1} · ${targetsText([targets[cursor]])}'
                    : 'All planned sets reached',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            if (item['hardProposal'] == true && revised != null) ...[
              Text(
                'The last set felt hard. Try one fewer rep on set ${cursor + 1}.',
              ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => onChange({...item, 'hardProposal': false}),
                    child: const Text('Keep target'),
                  ),
                  FilledButton(
                    onPressed: () => onChange({
                      ...item,
                      'targets': revised,
                      'hardProposal': false,
                    }),
                    child: const Text('Accept revision'),
                  ),
                ],
              ),
            ],
          ],
          Wrap(
            children: [
              if (cursor > 0 && revised != null && item['hardProposal'] != true)
                OutlinedButton(
                  onPressed: () => onChange({...item, 'hardProposal': true}),
                  child: const Text('Hard'),
                ),
              ...actions,
              if (history.isNotEmpty)
                TextButton(
                  onPressed: () => showJournalSheet<void>(
                    context,
                    title: 'Last time',
                    builder: (sheet) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(targetsText(history.first['sets'])),
                        if (history.first['context'] != '')
                          Text(history.first['context']),
                        JournalRow(
                          dateLabel(history.first['date']),
                          icon: Icons.history,
                          onPressed: () {
                            Navigator.pop(sheet);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SessionDetail(
                                  store: store,
                                  id: history.first['session'],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Last time'),
                ),
              if (targets.isNotEmpty)
                TextButton(
                  onPressed: () => showJournalSheet<void>(
                    context,
                    title: 'Plan · ${targets.length} sets',
                    builder: (sheet) => Column(
                      children: [
                        Text(targetsText(targets)),
                        JournalRow(
                          'Enter starting targets',
                          onPressed: () {
                            Navigator.pop(sheet);
                            starting(context);
                          },
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Plan'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
