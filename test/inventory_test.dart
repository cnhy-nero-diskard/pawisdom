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

/// Why a reference such as `history-*-empty` or `history_test: a missing
/// record says so` points at nothing, or null when it exists.
String? broken(String reference) {
  final test = RegExp(r'^([\w/]+_test): (.+)$').firstMatch(reference);
  if (test == null) {
    for (final mode in ['light', 'dark']) {
      final name = reference.replaceFirst('*', mode);
      if (!File('test/goldens/journal/$name.png').existsSync()) {
        return 'no golden $name';
      }
    }
    return reference.contains('*') ? null : 'no light and dark pair';
  }
  final file = ['test', 'integration_test']
      .map((folder) => File('$folder/${test[1]}.dart'))
      .where((file) => file.existsSync())
      .firstOrNull;
  if (file == null) return 'no file ${test[1]}';
  // Long names are split over two literals.
  final source = file.readAsStringSync().replaceAll(RegExp(r"'\s*'"), '');
  final name = test[2]!.replaceAll("'", r"\'");
  return source.contains("'$name'") || source.contains('"${test[2]}"')
      ? null
      : 'no test "${test[2]}" in ${test[1]}';
}

Iterable<String> references(String cell) =>
    RegExp('`([^`]+)`').allMatches(cell).map((match) => match[1]!);

void main() {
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
