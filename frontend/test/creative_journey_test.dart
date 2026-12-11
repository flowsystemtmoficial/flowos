import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/creative_journey.dart';

void main() {
  Map<String, dynamic> idea(String id, {int impact = 3, int effort = 3}) => {
    'id': id,
    'title': id,
    'nodeId': 'node-$id',
    'impact': impact,
    'confidence': 3,
    'effort': effort,
    'selected': true,
    'tests': [
      {
        'id': 'test-$id',
        'plan': 'Medir o resultado',
        'result': '10 clientes',
        'outcome': 'positivo',
      },
    ],
  };

  test('ranking uses benefit and effort, preserving ties and manual order', () {
    final journey = CreativeJourney({
      'ideas': [
        idea('costly', effort: 5),
        idea('a'),
        idea('b'),
        idea('best', impact: 5, effort: 1),
      ],
    });
    final ranked = journey.rank();
    expect(ranked.ideas.map((i) => i['id']), ['best', 'a', 'b', 'costly']);
    expect(ranked.move('b', -1).ideas.map((i) => i['id']), [
      'best',
      'b',
      'a',
      'costly',
    ]);
    expect(journey.ideas.first['id'], 'costly');
    expect(ranked.move('best', -1).ideas.first['id'], 'best');
  });

  test('stages require a goal, options, selection and results', () {
    final empty = CreativeJourney({});
    expect(empty.blockedAt(1), isNotNull);
    final goal = empty.update({'goal': 'Aumentar vendas'});
    expect(goal.blockedAt(1), isNull);
    expect(goal.blockedAt(2), isNotNull);
    final option = goal.addIdeas([
      {...idea('a'), 'selected': false, 'tests': []},
    ]);
    expect(option.blockedAt(2), isNull);
    expect(option.blockedAt(3), isNotNull);
    final chosen = option.updateIdea('a', {'selected': true});
    expect(chosen.blockedAt(3), isNull);
    expect(chosen.blockedAt(4), isNotNull);
    expect(
      chosen.updateIdea('a', {'tests': idea('a')['tests']}).blockedAt(4),
      isNull,
    );
  });

  test('conclusion requires six answers and a selected winner', () {
    final journey = CreativeJourney({
      'goal': 'Aumentar vendas',
      'ideas': [idea('a')],
      'answers': {for (final key in creativeQuestions.keys) key: 'Observação'},
      'chosenIdeaId': 'a',
      'goalNodeId': 'goal-node',
    });
    expect(journey.completionBlock, isNull);
    final finished = journey.finish(DateTime(2026, 10, 8));
    expect(finished.complete, isTrue);
    expect(finished.update({'stage': 1}).complete, isTrue);
    expect(finished.updateIdea('a', {'title': 'Mudou'}).complete, isFalse);
    expect(
      journey.update({'chosenIdeaId': 'missing'}).completionBlock,
      isNotNull,
    );
    expect(
      () => journey.update({'answers': {}}).finish(DateTime(2026, 10, 8)),
      throwsStateError,
    );
    final next = finished.nextRound([idea('new')]);
    expect(next.stage, 1);
    expect(next.ideas.single['id'], 'new');
    expect(next.data['goalNodeId'], 'goal-node');
    expect(
      (next.data['rounds'] as List).single['ideas'][0]['tests'],
      hasLength(1),
    );
    expect(next.answers, isEmpty);
  });

  test(
    'snapshots and exports retain tests and conclusion without mutating sources',
    () {
      final source = {
        'goal': 'Meta',
        'ideas': [idea('a')],
      };
      final journey = CreativeJourney(source);
      (source['ideas'] as List).clear();
      expect(journey.ideas, hasLength(1));
      final lines = journey.exportLines().join('\n');
      expect(lines, contains('10 clientes'));
      expect(lines, contains('positivo'));
      expect(() => journey.nextRound([]), throwsStateError);
    },
  );
}
