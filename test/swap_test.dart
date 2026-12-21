import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawisdom/journal_theme.dart';
import 'package:pawisdom/swap.dart';
import 'package:pawisdom/assist.dart';
import 'package:pawisdom/decisions.dart';
import 'package:pawisdom/guidance.dart';
import 'package:pawisdom/interpretation.dart';
import 'package:pawisdom/model.dart';

void main() {
  test('swaps one intended movement and records the performed setup', () {
    final item = {
      'id': 'r1',
      'exercise': 'Cable row',
      'movement': 'pull',
      'station': 'A',
    };
    final gym = <Json>[
      for (final name in ['A', 'B', 'C'])
        {
          'id': name,
          'name': name,
          'moves': [
            {'exercise': 'Seated row', 'movement': 'pull'},
            {'exercise': 'Press', 'movement': 'push'},
          ],
        },
    ];
    final options = swapOptions(item, gym, ['A', 'B']);
    expect(options.single['station'], 'C');
    expect(applySwap(item, 'unknown', options, []), isNull);
    expect(applySwap(item, options.single['id'], options, ['C']), isNull);
    final chosen = applySwap(item, options.single['id'], options, ['A', 'B'])!;
    expect(chosen['id'], 'r1');
    final log = annotateLines(
      [
        {'id': 'l', 'revision': 1, 'text': 'Seated row 15kg 12rps'},
      ],
      defaultRules,
      {},
    );
    attachChosenSetup(log, chosen);
    expect(remainingItems([chosen], log), isEmpty);
    expect(log['l']!['annotation']['station']['value'], 'C');
  });

  group('model-assisted substitutes', () {
    final item = {
      'id': 'r1',
      'exercise': 'Cable row',
      'movement': 'pull',
      'station': 'A',
    };
    final options = <Json>[
      {
        'id': 'B/0',
        'exercise': 'Seated row',
        'station': 'B',
        'movement': 'pull',
      },
      {
        'id': 'C/1',
        'exercise': 'Lat pulldown',
        'station': 'C',
        'movement': 'pull',
      },
    ];
    Decision answer(double fits, String id) => Decision({
      'fits': YesNoAnswer(fits),
      'replacement': ChoiceAnswer(id, 0.8),
    }, 'jev-1.14.0');

    testWidgets(
      'busy station, failed suggestion, retry and no suitable substitute',
      (t) async {
        final gym = <Json>[
          {
            'id': 'B',
            'name': 'Tower B',
            'moves': [
              {'exercise': 'Seated row', 'movement': 'pull'},
            ],
          },
        ];
        List<String> busy = [];
        var calls = 0;
        decider = _Decide((_) async {
          if (calls++ == 0) throw StateError('offline');
          return answer(.1, 'B/0');
        });
        await t.pumpWidget(
          MaterialApp(
            theme: journalTheme(Brightness.light),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => chooseSwap(
                    context,
                    item,
                    gym,
                    busy,
                    (value) => busy = value,
                  ),
                  child: const Text('Swap exercise'),
                ),
              ),
            ),
          ),
        );
        Future<void> tap(String label) async {
          await t.tap(find.text(label));
          await t.pumpAndSettle();
        }

        await tap('Swap exercise');
        await tap('Tower B');
        expect(busy, ['Tower B']);
        await tap('Suggest substitute');
        expect(
          find.textContaining('No available alternatives'),
          findsOneWidget,
        );
        await tap('Tower B');
        await tap('Suggest substitute');
        expect(find.textContaining('Try again'), findsOneWidget);
        await tap('Retry');
        expect(find.textContaining('No matching substitute'), findsOneWidget);
        expect(find.text('Use substitute'), findsNothing);
      },
    );

    test('asks with every offered option described', () {
      final swap = swapDecision(item, options);
      expect(swap.request.state, {
        'planned_exercise': 'Cable row',
        'movement': 'pull',
      });
      final choice = swap.request.questions.whereType<ChoiceQuestion>().single;
      expect(choice.options, {
        'B/0': 'Seated row on B (movement: pull)',
        'C/1': 'Lat pulldown on C (movement: pull)',
      });
    });

    test('an accepted candidate carries its reason and model', () async {
      decider = _Decide((_) async => answer(0.9, 'C/1'));
      final candidate = (await suggestSubstitute(item, options))!;
      expect(candidate['id'], 'C/1');
      expect(candidate['model'], 'jev-1.14.0');
      expect(candidate['reason'], contains('Lat pulldown on C'));
      final chosen = applySwap(item, candidate['id'], options, ['A'])!;
      expect(chosen['exercise'], 'Lat pulldown');
    });

    test('a low fit gives no candidate', () async {
      decider = _Decide((_) async => answer(0.2, 'B/0'));
      expect(await suggestSubstitute(item, options), isNull);
    });

    test('an option that was not offered is rejected', () async {
      final swap = swapDecision(item, options);
      expect(swapCandidate(swap, answer(0.9, 'Z/9')), isNull);
      decider = _Decide((_) async => answer(0.9, 'Z/9'));
      await expectLater(
        suggestSubstitute(item, options),
        throwsA(isA<DecisionUnavailable>()),
      );
    });
  });
}

class _Decide implements Decider {
  _Decide(this.answer);
  final Future<Decision> Function(DecisionRequest) answer;
  @override
  Future<Decision> decide(DecisionRequest request) => answer(request);
}
