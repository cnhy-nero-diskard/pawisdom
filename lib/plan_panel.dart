import 'package:material_ui/material_ui.dart';

import 'guidance.dart';
import 'history.dart';
import 'journal_components.dart';
import 'journal_theme.dart';
import 'interpretation.dart';
import 'journal_store.dart';
import 'progress.dart';
import 'rest_timer.dart';
import 'today_editor.dart';

class PlanPanel extends StatelessWidget {
  const PlanPanel({
    super.key,
    required this.item,
    required this.store,
    required this.records,
    required this.gym,
    required this.onChange,
    required this.onSwap,
    required this.rest,
    this.retry,
  });
  final VoidCallback onSwap;
  final RestView rest;
  final VoidCallback? retry;
  final Json item;
  final JournalStore store;
  final List<Json> records, gym;
  final void Function(Json) onChange;

  Future<void> starting(BuildContext context) async {
    var text = '';
    String? error;
    final sets = await showJournalDialog<List<Json>>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          scrollable: true,
          title: const Text('Starting targets'),
          content: TextField(
            maxLines: null,
            decoration: JournalInput(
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

  void lastTime(BuildContext context, Json last) => showJournalSheet<void>(
    context,
    title: 'Last time',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(targetsText(last['sets'])),
        if (last['context'] != '') Text(last['context']),
        JournalRow(
          dateLabel(last['date']),
          icon: Icons.history,
          onPressed: () {
            Navigator.pop(sheet);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    SessionDetail(store: store, id: last['session']),
              ),
            );
          },
        ),
      ],
    ),
  );

  Future<void> options(BuildContext context, Json? last) async {
    final chosen = await showJournalSheet<VoidCallback>(
      context,
      title: item['exercise'],
      builder: (sheet) {
        Widget row(String label, IconData icon, VoidCallback action) =>
            JournalRow(
              label,
              icon: icon,
              onPressed: () => Navigator.pop(sheet, action),
            );
        return Column(
          children: [
            row('Swap exercise', Icons.swap_horiz, onSwap),
            if (last != null)
              row('Last time', Icons.history, () => lastTime(context, last)),
            row(
              'Enter starting targets',
              Icons.edit_outlined,
              () => starting(context),
            ),
          ],
        );
      },
    );
    if (context.mounted) chosen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final history = comparableResults(records, item);
    final last = history.firstOrNull;
    final station = gym
        .where((s) => same(s['name'], item['station']))
        .firstOrNull;
    final proposal = progression(history, station);
    final targets = List<Json>.from(item['targets'] ?? []);
    final cursor = item['cursor'] as int? ?? 0;
    final resting = rest.running;
    final large = journalLarge(context);
    final reached = targets.isNotEmpty && cursor >= targets.length;
    final roles = JournalRoles.of(context);
    final text = Theme.of(context).textTheme;
    final quiet = text.bodyMedium!.copyWith(color: roles.onHeader);
    final setup = [
      item['station'],
      item['attachment'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final revised = easeRemaining(targets, cursor);
    final revising = item['hardProposal'] == true && revised != null;
    Widget? below;
    if (cursor > 0 && revised != null && !revising) {
      below = TextButton(
        style: TextButton.styleFrom(
          foregroundColor: roles.onHeader,
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
        ),
        onPressed: () => onChange({...item, 'hardProposal': true}),
        child: const Text('Last set was hard'),
      );
    } else if (reached) {
      below = Text('All planned sets reached', style: quiet);
    }
    final beside = resting
        ? rest.length
        : last == null || targets.isEmpty
        ? null
        : TextButton(
            onPressed: () => lastTime(context, last),
            child: Text(
              'Last time ${lastTimeText(last['sets'], targets)}'.trim(),
              maxLines: large ? null : 1,
              overflow: large ? null : TextOverflow.ellipsis,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: ExerciseTitle(item['exercise'])),
            IconButton(
              tooltip: 'Exercise options',
              color: roles.onHeader,
              icon: const Icon(Icons.more_horiz),
              onPressed: () => options(context, last),
            ),
          ],
        ),
        if (setup.isNotEmpty) Text(setup, style: quiet),
        if (retry != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.refresh),
              onPressed: retry,
              label: const Text('History unavailable · Retry'),
            ),
          ),
        if (resting || targets.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (resting)
            RestCard(
              rest,
              target: reached || targets.isEmpty
                  ? null
                  : targetsText([targets[cursor]]),
              plannedSet: 'set ${cursor + 1} of ${targets.length}',
            )
          else
            PlannedSets(targets, cursor: cursor),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: large
                ? Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [?below, ?beside],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Flexible(child: below ?? const SizedBox.shrink()),
                      if (beside != null) Flexible(child: beside),
                    ],
                  ),
          ),
        ],
        if (revising)
          _Offer(
            title: Text.rich(changedSets(context, revised, targets)),
            label: 'Revised',
            reason:
                'The last set felt hard. Try one fewer rep on set ${cursor + 1}.',
            actions: [
              _OfferButton(
                'Accept revision',
                primary: true,
                onPressed: () => onChange({
                  ...item,
                  'targets': revised,
                  'hardProposal': false,
                }),
              ),
              _OfferButton(
                'Keep target',
                onPressed: () => onChange({...item, 'hardProposal': false}),
              ),
            ],
          ),
        if (targets.isEmpty && retry == null)
          _Offer(
            label: last == null ? null : 'Proposed',
            title: last == null
                ? null
                : Text.rich(
                    changedSets(context, proposal['targets'], last['sets']),
                  ),
            reason: proposal['reason'],
            actions: [
              if (last == null)
                _OfferButton(
                  'Enter starting targets',
                  onPressed: () => starting(context),
                )
              else ...[
                if (proposal['increase'] == true)
                  _OfferButton(
                    'Accept target',
                    primary: true,
                    onPressed: () => onChange({
                      ...item,
                      'targets': proposal['targets'],
                      'cursor': 0,
                    }),
                  ),
                _OfferButton(
                  'Repeat last time',
                  onPressed: () => onChange({
                    ...item,
                    'targets': last['sets'],
                    'repeat': true,
                    'cursor': 0,
                  }),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// The reps alone when every load matches the plan, so they line up with it.
String lastTimeText(List sets, List targets) {
  final loads = {...sets.map(loadText), ...targets.map(loadText)};
  return loads.length == 1
      ? sets.map((s) => s['reps']).join(', ')
      : targetsText(sets);
}

/// Writes [sets] with every load or rep count that differs from [before] in a
/// filled chip.
TextSpan changedSets(BuildContext context, List sets, List before) {
  final roles = JournalRoles.of(context);
  InlineSpan part(String text, bool changed) => !changed
      ? TextSpan(text: text)
      : WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: roles.onAccent,
              borderRadius: BorderRadius.circular(7),
            ),
            // The surrounding text already scales what is placed inside it.
            child: Text(
              text,
              style: TextStyle(color: roles.accent),
              textScaler: TextScaler.noScaling,
            ),
          ),
        );
  bool differs(int i, Object? Function(dynamic) value) =>
      i >= before.length || value(sets[i]) != value(before[i]);
  final spans = <InlineSpan>[];
  var i = 0;
  for (final (load, run) in loadRuns(sets, loadText)) {
    if (spans.isNotEmpty) spans.add(const TextSpan(text: '  ·  '));
    spans
      ..add(part(load, differs(i, loadText)))
      ..add(const TextSpan(text: ' × '));
    for (final (n, set) in run.indexed) {
      if (n > 0) spans.add(const TextSpan(text: ', '));
      spans.add(part('${set['reps']}', differs(i, (s) => s['reps'])));
      i++;
    }
  }
  return TextSpan(children: spans);
}

/// A suggestion on mint, with its reason and the choices it offers.
class _Offer extends StatelessWidget {
  const _Offer({
    required this.label,
    required this.title,
    required this.reason,
    required this.actions,
  });
  final String? label;
  final Widget? title;
  final String reason;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: roles.accent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: DefaultTextStyle(
        style: text.bodyMedium!.copyWith(color: roles.onAccent),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Text(
                label!,
                style: text.labelLarge!.copyWith(color: roles.onAccent),
              ),
            if (title != null)
              DefaultTextStyle(
                style: text.headlineSmall!.copyWith(
                  color: roles.onAccent,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                child: title!,
              ),
            const SizedBox(height: 4),
            Text(reason),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: actions),
          ],
        ),
      ),
    );
  }
}

class _OfferButton extends StatelessWidget {
  const _OfferButton(
    this.label, {
    required this.onPressed,
    this.primary = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final roles = JournalRoles.of(context);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: primary ? roles.onAccent : null,
        foregroundColor: primary ? roles.accent : roles.onAccent,
        side: BorderSide(color: roles.onAccent),
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

/// Every planned set side by side, with the current one filled.
class PlannedSets extends StatefulWidget {
  const PlannedSets(this.targets, {super.key, required this.cursor});
  final List<Json> targets;
  final int cursor;

  @override
  State<PlannedSets> createState() => _PlannedSetsState();
}

class _PlannedSetsState extends State<PlannedSets> {
  final current = GlobalKey();

  @override
  void initState() {
    super.initState();
    reveal();
  }

  @override
  void didUpdateWidget(PlannedSets old) {
    super.didUpdateWidget(old);
    if (old.cursor != widget.cursor) reveal();
  }

  /// Moves only the row of sets, never the page around it.
  void reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final cell = current.currentContext;
    if (cell == null) return;
    Scrollable.of(cell).position
        .ensureVisible(cell.findRenderObject()!, alignment: .5);
  });

  @override
  Widget build(BuildContext context) {
    final count = widget.targets.length;
    const gap = 8.0;
    final least = MediaQuery.textScalerOf(context).scale(84);
    return SizedBox(
      height: restSlot(context),
      child: LayoutBuilder(
        builder: (context, box) {
          final even = (box.maxWidth - gap * (count - 1)) / count;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: gap,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, target) in widget.targets.indexed)
                  SizedBox(
                    key: i == widget.cursor ? current : null,
                    width: even < least ? least : even,
                    child: cell(context, i, target),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget cell(BuildContext context, int i, Json target) {
    final roles = JournalRoles.of(context);
    final text = Theme.of(context).textTheme;
    final now = i == widget.cursor, done = i < widget.cursor;
    final color = now ? roles.onAccent : roles.onHeader;
    return Semantics(
      label:
          'Set ${i + 1} of ${widget.targets.length}, '
          'planned ${targetsText([target])}'
          '${done
              ? ', done'
              : now
              ? ', current'
              : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: now
              ? roles.accent
              : done
              ? roles.onHeader.withValues(alpha: .12)
              : null,
          border: now || done
              ? null
              : Border.all(color: roles.onHeader.withValues(alpha: .45)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 4,
                children: [
                  Text(
                    done
                        ? 'Set ${i + 1}'
                        : 'Set ${i + 1} · ${loadText(target)}',
                    style: text.labelMedium!.copyWith(color: color),
                  ),
                  if (done) Icon(Icons.check, size: 16, color: color),
                ],
              ),
              Text(
                '${target['reps']}',
                style: text.headlineMedium!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
