part of 'creative_journey_screen.dart';

extension _CreativeRanking on _CreativeJourneyScreenState {
  Widget _convergentSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _glass(
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🎯 Pensamento convergente',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Compare as opções e escolha as mais promissoras. Notas de 1 a 5: maior impacto e confiança ajudam; maior esforço reduz a prioridade. A pontuação orienta a decisão, mas não substitui os fatos.',
            ),
          ],
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => _change(_journey.rank()),
        icon: const Icon(Icons.sort),
        label: const Text('Ordenar por impacto × confiança ÷ esforço'),
      ),
      const SizedBox(height: 16),
      for (final entry in _journey.ideas.indexed) _rankCard(entry.$2, entry.$1),
    ],
  );

  Widget _rankCard(Map<String, dynamic> idea, int index) => _glass(
    Column(
      children: [
        Row(
          children: [
            Text('${index + 1}.'),
            const SizedBox(width: 8),
            Expanded(child: Text(idea['title'].toString())),
            IconButton(
              tooltip: 'Subir no ranking',
              onPressed: index == 0
                  ? null
                  : () => _change(_journey.move(idea['id'] as String, -1)),
              icon: const Icon(Icons.arrow_upward),
            ),
            IconButton(
              tooltip: 'Descer no ranking',
              onPressed: index == _journey.ideas.length - 1
                  ? null
                  : () => _change(_journey.move(idea['id'] as String, 1)),
              icon: const Icon(Icons.arrow_downward),
            ),
          ],
        ),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final rating in const [
              ('impact', 'Impacto'),
              ('confidence', 'Confiança'),
              ('effort', 'Esforço'),
            ])
              SizedBox(
                width: 140,
                child: DropdownButtonFormField<int>(
                  key: ValueKey(
                    '${idea['id']}-${rating.$1}-${idea[rating.$1]}',
                  ),
                  initialValue: (idea[rating.$1] as num?)?.toInt() ?? 3,
                  decoration: InputDecoration(labelText: rating.$2),
                  items: [
                    for (var n = 1; n <= 5; n++)
                      DropdownMenuItem(value: n, child: Text('$n')),
                  ],
                  onChanged: (v) => _change(
                    _journey.updateIdea(idea['id'] as String, {rating.$1: v}),
                  ),
                ),
              ),
          ],
        ),
        Material(
          type: MaterialType.transparency,
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Testar esta ideia · pontuação ${CreativeJourney.score(idea).toStringAsFixed(1)}',
            ),
            value: idea['selected'] == true,
            onChanged: (v) => _change(
              _journey.updateIdea(idea['id'] as String, {'selected': v}),
            ),
          ),
        ),
      ],
    ),
  );
}
