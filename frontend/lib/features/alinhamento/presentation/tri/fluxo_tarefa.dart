part of '../assistente_bot.dart';

_Fluxo _fluxoTarefa(Map<String, dynamic> d) {
  final metas = _maps(d['metas']);
  final planos = _maps(d['planos']);
  final opMetas = [
    for (final m in metas) _Opcao('${m['_id']}', '🎯 ${m['titulo']}'),
  ];
  String nomeDe(List<Map<String, dynamic>> lista, dynamic id) =>
      lista
          .where((x) => x['_id'] == id)
          .map((x) => '${x['titulo']}')
          .firstOrNull ??
      '—';
  // ⚔️ Tarefa vital
  final hoje = DateTime.now();
  final sexta = hoje.add(Duration(days: (DateTime.friday - hoje.weekday) % 7));
  final tarefa = _Fluxo(
    chave: 'tarefa',
    emoji: '⚔️',
    titulo: 'Tarefa vital',
    sub: 'Uma batalha que move suas metas',
    intro:
        'Vamos criar uma batalha vital: uma tarefa importante que move suas metas.',
    passos: [
      _Passo(
        'titulo',
        (_) =>
            'Qual é a batalha? (comece com um verbo: "Gravar…", "Enviar…", "Definir…")',
        _Tipo.texto,
        dica: 'Ex.: Gravar o vídeo da semana',
      ),
      _Passo(
        'quando',
        (_) => 'Para quando?',
        _Tipo.escolha,
        opcoes: (_) => [
          _Opcao(_iso(hoje), 'Hoje'),
          _Opcao(_iso(hoje.add(const Duration(days: 1))), 'Amanhã'),
          _Opcao(_iso(sexta), 'Até sexta'),
          const _Opcao('outra', '📅 Outra data'),
        ],
      ),
      _Passo(
        'dataOutra',
        (_) => 'Qual data? (dd/mm/aaaa)',
        _Tipo.texto,
        mostrar: (r) => r['quando'] == 'outra',
        validar: (v, _) =>
            _dataBr(v) == null ? 'Use o formato dd/mm/aaaa.' : null,
      ),
      _Passo(
        'tempo',
        (_) => 'Quanto tempo você estima (minutos)?',
        _Tipo.numero,
        sugestoes: (_) => const ['15', '30', '60', '90'],
      ),
      _Passo(
        'energia',
        (_) => 'Quanta energia ela exige?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('alta', '🔋 Alta', 'melhor de manhã'),
          _Opcao('media', '🔋½ Média', 'à tarde'),
          _Opcao('baixa', '🪫 Baixa', 'à noite'),
        ],
      ),
      _Passo(
        'passo1',
        (_) => 'Qual o primeiro passo de 2 minutos?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'meta',
        (_) => 'Ela move qual meta?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (_) => opMetas.isNotEmpty,
        opcoes: (_) => opMetas,
      ),
      _Passo(
        'plano',
        (_) => 'Faz parte de algum plano de ação?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (_) => planos.isNotEmpty,
        opcoes: (_) => [
          for (final p in planos)
            _Opcao('${p['_id']}', '${p['icone'] ?? '✅'} ${p['titulo']}'),
        ],
      ),
      _Passo(
        'vital3',
        (_) => 'Colocar no Vital 3 de hoje?',
        _Tipo.escolha,
        mostrar: (r) => r['quando'] == _iso(hoje),
        opcoes: (_) => _simNao,
      ),
    ],
    resumo: (r) => [
      '⚔️ ${r['titulo']}',
      'Para: ${_br(r['quando'] == 'outra' ? _dataBr('${r['dataOutra']}') : '${r['quando']}')}',
      '${_fmt(r['tempo'] as num?)} min · energia ${r['energia'] ?? '—'}',
      if (r['passo1'] != null) 'Primeiro passo: ${r['passo1']}',
      if (r['meta'] != null) 'Meta: ${nomeDe(metas, r['meta'])}',
      if (r['plano'] != null) 'Plano: ${nomeDe(planos, r['plano'])}',
      if (r['vital3'] == 'sim') '📌 No Vital 3 de hoje',
    ],
    criar: (ref, r) async {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final dados = {
        'titulo': '${r['titulo']}',
        'vital': true,
        'diaria': false,
        'dataPrevista': r['quando'] == 'outra'
            ? _dataBr('${r['dataOutra']}')
            : '${r['quando']}',
        'tempoEsperado': (r['tempo'] as num?)?.round(),
        'energia': r['energia'],
        'primeiroPasso': r['passo1'],
        'goalId': r['meta'],
        'projectId': r['plano'],
        'identityId': ?r['identidade'],
        'batalhaId': ?r['batalha'],
        'pillarId': ?r['pilar'],
        'visionId': ?r['visao'],
      };
      var aviso = '';
      if (r['vital3'] == 'sim') {
        try {
          await repo.addRegistro('tarefa', {...dados, 'top3': true});
          return const _Resultado(
            '⚔️ Batalha criada e já está no Vital 3 de hoje!',
            rota: '/alinhamento/acao',
            rotuloRota: 'Abrir a Zona de Ação',
          );
        } catch (_) {
          aviso =
              ' O Vital 3 de hoje já está cheio: ela ficou nas batalhas do dia.';
        }
      }
      await repo.addRegistro('tarefa', dados);
      return _Resultado(
        '⚔️ Batalha criada!$aviso',
        rota: '/alinhamento/acao',
        rotuloRota: 'Abrir a Zona de Ação',
      );
    },
  );

  return tarefa;
}
