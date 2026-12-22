import 'package:material_ui/material_ui.dart';

import 'guidance.dart';
import 'interpretation.dart';
import 'model.dart';
import 'journal_components.dart';

Future<Json?> chooseSwap(
  BuildContext context,
  Json item,
  List<Json> gym,
  List<String> currentBusy,
  void Function(List<String>) updateBusy,
) {
  final busy = currentBusy.toSet();
  Json? suggestion;
  String? reason;
  bool loading = false;
  return showJournalDialog<Json>(
    context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: JournalWords(
          "Swap ${item['exercise']}",
          inset: JournalWords.dialog,
        ),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Busy stations', style: Theme.of(c).textTheme.titleMedium),
            for (final station in gym)
              CheckboxListTile(
                // Leaves room for whole words in large text.
                contentPadding: journalLarge(c) ? EdgeInsets.zero : null,
                title: Text(station['name']),
                value: busy.contains(station['name']),
                onChanged: loading
                    ? null
                    : (v) {
                        update(() {
                          if (v == true) {
                            busy.add(station['name']);
                          } else {
                            busy.remove(station['name']);
                          }
                          suggestion = null;
                          reason = null;
                        });
                        updateBusy(busy.toList());
                      },
              ),
            if (gym.isEmpty)
              const JournalNotice(
                JournalStatus.empty,
                'Add stations under Gym equipment in Profile first.',
              ),
            if (loading) const JournalProgress('Finding a substitute'),
            if (suggestion != null)
              Text("${suggestion!['exercise']} · ${suggestion!['station']}"),
            if (reason != null)
              JournalNotice(
                suggestion == null
                    ? JournalStatus.warning
                    : JournalStatus.success,
                reason!,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          if (suggestion != null)
            FilledButton(
              onPressed: () => Navigator.pop(c, suggestion),
              child: const Text('Use substitute'),
            )
          else
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      final available = swapOptions(item, gym, busy.toList());
                      if (available.isEmpty) {
                        update(
                          () => reason = 'No available alternatives in your gym list. Add stations under Gym equipment in Profile.',
                        );
                        return;
                      }
                      update(() {
                        loading = true;
                        reason = null;
                      });
                      try {
                        final candidate = await suggestSubstitute(
                          item,
                          available,
                        );
                        if (!c.mounted) return;
                        update(() {
                          final chosen = applySwap(
                            item,
                            candidate?['id'],
                            available,
                            busy.toList(),
                          );
                          suggestion = chosen == null
                              ? null
                              : {...chosen, 'suggestedBy': candidate!['model']};
                          reason = suggestion == null
                              ? 'No matching substitute found. Free a busy station or try again.'
                              : candidate!['reason'];
                        });
                      } catch (_) {
                        if (c.mounted) {
                          update(
                            () => reason = 'Unable to suggest a substitute. Try again when connected.',
                          );
                        }
                      } finally {
                        if (c.mounted) update(() => loading = false);
                      }
                    },
              child: Text(reason == null ? 'Suggest substitute' : 'Retry'),
            ),
        ],
      ),
    ),
  );
}
