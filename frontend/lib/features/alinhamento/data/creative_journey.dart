import 'dart:convert';

const creativeStages = ['Meta', 'Divergir', 'Convergir', 'Testar', 'Concluir'];
const creativeQuestions = {
  'worked': 'O que deu mais certo?',
  'improve': 'O que pode ser melhorado da próxima vez?',
  'failed': 'O que deu errado?',
  'cause': 'Por que deu errado?',
  'learned': 'O que eu aprendi com isso?',
  'opportunities': 'Que novas oportunidades consigo enxergar agora?',
};

class CreativeJourney {
  final Map<String, dynamic> data;
  CreativeJourney(Map<String, dynamic> source)
    : data = Map<String, dynamic>.from(jsonDecode(jsonEncode(source)) as Map);

  String get goal => data['goal']?.toString() ?? '';
  int get stage => ((data['stage'] as num?)?.toInt() ?? 0).clamp(0, 4);
  bool get complete => data['completedAt'] != null;
  List<Map<String, dynamic>> get ideas => ((data['ideas'] as List?) ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
  List<Map<String, dynamic>> get selected =>
      ideas.where((i) => i['selected'] == true).toList();
  Map<String, dynamic> get answers =>
      Map<String, dynamic>.from((data['answers'] as Map?) ?? {});

  CreativeJourney update(Map<String, dynamic> patch) => CreativeJourney({
    ...data,
    ...patch,
    if (patch.keys.any((key) => key != 'stage')) 'completedAt': null,
  });
  CreativeJourney updateIdea(String id, Map<String, dynamic> patch) => update({
    'ideas': [
      for (final idea in ideas)
        if (idea['id'] == id) {...idea, ...patch} else idea,
    ],
  });
  CreativeJourney addIdeas(List<Map<String, dynamic>> added) => update({
    'ideas': [...ideas, ...added],
  });

  static double score(Map<String, dynamic> idea) {
    double rating(String key) =>
        ((idea[key] as num?)?.toDouble() ?? 3).clamp(1, 5);
    return rating('impact') * rating('confidence') / rating('effort');
  }

  CreativeJourney rank() {
    final ranked = ideas.indexed.toList()
      ..sort((a, b) {
        final compared = score(b.$2).compareTo(score(a.$2));
        return compared == 0 ? a.$1.compareTo(b.$1) : compared;
      });
    return update({'ideas': ranked.map((v) => v.$2).toList()});
  }

  CreativeJourney move(String id, int direction) {
    final ordered = ideas;
    final index = ordered.indexWhere((i) => i['id'] == id);
    final target = index + direction;
    if (index < 0 || target < 0 || target >= ordered.length) return this;
    final item = ordered.removeAt(index);
    ordered.insert(target, item);
    return update({'ideas': ordered});
  }

  static List<Map<String, dynamic>> tests(Map<String, dynamic> idea) =>
      ((idea['tests'] as List?) ?? [])
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();

  String? blockedAt(int target) {
    if (target > 0 && goal.trim().isEmpty) {
      return 'Defina o resultado que quer alcançar.';
    }
    if (target > 1 && ideas.isEmpty) return 'Gere pelo menos uma ideia.';
    if (target > 2 && selected.isEmpty) {
      return 'Selecione as ideias que quer testar.';
    }
    if (target > 3 &&
        selected.any(
          (i) => !tests(
            i,
          ).any((t) => (t['result']?.toString() ?? '').trim().isNotEmpty),
        )) {
      return 'Registre pelo menos um resultado para cada ideia selecionada.';
    }
    return null;
  }

  String? get completionBlock {
    final blocked = blockedAt(4);
    if (blocked != null) return blocked;
    if (creativeQuestions.keys.any(
      (k) => (answers[k]?.toString() ?? '').trim().isEmpty,
    )) {
      return 'Responda às seis perguntas de conclusão. Use “não se aplica” quando necessário.';
    }
    if (!selected.any((i) => i['id'] == data['chosenIdeaId'])) {
      return 'Escolha a oportunidade mais eficaz com base nos resultados.';
    }
    return null;
  }

  CreativeJourney finish(DateTime date) {
    if (completionBlock != null) throw StateError(completionBlock!);
    return CreativeJourney({
      ...data,
      'stage': 4,
      'completedAt': date.toIso8601String(),
    });
  }

  CreativeJourney nextRound(List<Map<String, dynamic>> opportunities) {
    if (!complete) {
      throw StateError('Conclua a análise antes de iniciar uma nova rodada.');
    }
    if (opportunities.isEmpty) {
      throw StateError('Registre novas oportunidades primeiro.');
    }
    final snapshot = {...data}..remove('rounds');
    return CreativeJourney({
      'goal': goal,
      'goalId': data['goalId'],
      'projectId': data['projectId'],
      'goalNodeId': data['goalNodeId'],
      'stage': 1,
      'ideas': opportunities,
      'rounds': [...((data['rounds'] as List?) ?? []), snapshot],
    });
  }

  List<String> exportLines() => [
    'Ideação → Aplicação · Meta: $goal',
    'Etapa: ${creativeStages[stage]}${complete ? ' · concluída' : ''}',
    for (final entry in ideas.indexed) ...[
      '${entry.$1 + 1}. ${entry.$2['title']} · pontuação ${score(entry.$2).toStringAsFixed(1)}${entry.$2['selected'] == true ? ' · selecionada' : ''}',
      for (final test in tests(entry.$2))
        'Teste: ${test['plan']} · Resultado: ${test['result']} · Avaliação: ${test['outcome']}',
    ],
    for (final question in creativeQuestions.entries)
      if ((answers[question.key]?.toString() ?? '').isNotEmpty)
        '${question.value} ${answers[question.key]}',
    if (data['chosenIdeaId'] != null)
      for (final idea in ideas.where((i) => i['id'] == data['chosenIdeaId']))
        'Decisão: ${idea['title']}',
  ];
}
