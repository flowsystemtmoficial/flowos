part of 'creative_journey_screen.dart';

extension _CreativeReview on _CreativeJourneyScreenState {
  Widget _reviewSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _glass(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _journey.complete
                  ? '✅ Rodada concluída'
                  : '🎯 Convergir com base nos fatos',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            const SizedBox(height: 8),
            const Text(
              'Compare os testes pelo critério da meta. Decida o que funciona melhor, explique o padrão observado e registre novas oportunidades.',
            ),
          ],
        ),
      ),
      _glass(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Ranking / ideia')),
              DataColumn(label: Text('Teste')),
              DataColumn(label: Text('Resultado')),
              DataColumn(label: Text('Avaliação')),
            ],
            rows: [
              for (final entry in _journey.selected.indexed)
                for (final test in CreativeJourney.tests(entry.$2))
                  DataRow(
                    cells: [
                      DataCell(
                        _tableText('${entry.$1 + 1}. ${entry.$2['title']}'),
                      ),
                      DataCell(_tableText(test['plan']?.toString() ?? '')),
                      DataCell(_tableText(test['result']?.toString() ?? '')),
                      DataCell(
                        _tableText(test['outcome']?.toString() ?? 'pendente'),
                      ),
                    ],
                  ),
            ],
            dataRowMinHeight: 64,
            dataRowMaxHeight: 120,
          ),
        ),
      ),
      _glass(
        Column(
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(
                'decision-${_journey.data['chosenIdeaId']}-${_journey.selected.length}',
              ),
              initialValue:
                  _journey.selected.any(
                    (i) => i['id'] == _journey.data['chosenIdeaId'],
                  )
                  ? _journey.data['chosenIdeaId'] as String?
                  : null,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Oportunidade mais eficaz',
              ),
              items: [
                for (final idea in _journey.selected)
                  DropdownMenuItem(
                    value: idea['id'] as String,
                    child: Text(
                      idea['title'].toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => _change(_journey.update({'chosenIdeaId': v})),
            ),
            const SizedBox(height: 24),
            for (final question in creativeQuestions.entries)
              _field(
                question.key,
                question.value,
                _journey.answers[question.key]?.toString() ?? '',
                (v) => _change(
                  _journey.update({
                    'answers': {..._journey.answers, question.key: v},
                  }),
                ),
              ),
            FilledButton.icon(
              onPressed: _journey.complete ? null : _finish,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Concluir rodada'),
            ),
          ],
        ),
      ),
      if (_journey.complete)
        _glass(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Voltar a divergir',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const Text(
                'Escreva uma oportunidade por linha na última resposta. A nova rodada preserva o histórico desta conclusão e dos testes.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _nextRound,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Testar novas oportunidades'),
              ),
            ],
          ),
        ),
      if (((_journey.data['rounds'] as List?) ?? []).isNotEmpty)
        _glass(
          ExpansionTile(
            title: const Text('Histórico das rodadas'),
            children: [
              for (final round in (_journey.data['rounds'] as List))
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(
                    CreativeJourney(
                      Map<String, dynamic>.from(round as Map),
                    ).exportLines().join('\n'),
                  ),
                ),
            ],
          ),
        ),
    ],
  );

  Widget _tableText(String text) => SizedBox(
    width: 200,
    child: Text(text, maxLines: 5, overflow: TextOverflow.ellipsis),
  );

  Future<void> _finish() async {
    final blocked = _journey.completionBlock;
    if (blocked != null) {
      _message(blocked);
      return;
    }
    _change(_journey.finish(DateTime.now()));
    if (await _save() && mounted) _message('Conclusão e decisão registradas.');
  }

  Future<void> _nextRound() async {
    final opportunities = (_journey.answers['opportunities']?.toString() ?? '')
        .split('\n')
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    if (opportunities.isEmpty) {
      _message('Registre uma nova oportunidade por linha.');
      return;
    }
    _change(_journey.nextRound(opportunities.map((v) => _newIdea(v)).toList()));
    await _save();
  }
}
