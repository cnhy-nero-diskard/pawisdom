import 'package:cloud_firestore/cloud_firestore.dart';

import 'guidance.dart';
import 'interpretation.dart';

double kilograms(num load, String unit) =>
    unit == 'lb' ? load * 0.45359237 : load.toDouble();
String nice(num value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

/// Runs of successive sets that share a load.
List<(String load, List<T> sets)> loadRuns<T>(
  Iterable<T> sets,
  String Function(T) load,
) {
  final runs = <(String, List<T>)>[];
  for (final set in sets) {
    if (runs.isEmpty || runs.last.$1 != load(set)) runs.add((load(set), []));
    runs.last.$2.add(set);
  }
  return runs;
}

String loadText(dynamic s) => "${nice(s['weight'])} ${s['unit']}";

/// Writes a shared load once, as in `10 kg × 12, 12, 10`.
String targetsText(List sets) => loadRuns(sets, loadText)
    .map((r) => "${r.$1} × ${r.$2.map((s) => s['reps']).join(', ')}")
    .join('  ·  ');

/// Matches `Cable tower B` to `Tower B`.
String stationKey(dynamic station) =>
    normalized(station).replaceFirst(RegExp(r'^cable (?=tower )'), '');

/// Comparable results, one per workout, for each exercise and setup in
/// [records], which run from newest to oldest.
List<({String key, List<Json> results})> liftingProgress(List<Json> records) {
  final setups = <String, Json>{};
  for (final doc in records) {
    for (final entry in readAnnotations(doc['annotations']).values) {
      final a = entry['annotation'];
      final setup = {
        for (final key in ['exercise', 'station', 'attachment'])
          key: a[key]['value'],
      };
      if (normalized(setup['exercise']).isEmpty) continue;
      setups.putIfAbsent(
        [
          normalized(setup['exercise']),
          stationKey(setup['station']),
          normalized(setup['attachment']),
        ].join('|'),
        () => setup,
      );
    }
  }
  return [
    for (final MapEntry(:key, value: setup) in setups.entries)
      if (comparableResults(records, setup) case final results
          when results.isNotEmpty)
        (key: key, results: results),
  ];
}

List<Json> comparableResults(List<Json> records, Json item) {
  if (normalized(item['station']).isEmpty) return [];
  final sessions = <String, Json>{};
  for (final doc in records) {
    if (doc['date'] is! Timestamp || doc['removed'] == true) continue;
    final annotations = readAnnotations(doc['annotations']);
    final session = doc['id'] as String;
    var needsReview = false;
    for (final line in doc['lines'] as List? ?? []) {
      final lineId = line['id'] as String;
      final entry = annotations[lineId];
      if (entry == null) continue;
      final a = entry['annotation'] as Json;
      if (!same(a['exercise']['value'], item['exercise']) ||
          stationKey(a['station']['value']) != stationKey(item['station']) ||
          !same(a['attachment']['value'], item['attachment'])) {
        continue;
      }
      if (a['exercise']['origin'] == 'inferred' ||
          ![
            'explicit',
            'session',
            'selected',
            'confirmed',
          ].contains(a['station']['origin']) ||
          a['attachment']['origin'] == 'inferred' ||
          (a['review'] as List).isNotEmpty) {
        needsReview = true;
        continue;
      }
      final sets = <Json>[];
      for (final s in a['sets']) {
        if (s['weight']['value'] is! num ||
            s['reps']['value'] is! int ||
            !['kg', 'lb'].contains(s['unit']['value']) ||
            [
              'weight',
              'unit',
              'reps',
            ].any((f) => s[f]['origin'] == 'inferred')) {
          break;
        }
        sets.add({
          'weight': s['weight']['value'],
          'unit': s['unit']['value'],
          'reps': s['reps']['value'],
        });
      }
      if (sets.isEmpty || sets.length != a['sets'].length) {
        needsReview = true;
        continue;
      }
      final obs = (doc['observations'] as List? ?? []).where(
        (o) =>
            o['lineId'] == null || o['lineId'] == '' || o['lineId'] == lineId,
      );
      final recovery = records
          .where((d) => d['kind'] == 'recovery' && d['parent'] == doc['id'])
          .map((d) => d['original']);
      final result = sessions.putIfAbsent(
        session,
        () => {
          'session': session,
          'date': doc['date'],
          'sets': <Json>[],
          'context': <String>{},
          'exercise': a['exercise']['value'],
          'station': a['station']['value'],
          'attachment': a['attachment']['value'],
        },
      );
      (result['sets'] as List<Json>).addAll(sets);
      (result['context'] as Set<String>).addAll(
        [
          a['comment'],
          a['context']?['effort'],
          for (final o in obs) ...[o['effort'], o['note']],
          ...recovery,
        ].whereType<String>().where((v) => v.isNotEmpty),
      );
    }
    if (needsReview) {
      final result = sessions[session];
      if (result != null) result['needsReview'] = true;
    }
  }
  final rows = <Json>[
    for (final result in sessions.values)
      {...result, 'context': (result['context'] as Set<String>).join(' · ')},
  ];
  rows.sort((a, b) => (b['date'] as Timestamp).compareTo(a['date']));
  return rows;
}

Json progression(List<Json> history, Json? station) {
  if (history.isEmpty) {
    return {
      'targets': <Json>[],
      'reason': 'No dated, resolved sets for this setup.',
    };
  }
  final last = history.first;
  final past = List<Json>.from(last['sets']);
  final targets = [for (final s in past) Map<String, dynamic>.from(s)];
  final context = normalized(last['context']);
  final room = RegExp(r'\b(easy|comfortable|room left|reps? in reserve)\b')
      .hasMatch(context);
  final caution = RegExp(
    r'\b(hard|pain\w*|sore\w*|ache\w*|failed|not easy|no room)\b',
  ).hasMatch(context);
  if (!room || caution) {
    return {
      'targets': targets,
      'reason': caution
          ? 'Repeat the last sets given the recorded effort or recovery.'
          : 'Repeat the last sets until effort supports an increase.',
    };
  }
  final step = station?['increment'];
  final loadReady =
      step is num &&
      step > 0 &&
      history.length >= 2 &&
      past.every((s) => s['reps'] >= 12) &&
      (history[1]['sets'] as List).every((s) => s['reps'] >= 12);
  if (loadReady) {
    final s = targets.first;
    final incrementKg = kilograms(step, station!['unit']);
    s['weight'] =
        s['weight'] +
        (s['unit'] == 'lb' ? incrementKg / 0.45359237 : incrementKg);
    return {
      'targets': targets,
      'increase': true,
      'reason': 'The last two sessions reached 12 reps per set and the latest felt manageable. Try one machine increment on set 1.',
    };
  }
  targets.last['reps'] += 1;
  return {
    'targets': targets,
    'increase': true,
    'reason': 'The last comparable session had room left. Try one more rep on the final set.',
  };
}

List<Json>? easeRemaining(List<Json> targets, int index) {
  if (index < 0 || index >= targets.length || targets[index]['reps'] <= 1) {
    return null;
  }
  return [
    for (final (i, s) in targets.indexed)
      if (i == index) {...s, 'reps': s['reps'] - 1} else {...s},
  ];
}

/// Rep differences between sets that share a load, by position in [current].
List<(int set, int delta)> _repDeltas(List current, List earlier) {
  final oldByLoad = <int, List<int>>{};
  for (final s in earlier) {
    oldByLoad.putIfAbsent(_loadKey(s), () => []).add(s['reps']);
  }
  return [
    for (final (i, s) in current.indexed)
      if (oldByLoad[_loadKey(s)] case final baseline? when baseline.isNotEmpty)
        (i, (s['reps'] as int) - baseline.removeAt(0)),
  ];
}

int _loadKey(dynamic set) =>
    (kilograms(set['weight'], set['unit']) * 1000).round();

String _repText(int delta) =>
    "${delta > 0 ? '+' : ''}$delta ${delta.abs() == 1 ? 'rep' : 'reps'}";

List<String> repChanges(List current, List earlier) => [
  for (final (i, delta) in _repDeltas(current, earlier))
    if (delta != 0)
      "Set ${i + 1} · ${_repText(delta)} at ${loadText(current[i])}",
];

/// How the newest of [results] differs from the one before it, or null when
/// there is nothing to compare.
String? changeSummary(List<Json> results) {
  if (results.length < 2 ||
      results.take(2).any((result) => result['needsReview'] == true)) {
    return null;
  }
  final current = results[0]['sets'] as List,
      earlier = results[1]['sets'] as List;
  final matches = _repDeltas(current, earlier);
  final deltas = [
    for (final (_, delta) in matches)
      if (delta != 0) delta,
  ];
  final repChange = deltas.isEmpty
      ? null
      : deltas.every((d) => d.sign == deltas.first.sign)
      ? _repText(deltas.reduce((a, b) => a + b))
      : 'Mixed reps';
  final added = current.length - matches.length;
  final dropped = earlier.length - matches.length;
  if (added > 0 && dropped == 0) {
    return ['+$added ${added == 1 ? 'set' : 'sets'}', ?repChange].join(', ');
  }
  if (dropped > 0 && added == 0) {
    return [
      '-$dropped ${dropped == 1 ? 'set' : 'sets'}',
      ?repChange,
    ].join(', ');
  }
  if (repChange != null) return repChange;
  return added == 0 && dropped == 0 ? 'Same reps' : 'New load';
}

/// Round values that enclose [low] to [high] in at most [steps] even steps.
List<double> axisTicks(double low, double high, int steps) {
  for (var scale = 0.1; ; scale *= 10) {
    for (final step in [scale, scale * 2, scale * 5]) {
      var from = (low / step).floor(), to = (high / step).ceil();
      if (from == to) {
        from--;
        to++;
      }
      if (to - from <= steps) {
        return [for (var i = from; i <= to; i++) i * step];
      }
    }
  }
}
