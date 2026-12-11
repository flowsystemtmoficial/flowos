part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosRegistros() => {
  'ideia': _Fluxo(
    chave: 'ideia',
    emoji: '💡',
    titulo: 'Ideia ou nota',
    sub: 'Guardar no Segundo Cérebro',
    intro: 'Qual ideia você quer guardar?',
    passos: [_Passo('texto', (_) => 'Escreva sua ideia ou nota.', _Tipo.texto)],
    resumo: (r) => ['💡 ${r['texto']}', 'Destino: Inbox do Segundo Cérebro'],
    criar: (ref, r) async {
      await ref.read(alinhamentoRepositoryProvider).createNota({
        'texto': r['texto'],
        'titulo': '',
        'para': 'inbox',
        'tags': ['tri'],
        'fixada': false,
      });
      ref.invalidate(notasProvider);
      return const _Resultado(
        '💡 Ideia guardada.',
        rota: '/alinhamento/cerebro',
        rotuloRota: 'Ver notas',
      );
    },
  ),
  'conquista': _Fluxo(
    chave: 'conquista',
    emoji: '🏆',
    titulo: 'Conquista do dia',
    sub: 'Registrar uma vitória',
    intro: 'Vamos guardar essa vitória.',
    passos: [
      _Passo('conquistaDia', (_) => 'Qual foi sua conquista?', _Tipo.texto),
    ],
    resumo: (r) => [
      '🏆 ${r['conquistaDia']}',
      'Dia: ${_br(r['dia'] as String?)}',
    ],
    criar: (ref, r) async {
      final dia = r['dia'] as String? ?? _iso(DateTime.now());
      final repo = ref.read(alinhamentoRepositoryProvider);
      final registro = await repo.getDia(dia);
      final anterior = registro.textoDe('conquistaDia')?.trim() ?? '';
      await repo.salvarDia({
        'dia': dia,
        'conquistaDia': [
          if (anterior.isNotEmpty) anterior,
          r['conquistaDia'],
        ].join('\n'),
      });
      _invalidarRegistrosTri(ref, dia);
      return _Resultado(
        '🏆 Conquista registrada.',
        rota: '/alinhamento/dias/$dia',
        rotuloRota: 'Ver o dia',
      );
    },
  ),
  'capsula': _Fluxo(
    chave: 'capsula',
    emoji: '⏳',
    titulo: 'Cápsula do tempo',
    sub: 'Mensagem selada para seu eu do futuro',
    intro: 'Vamos selar uma mensagem para quem você vai se tornar.',
    passos: [
      _Passo('titulo', (_) => 'Qual é o título desta cápsula?', _Tipo.texto),
      _Passo(
        'mensagem',
        (_) => 'Escreva sua mensagem, expectativas ou sonhos para o futuro.',
        _Tipo.texto,
      ),
      _Passo(
        'anos',
        (_) => 'Daqui a quantos anos ela poderá ser aberta?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('1', '1 ano', 'Abrir daqui a 1 ano'),
          _Opcao('2', '2 anos', 'Abrir daqui a 2 anos'),
          _Opcao('3', '3 anos', 'Abrir daqui a 3 anos'),
          _Opcao('5', '5 anos', 'Abrir daqui a 5 anos'),
        ],
      ),
      _Passo(
        'videoUrl',
        (_) => 'Link de um vídeo (opcional):',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '⏳ ${r['titulo']}',
      'Abertura em: ${r['anos'] ?? '2'} ano(s)',
    ],
    criar: (ref, r) async {
      final anos = int.tryParse('${r['anos'] ?? '2'}') ?? 2;
      final hoje = DateTime.now();
      final abertura = DateTime(hoje.year + anos, hoje.month, hoje.day);
      final iso =
          '${abertura.year.toString().padLeft(4, '0')}-${abertura.month.toString().padLeft(2, '0')}-${abertura.day.toString().padLeft(2, '0')}';

      await ref.read(capsulasRepositoryProvider).criar({
        'titulo': '${r['titulo'] ?? ''}'.trim(),
        'mensagem': '${r['mensagem'] ?? ''}'.trim(),
        'videoUrl': '${r['videoUrl'] ?? ''}'.trim(),
        'abertura': iso,
      });
      ref.invalidate(capsulasProvider);
      return const _Resultado(
        '⏳ Cápsula do tempo selada!',
        rota: '/alinhamento/capsulas',
        rotuloRota: 'Ver cápsulas',
      );
    },
  ),
};
