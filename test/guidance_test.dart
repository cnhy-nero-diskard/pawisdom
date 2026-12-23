import 'package:pawisdom/guidance.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:flutter_test/flutter_test.dart' hide same;
import 'package:flutter_test/flutter_test.dart' as matchers show same;

void main() {
  test('selects independent equipment variants and suggests unfinished same-station work', () {
    final gym = <Json>[
      {
        'name': 'Tower A',
        'aliases': ['Left'],
        'moves': [
          {'exercise': 'Curl', 'movement': 'flexion'},
        ],
        'attachments': ['Wrist handles'],
      },
      {
        'name': 'Tower B',
        'aliases': ['Right'],
        'moves': [
          {'exercise': 'Curl', 'movement': 'flexion'},
        ],
        'attachments': ['Rope'],
      },
      {
        'name': 'Leg station',
        'aliases': [],
        'moves': [
          {'exercise': 'Leg curls', 'movement': 'knee flexion'},
          {'exercise': 'Leg extensions', 'movement': 'knee extension'},
        ],
        'attachments': [],
      },
    ];
    var n = 0;
    final items = routineRows(
      'Curl @ Left / Wrist handles\nLeg curls\nLeg extensions\nCurl @ Right / Rope',
      gym,
      () => 'i${n++}',
    );
    expect(items.first['station'], 'Tower A');
    expect(items.last['attachment'], 'Rope');
    final annotations = annotateLines(
      [
        {'id': 'l', 'revision': 1, 'text': 'Leg extensions 20kg 8rps'},
      ],
      defaultRules,
      {},
    );
    attachChosenSetup(annotations, items[2]);
    final left = remainingItems(items, annotations);
    expect(left.map((r) => r['exercise']), ['Curl', 'Leg curls', 'Curl']);
    expect(suggestNext(left, 'Leg station', [])!['exercise'], 'Leg curls');
    final variants = routineRows('Curl @ Right / Rope', gym, () => 'v');
    expect(variants.single['station'], 'Tower B');
    expect(suggestNext(left, 'Leg station', ['Leg station']), items.first);
  });

  group('a routine read again', () {
    final gym = <Json>[
      {
        'name': 'Tower B',
        'aliases': <String>[],
        'moves': [
          {'exercise': 'Face pull', 'movement': 'pull'},
        ],
        'attachments': <String>[],
      },
    ];
    var ids = 0;
    String newId() => 'new${ids++}';
    Json item(String exercise, [String station = '', String attachment = '']) =>
        {
          'id': newId(),
          'exercise': exercise,
          'station': station,
          'attachment': attachment,
          'movement': '',
        };
    List<String> shown(List<RoutineLine> lines) => [
      for (final line in lines)
        [
          line.row['exercise'],
          line.row['station'],
          line.row['attachment'],
        ].where((v) => v != '').join(' | '),
    ];
    List<String> after(String saved, List<Json> items, String text) => shown(
      readRoutine(text, savedRoutine(saved, items, gym, newId), gym, newId),
    );

    test('keeps the rows of unchanged lines', () {
      final items = [
        item('Single-arm cable raise', 'Tower A', 'Wrist handles'),
        item('Pushdown', 'Tower A', 'Rope'),
      ];
      const text = 'Cable raise\nPushdown';
      final saved = savedRoutine(text, items, gym, newId);
      expect(readRoutine(text, saved, gym, newId), saved);
      final more = readRoutine('$text\nFace pull', saved, gym, newId);
      expect(more[0].row, matchers.same(items[0]));
      expect(more[1].row, matchers.same(items[1]));
      expect(more[2].row['station'], 'Tower B');
      expect(more[2].row['movement'], 'pull');
    });

    test('tells equal lines apart', () {
      final items = [
        item('Curl', 'Tower A'),
        item('Row'),
        item('Curl', 'Tower C'),
        item('Press'),
      ];
      const text = 'Curl\nRow\nCurl\nPress';
      expect(after(text, items, 'Row\nCurl\nPress'), [
        'Row',
        'Curl | Tower C',
        'Press',
      ]);
      expect(after(text, items, 'Row\nCurl\nPress\nDip'), [
        'Row',
        'Curl | Tower C',
        'Press',
        'Dip',
      ]);
      expect(after(text, items, 'Curl\nRow\nPress'), [
        'Curl | Tower A',
        'Row',
        'Press',
      ]);
      expect(after(text, items, '$text\nCurl').last, 'Curl');
    });

    test('follows lines that moved or were renumbered', () {
      final items = [item('Curl', 'A'), item('Row', 'B'), item('Press', 'C')];
      expect(after('Curl\nRow\nPress', items, '1. Press\n2) Curl\n\n- Row'), [
        'Press | C',
        'Curl | A',
        'Row | B',
      ]);
    });

    test('reads only a changed line from its text', () {
      final items = [item('Curl', 'A', 'Rope'), item('Row', 'B')];
      expect(after('Curl\nRow', items, 'Curl @ C\nRow'), [
        'Curl | C',
        'Row | B',
      ]);
    });

    test('takes the bullet or number off a line only once', () {
      for (final (text, name) in [
        ('--', '-'),
        ('- -', '-'),
        ('**', '*'),
        ('1. 2.', '2.'),
        ('- 2.5 mile run', '2.5 mile run'),
        ('1) 1.5 mile run', '1.5 mile run'),
      ]) {
        expect(after('Row', [item('Row', 'A')], 'Row\n$text'), [
          'Row | A',
          name,
        ], reason: text);
        expect(
          shown(savedRoutine('Row\n$text', [item('Row', 'A')], gym, newId)),
          ['Row | A', name],
          reason: text,
        );
      }
    });

    test('repairs a saved routine that disagrees with its text', () {
      List<String> opened(String text, List<Json> items) =>
          shown(savedRoutine(text, items, gym, newId));
      expect(
        opened('Cable row\nFace pull', [item('Cable row', 'A', 'V-bar')]),
        ['Cable row | A | V-bar', 'Face pull | Tower B'],
      );
      expect(opened('Cable row', [item('Squat'), item('cable row', 'A')]), [
        'cable row | A',
      ]);
    });

    test('writes the text of a routine that has none', () {
      final items = [
        item('Cable row', 'Tower B', 'Rope'),
        item('Curl', '', 'Rope'),
        item('Pushdown', 'Tower B'),
        item('Plank'),
      ];
      final text = routineText(items);
      expect(
        text,
        'Cable row @ Tower B / Rope\nCurl @ / Rope\nPushdown @ Tower B\nPlank',
      );
      final read = shown([
        for (final row in routineRows(text, gym, newId)) (text: '', row: row),
      ]);
      expect(read, shown(savedRoutine(text, items, gym, newId)));
    });
  });
}
