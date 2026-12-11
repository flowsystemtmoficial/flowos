part of 'creative_journey_screen.dart';

extension _CreativeIdeation on _CreativeJourneyScreenState {
  Widget _goalSection() => _glass(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Qual resultado eu quero alcançar AGORA?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        _field(
          'goal',
          'Meta e critério de sucesso',
          _journey.goal,
          (v) => _change(_journey.update({'goal': v, 'goalId': null})),
        ),
        if (widget.client != null)
          OutlinedButton.icon(
            onPressed: _chooseGoal,
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Usar uma meta do Triforce'),
          ),
        if (_journey.data['goalId'] != null)
          const Text('Vinculada a uma meta do Triforce.'),
      ],
    ),
  );

  Future<void> _chooseGoal() async {
    try {
      final result = await widget.client!.query('alinhamento:metasHoje', {});
      if (!mounted) return;
      final goals = ((result as Map)['metas'] as List?) ?? [];
      final selected = await showDialog<Map>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Escolha sua meta'),
          children: [
            if (goals.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Nenhuma meta ativa. Você pode escrever sua meta nesta jornada.',
                ),
              ),
            for (final goal in goals)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, goal),
                child: Text(goal['titulo'].toString()),
              ),
          ],
        ),
      );
      if (!mounted || selected == null) return;
      _change(
        _journey.update({
          'goal': selected['titulo'],
          'goalId': selected['_id'],
        }),
      );
      // Recreate the input after selecting an external goal.
      _go(1);
    } catch (error) {
      if (mounted) _message('Não foi possível carregar as metas: $error');
    }
  }

  Widget _divergentSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _glass(
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '💡 Pensamento divergente',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Gere opções sem julgar agora. Explore alternativas, inclusive as improváveis. O ranking vem na próxima etapa.',
            ),
          ],
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: _addIdea,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar ideia'),
          ),
          OutlinedButton(
            onPressed: _importNodes,
            child: const Text('Usar ideias do mapa'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (_journey.ideas.isEmpty)
        const Text('Adicione oportunidades para atingir sua meta.'),
      for (final idea in _journey.ideas)
        _glass(
          Row(
            children: [
              const Icon(Icons.lightbulb_outline),
              const SizedBox(width: 12),
              Expanded(child: Text(idea['title'].toString())),
              IconButton(
                tooltip: 'Editar ideia',
                onPressed: () => _editIdea(idea),
                icon: const Icon(Icons.edit_outlined),
              ),
              if (CreativeJourney.tests(idea).isEmpty)
                IconButton(
                  tooltip: 'Remover da jornada',
                  onPressed: () => _change(
                    _journey.update({
                      'ideas': _journey.ideas
                          .where((i) => i['id'] != idea['id'])
                          .toList(),
                    }),
                  ),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
    ],
  );

  void _importNodes() {
    final existing = _journey.ideas.map((i) => i['nodeId']).toSet();
    final added = [
      for (final node in widget.nodes)
        if (node['isRoot'] != true && !existing.contains(node['id']))
          _newIdea(
            node['text']?.toString() ?? 'Ideia',
            nodeId: node['id'] as String,
          ),
    ];
    if (added.isEmpty) {
      _message('Todas as ideias do mapa já estão na jornada.');
      return;
    }
    _change(_journey.addIdeas(added));
  }

  Future<void> _editIdea(Map<String, dynamic> idea) async {
    final result = await showCreativeForm(
      context,
      title: 'Editar ideia',
      initial: idea,
      fields: const [
        (key: 'title', label: 'Ideia ou oportunidade', required: true),
      ],
    );
    if (mounted && result != null) {
      _change(_journey.updateIdea(idea['id'] as String, result));
    }
  }
}
