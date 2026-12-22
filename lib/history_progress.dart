import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'history.dart';
import 'interpretation.dart';
import 'journal_components.dart';
import 'journal_store.dart';
import 'journal_theme.dart';
import 'progress.dart';
import 'session_records.dart';

String _amount(num value) => nice((value * 100).round() / 100);
String _kg(num value) => '${_amount(value)} kg';
double _reading(Json r) => kilograms(r['weight'], r['unit']);

/// Body weight, then lifting results by exercise and setup. Everything is one
/// flat list, so long groups only build the rows in view.
class HistoryProgress extends StatefulWidget {
  const HistoryProgress({
    super.key,
    required this.store,
    required this.records,
    required this.onToday,
  });
  final JournalStore store;
  final VoidCallback onToday;
  final List<SessionRecord> records;

  @override
  State<HistoryProgress> createState() => _HistoryProgressState();
}

class _HistoryProgressState extends State<HistoryProgress> {
  final expanded = <String>{};
  late List<Json> readings;
  late List<({String key, List<Json> results})> lifts;

  @override
  void initState() {
    super.initState();
    compare();
  }

  // Comparing every setup is slow, so expanding a group doesn't repeat it.
  @override
  void didUpdateWidget(HistoryProgress old) {
    super.didUpdateWidget(old);
    if (!identical(old.records, widget.records)) compare();
  }

  void compare() {
    final records = [for (final r in widget.records) r.data];
    readings = [
      for (final r in records)
        if (r['kind'] == 'weight' && r['date'] is Timestamp) r,
    ];
    lifts = liftingProgress(records);
  }

  void toggle(String key) => setState(
    () => expanded.contains(key) ? expanded.remove(key) : expanded.add(key),
  );

  void open(String id) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SessionDetail(store: widget.store, id: id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty && lifts.isEmpty) {
      return RecordsNotice(
        JournalStatus.empty,
        progress: true,
        onPressed: widget.onToday,
      );
    }
    return ListView(
      key: const PageStorageKey('progress'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        const JournalHeading('Body weight'),
        ...weight(context),
        const JournalHeading('Lifting progress'),
        if (lifts.isEmpty)
          const JournalNotice(
            JournalStatus.empty,
            'Log dated sets with a weight, reps and station to compare them.',
          ),
        for (final lift in lifts) ...group(context, lift.key, lift.results),
      ],
    );
  }

  List<Widget> weight(BuildContext context) {
    if (readings.isEmpty) {
      return const [
        JournalNotice(
          JournalStatus.empty,
          'Import dated weigh-ins to see a trend.',
        ),
      ];
    }
    final latest = readings.first;
    return [
      JournalMetric(_amount(_reading(latest)), 'kg'),
      const SizedBox(height: 8),
      Text('Latest · ${shortDay(context, latest['date'])}'),
      if (readings.length > 1) WeightTrend(readings),
      const SizedBox(height: 16),
      JournalEntry(
        readings.length == 1 ? '1 weigh-in' : '${readings.length} weigh-ins',
        detail: 'Original values and units',
        expanded: expanded.contains('weight'),
        onPressed: () => toggle('weight'),
      ),
      if (expanded.contains('weight'))
        for (final r in readings)
          JournalEntry(
            '${r['weight']} ${r['unit']}',
            detail: [
              shortDay(context, r['date']),
              if (r['unit'] != 'kg') _kg(_reading(r)),
            ].join(' · '),
            inset: true,
            onPressed: () => open(r['id']),
          ),
    ];
  }

  List<Widget> group(BuildContext context, String key, List<Json> results) {
    final latest = results.first;
    final change = changeSummary(results);
    final isOpen = expanded.contains(key);
    return [
      JournalEntry(
        latest['exercise'],
        detail: [
          latest['station'],
          latest['attachment'],
        ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
        badge: change,
        badgeLabel: 'Latest change: $change',
        expanded: isOpen,
        onPressed: () => toggle(key),
      ),
      if (isOpen)
        for (final (index, r) in results.indexed)
          JournalEntry(
            targetsText(r['sets']),
            detail: [
              shortDay(context, r['date']),
              r['context'] as String,
              if (index + 1 < results.length &&
                  r['needsReview'] != true &&
                  results[index + 1]['needsReview'] != true)
                ...repChanges(r['sets'], results[index + 1]['sets']),
            ].where((s) => s.isNotEmpty).join('\n'),
            inset: true,
            onPressed: () => open(r['session']),
          ),
    ];
  }
}

/// How dated weigh-ins changed, in one unit. Screen readers get the chart as
/// a sentence.
class WeightTrend extends StatelessWidget {
  const WeightTrend(this.readings, {super.key});

  /// Newest first, with at least two.
  final List<Json> readings;

  @override
  Widget build(BuildContext context) {
    final values = readings.map(_reading).toList();
    final change = values.first - values.last;
    final caption = [
      change.abs() < .005
          ? 'No change'
          : '${change > 0 ? 'Up' : 'Down'} ${_kg(change.abs())}',
      'since ${shortDay(context, readings.last['date'])}',
    ].join(' ');
    final start = (readings.last['date'] as Timestamp).toDate();
    final end = (readings.first['date'] as Timestamp).toDate();
    final dates = MaterialLocalizations.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(10) > 13;
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      image: true,
      label:
          'Body weight trend. Latest ${_kg(values.first)}. '
          'Range ${_kg(values.reduce(min))} to ${_kg(values.reduce(max))}. '
          '$caption.',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(caption),
            const SizedBox(height: 12),
            SizedBox(
              height: 140 + scaler.scale(40),
              child: CustomPaint(
                painter: _WeightChart(
                  readings: readings,
                  ticks: axisTicks(
                    values.reduce(min),
                    values.reduce(max),
                    large ? 2 : 4,
                  ),
                  dateLabel: start.year == end.year
                      ? dates.formatShortMonthDay
                      : dates.formatShortDate,
                  line: theme.colorScheme.primary,
                  grid: JournalRoles.of(context).divider.withValues(alpha: .4),
                  text: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  scaler: scaler,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeightChart extends CustomPainter {
  _WeightChart({
    required this.readings,
    required this.ticks,
    required this.dateLabel,
    required this.line,
    required this.grid,
    required this.text,
    required this.scaler,
  });
  final List<Json> readings;
  final List<double> ticks;
  final String Function(DateTime) dateLabel;
  final Color line, grid;
  final TextStyle text;
  final TextScaler scaler;

  TextPainter label(String value, [double maxWidth = double.infinity]) =>
      TextPainter(
        text: TextSpan(text: value, style: text),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: maxWidth);

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final tick in ticks) label(_kg(tick))];
    final left = values.map((v) => v.width).reduce(max) + 8;
    final width = size.width - left;
    final times = [
      for (final r in readings) (r['date'] as Timestamp).millisecondsSinceEpoch,
    ];
    final start = times.last, duration = times.first - times.last;
    String day(int time) =>
        dateLabel(DateTime.fromMillisecondsSinceEpoch(time));
    // Long dates wrap, so the two ends never meet.
    final firstDay = day(start), lastDay = day(times.first);
    final first = label(firstDay, width / 2 - 8);
    final last = label(lastDay, width / 2 - 8);
    final plot = Rect.fromLTRB(
      left,
      values.first.height / 2,
      size.width,
      size.height - max(first.height, last.height) - 8,
    );
    double y(double value) =>
        plot.bottom -
        plot.height * (value - ticks.first) / (ticks.last - ticks.first);
    for (final (i, tick) in ticks.indexed) {
      canvas.drawLine(
        Offset(plot.left, y(tick)),
        Offset(plot.right, y(tick)),
        Paint()..color = grid,
      );
      values[i].paint(canvas, Offset(0, y(tick) - values[i].height / 2));
    }

    final below = plot.bottom + 8;
    if (firstDay == lastDay) {
      first.paint(canvas, Offset(plot.center.dx - first.width / 2, below));
    } else {
      first.paint(canvas, Offset(plot.left, below));
      last.paint(canvas, Offset(plot.right - last.width, below));
      final middleDay = day(start + duration ~/ 2);
      final middle = label(middleDay);
      final x = plot.center.dx - middle.width / 2;
      if (middleDay != firstDay &&
          middleDay != lastDay &&
          x > plot.left + first.width + 16 &&
          x + middle.width < plot.right - last.width - 16) {
        middle.paint(canvas, Offset(x, below));
      }
      middle.dispose();
    }

    // Keep the end markers inside the plot.
    final span = plot.deflate(4);
    final points = [
      for (final (i, r) in readings.indexed)
        Offset(
          duration == 0
              ? span.center.dx
              : span.left + span.width * (times[i] - start) / duration,
          y(_reading(r)),
        ),
    ];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = line
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    // Markers on a dense chart would hide the line. Always mark the latest.
    for (final point in points.take(points.length > 31 ? 1 : points.length)) {
      canvas.drawCircle(point, 3, Paint()..color = line);
    }
    for (final painter in [...values, first, last]) {
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_WeightChart old) =>
      old.readings != readings ||
      old.line != line ||
      old.grid != grid ||
      old.text != text ||
      old.scaler != scaler;
}
