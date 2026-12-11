part of 'creative_journey_screen.dart';

extension _CreativeExperiments on _CreativeJourneyScreenState {
  Widget _experimentsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _glass(
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🧪 Testar na ordem do ranking',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Planeje o teste, execute em pequena escala e registre os fatos. Repita com as melhores ideias e compare os resultados antes de decidir.',
            ),
          ],
        ),
      ),
      for (final entry in _journey.selected.indexed)
        _glass(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${entry.$1 + 1}. ${entry.$2['title']}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              for (final test in CreativeJourney.tests(entry.$2))
                _testCard(entry.$2, test),
              OutlinedButton.icon(
                onPressed: () => _editTest(entry.$2),
                icon: const Icon(Icons.science_outlined),
                label: const Text('Planejar ou registrar teste'),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _testCard(
    Map<String, dynamic> idea,
    Map<String, dynamic> test,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hipótese: ${test['hypothesis']}'),
        Text('Teste: ${test['plan']}'),
        Text('Execução: ${test['execution'] ?? ''}'),
        Text(
          'Resultado: ${(test['result']?.toString() ?? '').isEmpty ? 'Ainda não registrado' : test['result']}',
        ),
        Text('Avaliação: ${test['outcome'] ?? 'pendente'}'),
        if ((test['learning']?.toString() ?? '').isNotEmpty)
          Text('Aprendizado: ${test['learning']}'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => _editTest(idea, test),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar teste'),
            ),
            if (widget.client != null)
              TextButton.icon(
                onPressed: () => _syncPdca(idea, test),
                icon: const Icon(Icons.sync),
                label: Text(
                  test['pdcaId'] == null
                      ? 'Vincular ao PDCA'
                      : 'Enviar ao PDCA',
                ),
              ),
            if (widget.client != null && test['pdcaId'] != null)
              TextButton(
                onPressed: () => _readPdca(idea, test),
                child: const Text('Atualizar do PDCA'),
              ),
            if (widget.client != null && test['pdcaId'] != null)
              TextButton(
                onPressed: () => _openPdca(test),
                child: const Text('Abrir plano PDCA'),
              ),
          ],
        ),
      ],
    ),
  );

  Future<void> _editTest(
    Map<String, dynamic> idea, [
    Map<String, dynamic>? test,
  ]) async {
    final result = await showCreativeForm(
      context,
      title: 'Teste: ${idea['title']}',
      initial: test ?? {},
      outcome: true,
      fields: const [
        (key: 'hypothesis', label: 'Hipótese: se X, então Y', required: true),
        (key: 'plan', label: 'O que vou testar e como medir', required: true),
        (key: 'execution', label: 'O que fiz', required: false),
        (key: 'result', label: 'Resultado observado (dados)', required: false),
        (key: 'learning', label: 'Aprendizado ou ajuste', required: false),
      ],
    );
    if (!mounted || result == null) return;
    final updated = {
      ...?test,
      ...result,
      'id': test?['id'] ?? _CreativeJourneyScreenState._uuid.v4(),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    _replaceTest(idea['id'] as String, updated);
  }

  void _replaceTest(String ideaId, Map<String, dynamic> updated) {
    final idea = _journey.ideas.firstWhere((i) => i['id'] == ideaId);
    final tests = CreativeJourney.tests(idea);
    final exists = tests.any((t) => t['id'] == updated['id']);
    _change(
      _journey.updateIdea(ideaId, {
        'tests': [
          for (final test in tests)
            if (test['id'] == updated['id']) updated else test,
          if (!exists) updated,
        ],
      }),
    );
  }

  Future<void> _openPdca(Map<String, dynamic> test) async {
    if (!await _save() || !mounted) return;
    await context.push('/alinhamento/planner/${test['projectId']}?aba=pdca');
  }
}
