import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'failure.dart';
import 'history.dart' show SourceNote;
import 'interpretation.dart';
import 'journal_components.dart';
import 'journal_store.dart';
import 'model.dart';
import 'review.dart';

DateTime? noteDate(String input) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) return null;
  final d = DateTime.tryParse(input);
  return d != null && d.toIso8601String().startsWith(input) ? d : null;
}

List<Json> stageSessions(
  String source,
  String Function() newId,
  Json rules, {
  List<Json> equipment = const [],
}) {
  final result = <Json>[];
  for (final block in source.trim().split(
    RegExp(r'\n\s*\n|\n(?=\d{4}-\d{2}-\d{2}\s*\n)'),
  )) {
    if (block.trim().isEmpty) continue;
    final rows = block.trim().split('\n');
    final date = noteDate(rows.first.trim());
    final lines = [
      for (final row in rows.skip(date == null ? 0 : 1))
        {'id': newId(), 'revision': 1, 'text': row},
    ];
    result.add({
      'id': newId(),
      'date': date?.toIso8601String().substring(0, 10) ?? '',
      'approved': true,
      'original': block,
      'lines': lines,
      'annotations': annotateLines(lines, rules, {}, equipment: equipment),
    });
  }
  return result;
}

class HistoricalImport extends StatefulWidget {
  const HistoricalImport({super.key, required this.store});
  final JournalStore store;
  @override
  State<HistoricalImport> createState() => _HistoricalImportState();
}

class _HistoricalImportState extends State<HistoricalImport> {
  final source = TextEditingController();
  List<Json> sessions = [];
  Json rules = defaultRules;
  List<Json> equipment = [];
  bool ready = false, saving = false, saved = false;
  String? error;

  /// Whether approval found a date it can't read. Each one then says so.
  bool badDate = false;
  String batchId = '';
  DocumentReference<Json> get stage =>
      widget.store.owner.collection('state').doc('noteImport');
  String newId() => widget.store.sessions.doc().id;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    source.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (error != null) setState(() => error = null);
    try {
      final docs = await Future.wait([
        stage.get(),
        widget.store.owner.collection('settings').doc('rules').get(),
        widget.store.owner.collection('settings').doc('gym').get(),
      ]);
      if (!mounted) return;
      final old = docs[0].data() ?? {};
      setState(() {
        rules = {...defaultRules, ...?docs[1].data()};
        equipment = List<Json>.from(docs[2].data()?['stations'] ?? []);
        batchId = old['id'] ?? newId();
        source.text = old['source'] ?? '';
        sessions = List<Json>.from(old['sessions'] ?? []);
        saved = old['saved'] ?? false;
        ready = true;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => error = failureText(
            'Could not load your import',
            e,
            retry: 'open this screen again',
          ),
        );
      }
    }
  }

  Json get state => {
    'id': batchId,
    'source': source.text,
    'sessions': sessions,
    'saved': saved,
  };
  void persist() {
    unawaited(
      widget.store.writer.set(stage, state).catchError((Object e) {
        if (mounted) {
          setState(
            () => error = failureText(
              'Could not save this preview',
              e,
              retry: 'edit it to save again',
            ),
          );
        }
      }),
    );
  }

  void preview() {
    if (source.text.trim().isEmpty) {
      setState(() => error = 'Paste at least one session first.');
      return;
    }
    setState(() {
      sessions = stageSessions(source.text, newId, rules, equipment: equipment);
      error = null;
    });
    persist();
    unawaited(modelReview());
  }

  Future<void> modelReview() async {
    for (final session in [...sessions]) {
      for (final line in List<Json>.from(session['lines'])) {
        if (!mounted || saved || saving || !sessions.contains(session)) return;
        final entry = readAnnotations(session['annotations'])[line['id']];
        if (entry == null || !['pending', 'retry'].contains(entry['state'])) {
          continue;
        }
        Json result;
        try {
          result = await contextualize(line, entry, rules, equipment);
        } catch (_) {
          result = {...entry, 'state': 'retry'};
        }
        if (!mounted || saved || saving || !sessions.contains(session)) return;
        if (acceptsModel(
          readAnnotations(session['annotations'])[line['id']],
          entry,
        )) {
          setState(() => session['annotations'][line['id']] = result);
          persist();
        }
      }
    }
  }

  void boundaries(int sessionIndex, int rowIndex) {
    final session = sessions[sessionIndex];
    final lines = List<Json>.from(session['lines']);
    if (rowIndex == 0) {
      final previous = sessions[sessionIndex - 1];
      previous['lines'] = [...previous['lines'], ...lines];
      previous['original'] =
          "${previous['original']}\n\n${session['original']}";
      previous['annotations'] = annotateLines(
        List<Json>.from(previous['lines']),
        rules,
        {
          ...readAnnotations(previous['annotations']),
          ...readAnnotations(session['annotations']),
        },
        equipment: equipment,
      );
      sessions.removeAt(sessionIndex);
    } else {
      final right = lines.sublist(rowIndex);
      final old = readAnnotations(session['annotations']);
      session['lines'] = lines.sublist(0, rowIndex);
      session['original'] = (session['lines'] as List)
          .map((l) => l['text'])
          .join('\n');
      session['annotations'] = annotateLines(
        List<Json>.from(session['lines']),
        rules,
        old,
        equipment: equipment,
      );
      sessions.insert(sessionIndex + 1, {
        'id': newId(),
        'date': '',
        'approved': true,
        'lines': right,
        'original': right.map((l) => l['text']).join('\n'),
        'annotations': annotateLines(right, rules, old, equipment: equipment),
      });
    }
    setState(() => badDate = hasBadDate());
    persist();
  }

  Future<void> correct(Json session, Json line) async {
    final id = line['id'];
    final entry = session['annotations'][id] as Json;
    final next = await correctAnnotation(context, entry['annotation']);
    if (!mounted || next == null) return;
    setState(
      () => session['annotations'][id] = {
        ...entry,
        'state': 'reviewed',
        'annotation': next['annotation'],
      },
    );
    final alias = next['alias'] as String?;
    if (alias != null && alias.isNotEmpty) {
      rules = {
        ...rules,
        'revision': rules['revision'] + 1,
        'aliases': {
          ...rules['aliases'],
          alias.toLowerCase(): next['annotation']['exercise']['value'],
        },
      };
      unawaited(
        widget.store.writer
            .set(widget.store.owner.collection('settings').doc('rules'), rules)
            .catchError(journalFailure(context, 'Could not save this alias')),
      );
    }
    persist();
  }

  bool unreadable(String date) => date != '' && noteDate(date) == null;
  bool hasBadDate() =>
      sessions.any((s) => s['approved'] == true && unreadable(s['date']));

  Future<void> approve() async {
    final selected = sessions.where((s) => s['approved'] == true).toList();
    if (selected.isEmpty || saving) return;
    if (selected.any((s) => unreadable(s['date']))) {
      setState(() => badDate = true);
      return;
    }
    setState(() {
      badDate = false;
      saving = true;
      error = null;
    });
    try {
      await widget.store.writer.set(stage, state);
      for (final s in selected) {
        final date = noteDate(s['date']);
        await widget.store.writer.set(widget.store.sessions.doc(s['id']), {
          ...s,
          'date': date == null ? null : Timestamp.fromDate(date),
          'source': 'Historical note',
          'kind': 'workout',
          'batchId': batchId,
          'sourceOrder': sessions.indexOf(s) + 1,
          'sourceNote': source.text,
          'activities': manualActivities(
            s['original'],
            usualWarmup: rules['warmupMinutes'],
          ),
        });
      }
      await widget.store.writer.set(stage, {...state, 'saved': true});
      if (mounted) setState(() => saved = true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = failureText(
            'Save interrupted',
            e,
            retry: 'approve these sessions again',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// How many of [count] sessions, in words.
  static String counted(int count) =>
      '$count ${count == 1 ? 'session' : 'sessions'}';

  void startOver() {
    setState(() {
      sessions = [];
      saved = false;
      badDate = false;
      source.clear();
      batchId = newId();
    });
    persist();
  }

  void editSource() {
    setState(() {
      sessions = [];
      badDate = false;
      error = null;
    });
    persist();
  }

  @override
  Widget build(BuildContext context) {
    final selected = sessions.where((s) => s['approved'] == true).length;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final notice = error == null
        ? null
        : JournalNotice(JournalStatus.error, error!);
    final footer = switch (null) {
      _ when !ready =>
        error == null
            ? null
            : JournalFooter(
                'Retry',
                notice: notice,
                onPressed: load,
                inScroll: keyboardOpen,
              ),
      _ when saved => JournalFooter(
        'Start another import',
        notice: notice,
        onPressed: startOver,
        inScroll: keyboardOpen,
      ),
      _ when sessions.isEmpty => JournalFooter(
        'Preview sessions',
        notice: notice,
        onPressed: preview,
        inScroll: keyboardOpen,
      ),
      _ => JournalFooter(
        'Approve ${counted(selected)}',
        busy: saving,
        notice: badDate
            ? const JournalNotice(
                JournalStatus.error,
                'Correct the dates marked above, or leave them blank.',
              )
            : notice,
        onPressed: selected == 0 ? null : approve,
        secondary: 'Edit pasted source',
        onSecondary: editSource,
        inScroll: keyboardOpen,
      ),
    };
    return Scaffold(
      appBar: AppBar(title: const JournalFit('Import workout notes')),
      bottomNavigationBar: keyboardOpen ? null : footer,
      body: !ready
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: error == null
                  ? const JournalNotice(JournalStatus.loading, 'Your import')
                  : null,
            )
          : saved
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
              children: [
                const Center(child: JournalMark(Icons.check)),
                const SizedBox(height: 16),
                Center(
                  child: JournalNotice(
                    JournalStatus.success,
                    '${counted(selected)} saved',
                  ),
                ),
                if (keyboardOpen) footer!,
              ],
            )
          : sessions.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                const JournalHeading('Paste your notes'),
                const Text(
                  'Start each session with its date, such as 2026-12-20. '
                  'Separate sessions with a blank line.',
                ),
                const SizedBox(height: 16),
                JournalField('Workout notes', controller: source, lines: 6),
                if (keyboardOpen) footer!,
              ],
            )
          // Only the sessions in view build, so a long history stays quick.
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: sessions.length + 1 + (keyboardOpen ? 1 : 0),
              itemBuilder: (context, index) => index == sessions.length
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: OutlinedButton(
                        style: journalOutline(context),
                        onPressed: saving ? null : modelReview,
                        child: const Text('Retry model review'),
                      ),
                    )
                  : keyboardOpen && index == sessions.length + 1
                  ? footer!
                  : review(context, index),
            ),
    );
  }

  /// One session: whether to save it, its date, then each source line above
  /// what was read from it.
  Widget review(BuildContext context, int index) {
    final session = sessions[index];
    return Column(
      key: ValueKey(session['id']),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JournalHeading('Session ${index + 1}'),
        CheckboxListTile(
          value: session['approved'],
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Include this session'),
          onChanged: saving
              ? null
              : (v) {
                  setState(() {
                    session['approved'] = v;
                    badDate = hasBadDate();
                  });
                  persist();
                },
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: session['date'],
          enabled: !saving,
          decoration: JournalInput(
            labelText: 'Date · blank for undated',
            hintText: 'YYYY-MM-DD',
            errorText:
                badDate &&
                    session['approved'] == true &&
                    unreadable(session['date'])
                ? 'Use a valid YYYY-MM-DD date or leave it blank.'
                : null,
          ),
          onChanged: (v) {
            session['date'] = v.trim();
            if (badDate) {
              setState(() => badDate = hasBadDate());
            }
            persist();
          },
        ),
        for (final (i, line) in List<Json>.from(session['lines']).indexed) ...[
          if (i > 0 || index > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: journalButton(context),
                onPressed: saving ? null : () => boundaries(index, i),
                icon: Icon(i == 0 ? Icons.merge : Icons.content_cut, size: 18),
                label: Text(
                  i == 0 ? 'Merge with previous session' : 'Split session here',
                ),
              ),
            )
          else
            const SizedBox(height: 16),
          SourceNote(line['text']),
          const SizedBox(height: 8),
          if (session['annotations'][line['id']] case final Json entry)
            JournalFact(
              entry['annotation']['exercise']['value'] ?? 'Open exercise',
              [
                setSummary(entry['annotation']),
                ...entry['annotation']['review'],
                previewText(entry['annotation']),
              ].whereType<String>().where((v) => v.isNotEmpty).join('\n'),
              trailing: IconButton(
                style: journalButton(context),
                tooltip: 'Review row',
                onPressed: saving ? null : () => correct(session, line),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
        ],
      ],
    );
  }
}
