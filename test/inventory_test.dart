import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rows of the table under [heading] in the surface inventory.
List<List<String>> table(String heading) {
  final section = File('docs/design/journal-ui/inventory.md')
      .readAsStringSync()
      .split('\n## ')
      .singleWhere((s) => s.startsWith('$heading\n'));
  return [
    for (final line in section.split('\n').where((l) => l.startsWith('| ')))
      line.substring(2, line.length - 2).split(' | '),
  ].skip(2).toList();
}

/// Why a reference such as `history-*-empty`, `screens/launch-*-2026-12-22` or
/// `history_test: a missing record says so` points at nothing, or null when it
/// exists.
String? broken(String reference) {
  final test = RegExp(r'^([\w/]+_test): (.+)$').firstMatch(reference);
  if (test == null) {
    for (final mode in ['light', 'dark']) {
      final name = reference.replaceFirst('*', mode);
      final folder = name.startsWith('screens/')
          ? 'docs/design/journal-ui'
          : 'test/goldens/journal';
      if (!File('$folder/$name.png').existsSync()) return 'no picture $name';
    }
    return reference.contains('*') ? null : 'no light and dark pair';
  }
  // A widget test and an integration test can share a file name.
  final files = [
    for (final folder in ['test', 'integration_test'])
      File('$folder/${test[1]}.dart'),
  ].where((file) => file.existsSync());
  if (files.isEmpty) return 'no file ${test[1]}';
  // Long names are split over two literals.
  final source = files
      .map((file) => file.readAsStringSync())
      .join('\n')
      .replaceAll(RegExp(r"'\s*'"), '');
  final name = test[2]!.replaceAll("'", r"\'");
  return source.contains("'$name'") || source.contains('"${test[2]}"')
      ? null
      : 'no test "${test[2]}" in ${test[1]}';
}

Iterable<String> references(String cell) =>
    RegExp('`([^`]+)`').allMatches(cell).map((match) => match[1]!);

void main() {
  test('every surface has evidence in both themes, or shows nothing', () {
    final rows = table('Surfaces');
    expect(rows, isNotEmpty);
    for (final row in rows) {
      expect(row, hasLength(8), reason: row.first);
      expect(row.last, isNot(anyOf('', '—')), reason: row.first);
      for (final reference in references(row.last)) {
        expect(broken(reference), isNull, reason: '${row.first}: $reference');
      }
    }
    expect(
      [
        for (final row in rows)
          if (!references(row.last).any((r) => r.contains('*'))) row.first,
      ],
      [
        'RestartActivity → launcher',
        'Android instrumentation → BootstrapActivity, EmptyActivity, '
            'EmptyFloatingActivity',
      ],
    );
  });

  test('every feedback state has evidence that exists', () {
    final rows = table('Feedback states');
    expect(rows, isNotEmpty);
    for (final row in rows) {
      expect(references(row.last), isNotEmpty, reason: row.first);
      for (final reference in references(row.last)) {
        expect(broken(reference), isNull, reason: '${row.first}: $reference');
      }
    }
  });

  test('every fix from the TalkBack walkthrough has a test that exists', () {
    final rows = table('TalkBack walkthrough');
    expect(rows, isNotEmpty);
    for (final row in rows.where((row) => row.last != 'Nothing to fix')) {
      expect(references(row.last), isNotEmpty, reason: row.first);
      for (final reference in references(row.last)) {
        expect(broken(reference), isNull, reason: '${row.first}: $reference');
      }
    }
  });
}
