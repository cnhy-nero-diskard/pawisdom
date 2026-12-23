import 'dart:math' as math;

import 'interpretation.dart';

String normalized(dynamic value) =>
    (value ?? '').toString().trim().toLowerCase();
bool same(dynamic a, dynamic b) => normalized(a) == normalized(b);

/// The lines of a pasted routine, without bullets and numbers.
List<String> routineLines(String source) => [
  for (final raw in source.split('\n'))
    if (raw.replaceFirst(RegExp(r'^\s*(?:[-*•]|\d+[.)])\s*'), '').trim()
        case final line when line.isNotEmpty)
      line,
];

List<Json> routineRows(
  String source,
  List<Json> gym,
  String Function() newId,
) => [for (final line in routineLines(source)) _routineRow(line, gym, newId)];

/// Reads one of [routineLines], which no longer has its bullet or number.
Json _routineRow(String line, List<Json> gym, String Function() newId) {
  final parts = line.split('@');
  final name = parts.first.trim();
  final setup = parts
      .skip(1)
      .join('@')
      .split('/')
      .map((s) => s.trim())
      .toList();
  final matches = gym
      .where(
        (s) => setup.first.isNotEmpty
            ? [s['name'], ...s['aliases']].any((v) => same(v, setup.first))
            : (s['moves'] as List).any((m) => same(m['exercise'], name)),
      )
      .toList();
  final station = matches.length == 1 ? matches.single : null;
  return {
    'id': newId(),
    'exercise': name,
    'station': station?['name'] ?? setup.first,
    'attachment': setup.length > 1 ? setup[1] : '',
    'movement': station == null
        ? ''
        : (station['moves'] as List)
                  .where((m) => same(m['exercise'], name))
                  .firstOrNull?['movement'] ??
              '',
  };
}

/// An exercise of a routine and the line it was read from.
typedef RoutineLine = ({String text, Json row});

/// Reads a routine again after its text changed. The rows [before] whose line
/// is unchanged are kept, with whatever the user set in them.
List<RoutineLine> readRoutine(
  String source,
  List<RoutineLine> before,
  List<Json> gym,
  String Function() newId,
) {
  final lines = routineLines(source);
  // The most lines from i and j on that are in both, in the same order. With
  // equal lines, this tells which of them was removed.
  final common = [
    for (var i = 0; i <= before.length; i++) List.filled(lines.length + 1, 0),
  ];
  for (var i = before.length - 1; i >= 0; i--) {
    for (var j = lines.length - 1; j >= 0; j--) {
      common[i][j] = before[i].text == lines[j]
          ? common[i + 1][j + 1] + 1
          : math.max(common[i + 1][j], common[i][j + 1]);
    }
  }
  final kept = <int, Json>{};
  final left = <RoutineLine>[];
  var j = 0;
  for (final (i, old) in before.indexed) {
    while (j < lines.length &&
        old.text != lines[j] &&
        common[i][j + 1] >= common[i + 1][j]) {
      j++;
    }
    if (j < lines.length && old.text == lines[j]) {
      kept[j++] = old.row;
    } else {
      left.add(old);
    }
  }
  Json read(int index) {
    if (kept[index] case final row?) return row;
    final moved = left.indexWhere((old) => old.text == lines[index]);
    return moved < 0
        ? _routineRow(lines[index], gym, newId)
        : left.removeAt(moved).row;
  }

  return [
    for (final (index, text) in lines.indexed) (text: text, row: read(index)),
  ];
}

/// A routine's text, for one that was saved without any.
String routineText(List<Json> items) => [
  for (final item in items)
    [
      item['exercise'],
      if (normalized(item['station']).isNotEmpty ||
          normalized(item['attachment']).isNotEmpty)
        '@ ${item['station'] ?? ''}'.trim(),
      if (normalized(item['attachment']).isNotEmpty) '/ ${item['attachment']}',
    ].join(' '),
].join('\n');

/// Pairs the [items] of a saved routine with the lines of its text.
List<RoutineLine> savedRoutine(
  String source,
  List<Json> items,
  List<Json> gym,
  String Function() newId,
) {
  final lines = routineLines(source);
  if (lines.length == items.length) {
    return [for (final (i, text) in lines.indexed) (text: text, row: items[i])];
  }
  // Saved after its text changed without a review: the text is newer.
  String take(Json item) {
    final named = lines.indexWhere(
      (line) => same(line.split('@').first, item['exercise']),
    );
    return named < 0 ? '' : lines.removeAt(named);
  }

  return readRoutine(
    source,
    [for (final item in items) (text: take(item), row: item)],
    gym,
    newId,
  );
}

List<Json> remainingItems(List<Json> items, Map<String, Json> annotations) {
  final performed = annotations.entries
      .where((e) => (e.value['annotation']['sets'] as List).isNotEmpty)
      .toList();
  final left = <Json>[];
  for (final item in items) {
    final match = performed.indexWhere((e) {
      final a = e.value['annotation'];
      return same(a['exercise']['value'], item['exercise']) &&
          (normalized(item['station']).isEmpty ||
              same(a['station']['value'], item['station'])) &&
          (normalized(item['attachment']).isEmpty ||
              same(a['attachment']['value'], item['attachment']));
    });
    if (match < 0) {
      left.add(item);
    } else {
      performed.removeAt(match);
    }
  }
  return left;
}

Json? suggestNext(List<Json> left, String station, List busy) {
  final open = left.where((r) => !busy.contains(r['station']));
  return open.where((i) => same(i['station'], station)).firstOrNull ??
      open.firstOrNull;
}

void attachChosenSetup(Map<String, Json> annotations, Json? item) {
  if (item == null) return;
  for (final entry in annotations.values) {
    final a = entry['annotation'];
    if (entry['state'] == 'reviewed' ||
        !same(a['exercise']['value'], item['exercise'])) {
      continue;
    }
    for (final field in ['station', 'attachment']) {
      if (a[field]['value'] == null && normalized(item[field]).isNotEmpty) {
        a[field] = Fact(
          item[field],
          'selected',
          'Selected routine setup',
        ).toJson();
      }
    }
  }
}

List<Json> swapOptions(Json item, List<Json> gym, List<String> busy) {
  final options = <Json>[];
  for (final s in gym) {
    if (busy.contains(s['name']) || same(s['name'], item['station'])) continue;
    for (final move in s['moves']) {
      if (normalized(item['movement']).isNotEmpty &&
          normalized(move['movement']).isNotEmpty &&
          !same(item['movement'], move['movement'])) {
        continue;
      }
      options.add({
        'id': '${s['id']}/${options.length}',
        'exercise': move['exercise'],
        'station': s['name'],
        'movement': move['movement'],
      });
    }
  }
  return options;
}

Json? applySwap(
  Json item,
  String? selected,
  List<Json> available,
  List<String> busy,
) {
  final allowed = available
      .where((s) => s['id'] == selected && !busy.contains(s['station']))
      .firstOrNull;
  if (allowed == null) return null;
  return {
    'id': item['id'],
    'exercise': allowed['exercise'],
    'station': allowed['station'],
    'movement': allowed['movement'],
    'attachment': '',
    'replaces': item['exercise'],
  };
}
