part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosPlanejamento(Map<String, dynamic> d) {
  final tipos = _maps(d['tipos']);
  final fontes = _maps(d['fontes']);
  final pilares = _maps(d['pilares']);
  final metas = _maps(d['metas']);
  final habitos = _maps(d['habitos']);
  final planos = _maps(d['planos']);
  final visoes = _maps(d['visoes']);
  final ano = (d['ano'] as num?)?.toInt() ?? DateTime.now().year;
  final opPilares = [
    for (final p in pilares)
      _Opcao('${p['_id']}', '${p['icone'] ?? '🏛'} ${p['titulo']}'),
  ];
  final opMetas = [
    for (final m in metas) _Opcao('${m['_id']}', '🎯 ${m['titulo']}'),
  ];
  String nomePilar(dynamic id) =>
      pilares
          .where((p) => p['_id'] == id)
          .map((p) => '${p['icone'] ?? ''} ${p['titulo']}')
          .firstOrNull ??
      '—';
  String nomeDe(List<Map<String, dynamic>> l, dynamic id) =>
      l.where((x) => x['_id'] == id).map((x) => '${x['titulo']}').firstOrNull ??
      '—';
  _Sugestoes sug(_R r) =>
      _porForca[pilares
          .where((p) => p['_id'] == r['pilar'])
          .map((p) => p['forca'])
          .firstOrNull] ??
      _generico;
  String frase(_R r) {
    final pr = (r['proposito'] as String?) ?? '';
    return 'Eu sou ${r['papel'] ?? '[papel]'} que ${r['comportamento'] ?? '[comportamento]'}${pr.isEmpty ? '' : ' para $pr'}.';
  }

  // 👤 ID pessoal
  final id = _Fluxo(
    chave: 'id',
    emoji: '👤',
    titulo: 'ID pessoal',
    sub: 'Quem você quer SER',
    intro:
        'Vamos criar seu ID Pessoal: a identidade que você quer viver. São perguntas rápidas; você pode pular as opcionais.',
    passos: [
      _Passo(
        'pilar',
        (_) => 'Em qual pilar da vida esse ID vai atuar?',
        _Tipo.escolha,
        opcoes: (_) => opPilares,
      ),
      _Passo(
        'melhor',
        (_) =>
            'Lembre de um momento em que você estava no seu melhor. O que você estava fazendo?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'admiro',
        (_) => 'Quem você admira nessa área, e por quê?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'papel',
        (_) => 'Complete a fórmula. "Eu sou um(a) ___" (o papel):',
        _Tipo.texto,
        sugestoes: (r) => sug(r).papeis,
      ),
      _Passo(
        'comportamento',
        (r) =>
            '"Eu sou ${r['papel']} que ___" (um comportamento que dá para ver acontecendo):',
        _Tipo.texto,
        sugestoes: (r) => sug(r).comportamentos,
        depois: (v, r) => avisosId('${r['papel']}', '$v'),
      ),
      _Passo(
        'ajuste',
        (_) => 'Quer ajustar a frase ou manter assim?',
        _Tipo.escolha,
        mostrar: (r) =>
            avisosId('${r['papel']}', '${r['comportamento']}').isNotEmpty,
        opcoes: (_) => const [
          _Opcao('ajustar', '✏️ Ajustar'),
          _Opcao('manter', 'Manter'),
        ],
        desvio: (v, _) => v == 'ajustar' ? 'papel' : null,
      ),
      _Passo(
        'proposito',
        (_) => '"…para ___" (o propósito):',
        _Tipo.texto,
        opcional: true,
        sugestoes: (r) => sug(r).propositos,
      ),
      _Passo(
        'nome',
        (r) => 'Sua frase:\n“${frase(r)}”\n\nDê um nome curto a esse ID:',
        _Tipo.texto,
        sugestoes: (r) {
          final p = '${r['papel'] ?? ''}'.trim();
          return [
            if (p.isNotEmpty) 'O ${p[0].toUpperCase()}${p.substring(1)}',
            'Eu, no meu melhor',
          ];
        },
      ),
      _Passo(
        'icone',
        (_) => 'Escolha um ícone:',
        _Tipo.escolha,
        opcoes: (r) => [
          for (final e in {
            sug(r).icone,
            '🧬',
            '🏃',
            '📚',
            '🚀',
            '🧘',
            '💼',
            '🎨',
            '⚔️',
            '🌱',
          })
            _Opcao(e, e),
        ],
      ),
      _Passo(
        'teste1',
        (_) =>
            'Teste 1: isso descreve quem você quer SER (e não o que quer TER)?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('sim', '✅ Sim'),
          _Opcao('ajustar', '✏️ Ajustar a frase'),
        ],
        desvio: (v, _) => v == 'ajustar' ? 'papel' : null,
      ),
      _Passo(
        'teste2',
        (_) => 'Teste 2: dá para provar esse ID HOJE com uma ação pequena?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('sim', '✅ Sim'),
          _Opcao('ajustar', '✏️ Ajustar a frase'),
        ],
        desvio: (v, _) => v == 'ajustar' ? 'papel' : null,
      ),
      _Passo(
        'principios',
        (_) => 'Princípios que guiam esse ID (escolha ou escreva os seus):',
        _Tipo.multipla,
        opcional: true,
        opcoes: (r) => [for (final p in sug(r).principios) _Opcao(p, p)],
      ),
      _Passo(
        'tracos',
        (_) => 'Traços de caráter desse ID:',
        _Tipo.multipla,
        opcional: true,
        opcoes: (r) => [for (final t in sug(r).tracos) _Opcao(t, t)],
      ),
      _Passo(
        'skills',
        (_) =>
            'Transformar esses traços em habilidades valiosas para desenvolver?',
        _Tipo.escolha,
        mostrar: (r) => ((r['tracos'] as List?) ?? const []).isNotEmpty,
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'habito',
        (_) => 'Qual o primeiro hábito mínimo que prova esse ID todos os dias?',
        _Tipo.texto,
        sugestoes: (r) => [sug(r).habito.$1],
      ),
      _Passo(
        'habitoMin',
        (_) => 'Quantos minutos na versão ideal?',
        _Tipo.numero,
        sugestoes: (r) => {'${sug(r).habito.$2}', '15', '30', '60'}.toList(),
      ),
      _Passo(
        'habitoMini',
        (_) => 'E a versão mínima, para os dias difíceis (minutos)?',
        _Tipo.numero,
        sugestoes: (r) => {'${sug(r).habito.$3}', '2', '5', '10'}.toList(),
      ),
      _Passo(
        'bloco',
        (_) => 'Em que parte do dia?',
        _Tipo.escolha,
        opcoes: (_) => _blocos,
      ),
      _Passo(
        'batalha',
        (_) => 'Primeira batalha vital desse ID (para hoje):',
        _Tipo.texto,
        opcional: true,
        sugestoes: (r) => [sug(r).batalha],
      ),
    ],
    resumo: (r) => [
      '${r['icone'] ?? '🧬'} ${r['nome']}',
      '“${frase(r)}”',
      'Pilar: ${nomePilar(r['pilar'])}',
      if (((r['principios'] as List?) ?? const []).isNotEmpty)
        'Princípios: ${(r['principios'] as List).join(' · ')}',
      if (((r['tracos'] as List?) ?? const []).isNotEmpty)
        'Traços: ${(r['tracos'] as List).join(' · ')}',
      'Hábito: ${r['habito']} (${_fmt(r['habitoMin'] as num?)} min · mínimo ${_fmt(r['habitoMini'] as num?)} min)',
      if (r['batalha'] != null) 'Batalha de hoje: ${r['batalha']}',
    ],
    criar: (ref, r) async {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final reflexoes = [
        if (r['melhor'] != null) '🌟 No meu melhor: ${r['melhor']}',
        if (r['admiro'] != null) '👤 Quem admiro: ${r['admiro']}',
      ];
      final idId = await repo.createIdentidade({
        'titulo': '${r['nome']}',
        'icone': r['icone'] ?? '🧬',
        'descricao': [
          frase(r),
          if (reflexoes.isNotEmpty) '',
          ...reflexoes,
        ].join('\n'),
      });
      final falhas = <String>[];
      Future<void> extra(String rotulo, Future<void> Function() f) async {
        try {
          await f();
        } catch (_) {
          falhas.add(rotulo);
        }
      }

      if (r['proposito'] != null) {
        await extra(
          'propósito',
          () => repo.addRegistro('item', {
            'secao': 'motivacao',
            'texto': r['proposito'],
          }, identityId: idId),
        );
      }
      for (final p in ((r['principios'] as List?) ?? const [])) {
        await extra(
          'princípio "$p"',
          () => repo.addRegistro('item', {
            'secao': 'principio',
            'texto': '$p',
          }, identityId: idId),
        );
      }
      for (final t in ((r['tracos'] as List?) ?? const [])) {
        await extra(
          'traço "$t"',
          () => repo.addRegistro('item', {
            'secao': 'traco',
            'texto': '$t',
          }, identityId: idId),
        );
        if (r['skills'] == 'sim') {
          await extra(
            'habilidade "$t"',
            () => repo.addRegistro('habilidade', {
              'nome': '$t',
              'tipoHabilidade': 'soft',
              'status': 'ativa',
              'pillarId': r['pilar'],
            }, identityId: idId),
          );
        }
      }
      await extra(
        'hábito',
        () => repo.addRegistro('tarefa', {
          'titulo': '${r['habito']}',
          'diaria': true,
          'ativo': true,
          'vital': true,
          'frequenciaSemanal': 7,
          'minutos': (r['habitoMin'] as num?)?.round() ?? 0,
          'versaoMini': (r['habitoMini'] as num?)?.round(),
          'bloco': r['bloco'] ?? 'manha',
          'pillarId': r['pilar'],
        }, identityId: idId),
      );
      if (r['batalha'] != null) {
        await extra(
          'batalha de hoje',
          () => repo.addRegistro('tarefa', {
            'titulo': '${r['batalha']}',
            'vital': true,
            'diaria': false,
            'pillarId': r['pilar'],
            'dataPrevista': _iso(DateTime.now()),
            'primeiroPasso': 'Abrir e dedicar 5 minutos agora.',
          }, identityId: idId),
        );
      }
      return _Resultado(
        '🧬 ${r['nome']} criado! Agora prove: comece pelo hábito mínimo hoje.'
        '${falhas.isEmpty ? '' : '\n\n⚠️ Não consegui salvar: ${falhas.join(', ')}. Complete na página do ID.'}',
        rota: '/alinhamento/ids/$idId',
        rotuloRota: 'Abrir o ID',
      );
    },
  );

  // 🎯 Meta anual
  bool consist(_R r) => r['tipo'] == 'consistencia';
  String unidade(_R r) =>
      consist(r) ? 'dias seguidos' : '${r['unidade'] ?? ''}';
  final meta = _Fluxo(
    chave: 'meta',
    emoji: '🎯',
    titulo: 'Meta anual',
    sub: 'Mensurável · elástica · diversificada',
    intro:
        'Vamos criar uma meta anual. Ela precisa ser mensurável (número e data), elástica (3 níveis) e estar ligada a um pilar.',
    passos: [
      _Passo(
        'titulo',
        (_) =>
            'Qual meta você quer conquistar? Escreva o resultado (ex.: "Publicar 52 vídeos", "Correr 500 km").',
        _Tipo.texto,
        dica: 'Ex.: Publicar 52 vídeos',
        depois: (v, r) => _diaria(r)
            ? [
                '💡 "Todos os dias" é uma meta de 💪 Consistência: ela conta quantos dias SEGUIDOS você cumpre um hábito '
                    '(ex.: 30, 60, 100 dias). O hábito é a ação diária; a meta é a sequência.',
              ]
            : const [],
      ),
      _Passo(
        'pilar',
        (_) => 'Em qual pilar da vida?',
        _Tipo.escolha,
        opcoes: (_) => opPilares,
      ),
      _Passo(
        'tipo',
        (_) => 'Que tipo de meta é?',
        _Tipo.escolha,
        opcoes: (r) => [
          for (final t in [
            ...tipos.where((t) => _diaria(r) && t['chave'] == 'consistencia'),
            ...tipos.where(
              (t) => !(_diaria(r) && t['chave'] == 'consistencia'),
            ),
          ])
            _Opcao(
              '${t['chave']}',
              '${t['emoji']} ${t['titulo']} (nível ${t['nivel']})',
              '${t['definicao']} · ex.: ${t['exemplos']}',
            ),
        ],
      ),
      _Passo(
        'habito',
        (_) => habitos.isEmpty
            ? 'Consistência mede dias seguidos de um hábito, e você ainda não tem hábitos. Vamos criar o hábito primeiro?'
            : 'De qual hábito você vai contar os dias seguidos?',
        _Tipo.escolha,
        mostrar: consist,
        opcoes: (_) => habitos.isEmpty
            ? const [_Opcao('__fluxo:habito', '🔁 Criar o hábito agora')]
            : [
                for (final h in habitos)
                  _Opcao('${h['_id']}', '🔁 ${h['titulo']}'),
              ],
      ),
      _Passo(
        'unidade',
        (_) =>
            'Em que unidade você mede? Toque numa sugestão ou digite a sua na barra abaixo 👇',
        _Tipo.texto,
        mostrar: (r) => !consist(r),
        dica: 'Digite a unidade (ex.: dias, sessões, páginas)',
        sugestoes: (_) => const [
          'dias',
          'vezes',
          'sessões',
          'horas',
          'páginas',
          'livros',
          'vídeos',
          'km',
          'kg',
          'R\$',
          '%',
          'clientes',
        ],
      ),
      _Passo(
        'realista',
        (r) =>
            '🥉 Nível REALISTA: quanto você tem quase certeza de alcançar${consist(r) ? ' (dias seguidos)' : ' (${unidade(r)})'}?',
        _Tipo.numero,
        validar: (v, _) =>
            (_num(v) ?? 0) > 0 ? null : 'Informe um número maior que zero.',
      ),
      _Passo(
        'dificil',
        (_) => '🥈 Nível DIFÍCIL: o que exige esforço de verdade?',
        _Tipo.numero,
        validar: (v, r) => (_num(v) ?? 0) > ((r['realista'] as num?) ?? 0)
            ? null
            : 'O difícil precisa ser maior que o realista (${_fmt(r['realista'] as num?)}).',
      ),
      _Passo(
        'audacioso',
        (_) => '🚀 Nível AUDACIOSO: o sonho grande, quase impossível?',
        _Tipo.numero,
        validar: (v, r) => (_num(v) ?? 0) > ((r['dificil'] as num?) ?? 0)
            ? null
            : 'O audacioso precisa ser maior que o difícil (${_fmt(r['dificil'] as num?)}).',
      ),
      _Passo(
        'fonte',
        (_) => 'Como o progresso vai ser medido?',
        _Tipo.escolha,
        mostrar: (r) => !consist(r),
        opcoes: (_) => [
          for (final f in fontes) _Opcao('${f['chave']}', '${f['titulo']}'),
        ],
      ),
      _Passo(
        'fonteRef',
        (r) => r['fonte'] == 'tarefas_plano'
            ? 'De qual plano de ação?'
            : 'De qual hábito?',
        _Tipo.escolha,
        mostrar: (r) =>
            !consist(r) &&
            ('${r['fonte']}'.startsWith('habito_') ||
                r['fonte'] == 'tarefas_plano'),
        opcoes: (r) => r['fonte'] == 'tarefas_plano'
            ? [
                for (final p in planos)
                  _Opcao('${p['_id']}', '${p['icone'] ?? '✅'} ${p['titulo']}'),
              ]
            : [
                for (final h in habitos)
                  _Opcao('${h['_id']}', '🔁 ${h['titulo']}'),
              ],
      ),
      _Passo(
        'apoia',
        (r) => r['tipo'] == 'resultado'
            ? 'Esse resultado constrói alguma jornada?'
            : 'Essa meta sustenta qual resultado?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (r) =>
            ['processo', 'consistencia', 'resultado'].contains(r['tipo']) &&
            metas.any(
              (m) =>
                  m['tipoMeta'] ==
                  (r['tipo'] == 'resultado' ? 'jornada' : 'resultado'),
            ),
        opcoes: (r) => [
          for (final m in metas.where(
            (m) =>
                m['tipoMeta'] ==
                (r['tipo'] == 'resultado' ? 'jornada' : 'resultado'),
          ))
            _Opcao(
              '${m['_id']}',
              '${r['tipo'] == 'resultado' ? '🧭' : '🏆'} ${m['titulo']}',
            ),
        ],
      ),
      _Passo(
        'visao',
        (_) => 'Ligar a qual visão ou grande sonho?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (r) =>
            visoes.isNotEmpty &&
            (r['tipo'] == 'jornada' || r['tipo'] == 'resultado'),
        opcoes: (_) => [
          for (final v in visoes)
            _Opcao(
              '${v['_id']}',
              '${v['tipo'] == 'grande_sonho' ? '🚀' : '👁'} ${v['titulo']}',
            ),
        ],
      ),
      _Passo(
        'data',
        (_) => 'Até quando?',
        _Tipo.escolha,
        opcoes: (_) => [
          _Opcao('$ano-12-31', '31/12/$ano (fim do ano)'),
          const _Opcao('outra', '📅 Outra data'),
        ],
      ),
      _Passo(
        'dataOutra',
        (_) => 'Qual data? (dd/mm/aaaa)',
        _Tipo.texto,
        mostrar: (r) => r['data'] == 'outra',
        validar: (v, _) =>
            _dataBr(v) == null ? 'Use o formato dd/mm/aaaa.' : null,
      ),
      _Passo(
        'desdobrar',
        (r) =>
            'Quer desdobrar agora? (o alvo ativo é o realista: ${_fmt(r['realista'] as num?)})',
        _Tipo.multipla,
        opcional: true,
        mostrar: (r) => !consist(r),
        opcoes: (r) {
          final a = (r['realista'] as num?) ?? 0;
          return [
            _Opcao(
              'trimestral',
              'Trimestral (÷4 = ${_fmt((a / 4 * 100).round() / 100)})',
            ),
            _Opcao(
              'mensal',
              'Mensal (÷12 = ${_fmt((a / 12 * 100).round() / 100)})',
            ),
            _Opcao(
              'semanal',
              'Semanal (÷48 = ${_fmt((a / 48 * 100).round() / 100)})',
            ),
          ];
        },
      ),
    ],
    resumo: (r) => [
      '🎯 ${r['titulo']}',
      'Pilar: ${nomePilar(r['pilar'])}',
      'Tipo: ${tipos.where((t) => t['chave'] == r['tipo']).map((t) => '${t['emoji']} ${t['titulo']}').firstOrNull ?? '—'}',
      'Níveis: 🥉 ${_fmt(r['realista'] as num?)} · 🥈 ${_fmt(r['dificil'] as num?)} · 🚀 ${_fmt(r['audacioso'] as num?)} ${unidade(r)}',
      if (consist(r)) 'Hábito: ${nomeDe(habitos, r['habito'])}',
      if (!consist(r))
        'Medição: ${fontes.where((f) => f['chave'] == r['fonte']).map((f) => '${f['titulo']}').firstOrNull ?? 'manual'}',
      'Até: ${_br(r['data'] == 'outra' ? _dataBr('${r['dataOutra']}') : '${r['data']}')}',
      if (((r['desdobrar'] as List?) ?? const []).isNotEmpty)
        'Desdobrar: ${(r['desdobrar'] as List).join(', ')}',
    ],
    criar: (ref, r) async {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final data = r['data'] == 'outra'
          ? _dataBr('${r['dataOutra']}')
          : '${r['data']}';
      final res = await repo.plannerAcao('criarMetaAnual', {
        'titulo': '${r['titulo']}',
        'categoriaId': r['pilar'],
        'unidade': unidade(r),
        'realista': '${r['realista']}',
        'dificil': '${r['dificil']}',
        'audacioso': '${r['audacioso']}',
        'dataAlvo': data,
      });
      final metaId = res['id'] as String?;
      if (metaId != null) {
        await repo.plannerAcao('configurarTipoMeta', {
          'id': metaId,
          'tipo': r['tipo'],
          'fonte': consist(r) ? 'habito_checkins' : (r['fonte'] ?? 'manual'),
          'fonteRef': consist(r) ? r['habito'] : r['fonteRef'],
          'apoiaId': r['apoia'],
          if (r['visao'] != null) 'visionId': r['visao'],
        });
        final niveis = ((r['desdobrar'] as List?) ?? const [])
            .map((e) => '$e')
            .toList();
        if (niveis.isNotEmpty) {
          await repo.plannerAcao('desdobrarMeta', {
            'id': metaId,
            'niveis': niveis,
          });
        }
      }
      return const _Resultado(
        '🎯 Meta criada! Ela já aparece no Planner de Metas, no Mapa e nas revisões.',
        rota: '/alinhamento/metas-planner',
        rotuloRota: 'Abrir o Planner de Metas',
      );
    },
  );

  // 🔁 Hábito
  final habito = _Fluxo(
    chave: 'habito',
    emoji: '🔁',
    titulo: 'Hábito',
    sub: 'Consistência que constrói resultados',
    intro:
        'Vamos criar um hábito. Comece pequeno: o importante é a consistência.',
    passos: [
      _Passo(
        'titulo',
        (_) => 'Qual hábito?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Meditar',
          'Treinar',
          'Ler',
          'Beber 2 L de água',
          'Dormir até 23h',
          'Planejar o dia',
        ],
      ),
      _Passo(
        'pilar',
        (_) => 'Quais pilares ele fortalece? (pode selecionar mais de um)',
        _Tipo.multipla,
        opcional: true,
        opcoes: (_) => opPilares,
      ),
      _Passo(
        'meta',
        (_) => 'Ele ajuda alguma meta?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (_) => opMetas.isNotEmpty,
        opcoes: (_) => opMetas,
      ),
      _Passo(
        'dias',
        (_) => 'Em quais dias?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('0,1,2,3,4,5,6', 'Todos os dias'),
          _Opcao('0,1,2,3,4', 'Segunda a sexta'),
          _Opcao('outros', 'Escolher os dias'),
        ],
      ),
      _Passo(
        'diasEscolhidos',
        (_) => 'Escolha os dias:',
        _Tipo.multipla,
        mostrar: (r) => r['dias'] == 'outros',
        opcoes: (_) => [
          for (var i = 0; i < 7; i++) _Opcao('$i', _diasSemana[i]),
        ],
      ),
      _Passo(
        'bloco',
        (_) => 'Em que parte do dia?',
        _Tipo.escolha,
        opcoes: (_) => _blocos,
      ),
      _Passo(
        'horario',
        (_) => 'Horário fixo? (HH:MM)',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['06:30', '07:00', '12:00', '18:00', '21:00'],
        validar: (v, _) =>
            RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(v.trim())
            ? null
            : 'Use o formato HH:MM (ex.: 07:00).',
      ),
      _Passo(
        'minutos',
        (_) => 'Quantos minutos na versão ideal?',
        _Tipo.numero,
        sugestoes: (_) => const ['5', '10', '20', '30', '60'],
      ),
      _Passo(
        'mini',
        (_) => 'Versão mínima para dias difíceis (minutos)?',
        _Tipo.numero,
        opcional: true,
        sugestoes: (_) => const ['1', '2', '5'],
      ),
      _Passo(
        'gatilho',
        (_) => 'Gatilho: "Depois de ___"',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const [
          'acordar',
          'tomar café',
          'escovar os dentes',
          'chegar do trabalho',
        ],
      ),
      _Passo(
        'naoNeg',
        (_) => 'É um NÃO NEGOCIÁVEL (entra primeiro na agenda da semana)?',
        _Tipo.escolha,
        opcoes: (_) => _simNao,
      ),
    ],
    resumo: (r) {
      final dias = r['dias'] == 'outros'
          ? ((r['diasEscolhidos'] as List?) ?? const []).join(',')
          : '${r['dias']}';
      final listaPilares = r['pilar'] is List
          ? (r['pilar'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : (r['pilar'] != null ? ['${r['pilar']}'] : <String>[]);
      return [
        '🔁 ${r['titulo']}${r['naoNeg'] == 'sim' ? ' 💎' : ''}',
        'Dias: ${dias.split(',').where((x) => x.isNotEmpty).map((x) => _diasSemana[int.parse(x)]).join(' ')}',
        '${_blocos.where((b) => b.valor == r['bloco']).map((b) => b.rotulo).firstOrNull ?? ''}${r['horario'] != null ? ' · ${r['horario']}' : ''}',
        '${_fmt(r['minutos'] as num?)} min${r['mini'] != null ? ' · mínimo ${_fmt(r['mini'] as num?)} min' : ''}',
        if (r['gatilho'] != null) 'Depois de ${r['gatilho']}',
        if (listaPilares.isNotEmpty)
          'Pilares: ${listaPilares.map(nomePilar).join(' · ')}',
        if (r['meta'] != null) 'Meta: ${nomeDe(metas, r['meta'])}',
      ];
    },
    criar: (ref, r) async {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final dias = r['dias'] == 'outros'
          ? ((r['diasEscolhidos'] as List?) ?? const []).join(',')
          : '${r['dias']}';
      final listaPilares = r['pilar'] is List
          ? (r['pilar'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : (r['pilar'] != null ? ['${r['pilar']}'] : <String>[]);
      final habId = await repo.addRegistroComId('tarefa', {
        'titulo': '${r['titulo']}',
        'diaria': true,
        'ativo': true,
        'vital': r['naoNeg'] == 'sim',
        'minutos': (r['minutos'] as num?)?.round() ?? 0,
        'versaoMini': (r['mini'] as num?)?.round(),
        'bloco': r['bloco'] ?? 'qualquer',
        'pillarId': listaPilares.firstOrNull,
        if (listaPilares.isNotEmpty) 'pillarIds': listaPilares.join(','),
        'goalId': r['meta'],
        'identityId': ?r['identidade'],
        if (dias.isNotEmpty) 'diasFixos': dias,
        'frequenciaSemanal': dias.isEmpty ? 7 : dias.split(',').length,
        'horario': r['horario'],
        if (r['gatilho'] != null) 'gatilho': 'Depois de ${r['gatilho']}',
      });
      if (habId != null && r['naoNeg'] == 'sim') {
        await repo.acaoDia('marcarNaoNegociavel', {
          'id': habId,
          'naoNegociavel': true,
          'diasFixos': dias,
          'horario': r['horario'],
        });
      }
      return const _Resultado(
        '🔁 Hábito criado! Ele já aparece em Hábitos, no Calendário Vital e na Zona de Ação.',
        rota: '/alinhamento/habitos',
        rotuloRota: 'Abrir Hábitos',
      );
    },
  );

  // ⚡ Plano poderoso (OKR + 12 semanas + Sprint 1 + PDCA)
  final plano = _Fluxo(
    chave: 'plano',
    emoji: '⚡',
    titulo: 'Plano poderoso',
    sub: 'OKR, 12 semanas, backlog, Sprint 1 e PDCA de uma vez',
    intro:
        'Vamos montar um plano poderoso: objetivo, resultados-chave, prazo curto, backlog e a primeira sprint, '
        'tudo de uma vez.',
    passos: [
      _Passo(
        'titulo',
        (_) => 'Qual o nome do plano? (o projeto que vai sair do papel)',
        _Tipo.texto,
        dica: 'Ex.: Lançar o curso online',
      ),
      _Passo(
        'meta',
        (_) => 'Qual meta este plano realiza?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (_) => opMetas.isNotEmpty,
        opcoes: (_) => opMetas,
      ),
      _Passo(
        'pilar',
        (_) => 'Qual pilar ele fortalece?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => opPilares,
      ),
      _Passo(
        'objetivo',
        (r) =>
            'Objetivo (o "O" do OKR): onde você quer chegar com "${r['titulo']}"? Algo inspirador e qualitativo.',
        _Tipo.texto,
        dica: 'Ex.: Ter um produto digital que vende todo dia',
      ),
      _Passo(
        'kr1',
        (_) => 'Resultado-chave 1: o que você vai MEDIR?',
        _Tipo.texto,
        dica: 'Ex.: Vendas do curso',
        sugestoes: (_) => const [
          'Vendas',
          'Clientes ativos',
          'Faturamento (R\$)',
          'Leads captados',
        ],
      ),
      _Passo(
        'kr1Alvo',
        (r) => 'Qual o alvo de "${r['kr1']}" ao fim do plano?',
        _Tipo.numero,
        sugestoes: (_) => const ['10', '50', '100'],
      ),
      _Passo(
        'kr1Unidade',
        (_) => 'Unidade de medida?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['vendas', 'clientes', 'R\$', '%', 'leads'],
      ),
      _Passo(
        'mais',
        (_) => 'Quer um segundo resultado-chave?',
        _Tipo.escolha,
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'kr2',
        (_) => 'Resultado-chave 2: o que mais vai medir?',
        _Tipo.texto,
        mostrar: (r) => r['mais'] == 'sim',
      ),
      _Passo(
        'kr2Alvo',
        (r) => 'Qual o alvo de "${r['kr2']}"?',
        _Tipo.numero,
        mostrar: (r) => r['mais'] == 'sim',
      ),
      _Passo(
        'semanas',
        (_) => 'Em quanto tempo? Prazo curto gera urgência.',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('12', '🗓 12 semanas', 'Um ciclo completo'),
          _Opcao('8', '8 semanas'),
          _Opcao('6', '6 semanas'),
          _Opcao('4', '4 semanas', 'Sprint longa / teste rápido'),
        ],
      ),
      _Passo(
        'sprintDias',
        (_) => 'Sprints de quantos dias?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('7', '1 semana'),
          _Opcao('14', '2 semanas'),
        ],
      ),
      _Passo(
        'backlog',
        (_) =>
            'Liste as primeiras tarefas (backlog). Escreva uma por vez e envie; depois toque em Continuar.',
        _Tipo.multipla,
        livre: true,
        opcional: true,
        opcoes: (_) => const [],
      ),
      _Passo(
        'metaSprint',
        (_) => 'Meta da Sprint 1: o que estará pronto ao fim dela?',
        _Tipo.texto,
        opcional: true,
        dica: 'Ex.: Página de vendas no ar',
      ),
      _Passo(
        'porQueAgora',
        (_) => 'Por que agora? (o que você perde se adiar)',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'problema',
        (_) => 'PDCA · qual problema ou hipótese você quer testar primeiro?',
        _Tipo.texto,
        opcional: true,
        dica: 'Ex.: Ninguém conhece o produto ainda',
      ),
    ],
    resumo: (r) => [
      '⚡ ${r['titulo']}',
      'Objetivo: ${r['objetivo']}',
      'KR1: ${r['kr1']} → ${_fmt(r['kr1Alvo'] as num?)} ${r['kr1Unidade'] ?? ''}'
          .trim(),
      if (r['kr2'] != null) 'KR2: ${r['kr2']} → ${_fmt(r['kr2Alvo'] as num?)}',
      '${r['semanas']} semanas · sprints de ${r['sprintDias']} dias',
      if (((r['backlog'] as List?) ?? const []).isNotEmpty)
        'Backlog: ${(r['backlog'] as List).join(' · ')}',
      if (r['metaSprint'] != null) 'Meta da Sprint 1: ${r['metaSprint']}',
      if (r['meta'] != null) 'Meta: ${nomeDe(metas, r['meta'])}',
      if (r['pilar'] != null) 'Pilar: ${nomePilar(r['pilar'])}',
    ],
    criar: (ref, r) async {
      final res = await ref.read(alinhamentoRepositoryProvider).plannerAcao(
        'criarPlanoPoderoso',
        {
          'titulo': '${r['titulo']}',
          'objetivo': r['objetivo'],
          'goalId': r['meta'],
          'pillarId': r['pilar'],
          'semanas': int.tryParse('${r['semanas']}') ?? 12,
          'sprintDias': int.tryParse('${r['sprintDias']}') ?? 7,
          'keyResults': [
            {
              'titulo': r['kr1'],
              'alvo': r['kr1Alvo'],
              'unidade': r['kr1Unidade'],
            },
            if (r['kr2'] != null) {'titulo': r['kr2'], 'alvo': r['kr2Alvo']},
          ],
          'backlog': [
            for (final b in ((r['backlog'] as List?) ?? const []))
              {'titulo': '$b'},
          ],
          'metaSprint': r['metaSprint'],
          'porQueAgora': r['porQueAgora'],
          'problema': r['problema'],
        },
      );
      final id = res['_id'];
      return _Resultado(
        '⚡ Plano criado com OKR, Sprint 1${r['problema'] != null ? ' e o primeiro ciclo PDCA' : ''}! '
        'Agora faça o check-in semanal dos KRs.',
        rota: id == null ? '/alinhamento/planner' : '/alinhamento/planner/$id',
        rotuloRota: 'Abrir o plano',
      );
    },
  );

  // 🛡️ Anti-Hábito / Mau Hábito
  final antihabito = _Fluxo(
    chave: 'antihabito',
    emoji: '🛡️',
    titulo: 'Anti-Hábito',
    sub: 'Eliminar vícios e manter dias limpos',
    intro:
        'Vamos cadastrar um Anti-Hábito para quebrar padrões indesejados. Cada dia que você resistir conta na sua corrente semanal!',
    passos: [
      _Passo(
        'titulo',
        (_) => 'Qual comportamento ou vício você quer eliminar?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Fumar',
          'Procrastinar nas redes sociais',
          'Açúcar / Doces em excesso',
          'Dormir tarde',
          'Reclamar',
        ],
      ),
      _Passo(
        'gatilhoRecaida',
        (_) => 'Qual é o gatilho que te faz ter vontade de recair?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Tédio à noite',
          'Estresse no trabalho',
          'Celular na cama ao acordar',
          'Ansiedade',
        ],
      ),
      _Passo(
        'comoEvitar',
        (_) => 'Qual é o seu plano de defesa / estratégia para evitar?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Deixar o celular em outro cômodo',
          'Beber um copo grande de água',
          'Respirar fundo 2 minutos',
          'Fazer 10 flexões',
        ],
      ),
      _Passo(
        'pilar',
        (_) => 'Qual pilar esse anti-hábito protege?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => opPilares,
      ),
    ],
    resumo: (r) => [
      '🛡️ Anti-hábito: ${r['titulo']}',
      if (r['gatilhoRecaida'] != null) '⚠️ Gatilho: ${r['gatilhoRecaida']}',
      if (r['comoEvitar'] != null) '🛡️ Defesa: ${r['comoEvitar']}',
      if (r['pilar'] != null) 'Pilar: ${nomePilar(r['pilar'])}',
      'Frequência: Todos os dias · Monitorado na Corrente Semanal',
    ],
    criar: (ref, r) async {
      await ref.read(alinhamentoRepositoryProvider).addRegistro('tarefa', {
        'titulo': r['titulo'],
        'diaria': true,
        'mauHabito': true,
        'ativo': true,
        'vital': false,
        'diasFixos': '0,1,2,3,4,5,6',
        'frequenciaSemanal': 7,
        'gatilhoRecaida': r['gatilhoRecaida'],
        'comoEvitar': r['comoEvitar'],
        'pillarId': r['pilar'],
      });
      ref.invalidate(habitosProvider);
      return const _Resultado(
        '🛡️ Anti-hábito criado! Agora registre seus dias limpos para manter sua corrente inquebrável.',
        rota: '/alinhamento/habitos',
        rotuloRota: 'Abrir Hábitos',
      );
    },
  );

  // ✨ Nova Visão (Vision Board)
  final visao = _Fluxo(
    chave: 'visao',
    emoji: '✨',
    titulo: 'Nova visão',
    sub: 'Identidade, Estilo de Vida ou Grande Sonho no Vision Board',
    intro:
        'Vamos cadastrar uma nova visão no seu Vision Board! Responda às perguntas rápidas abaixo (você pode pular as opcionais e adicionar fotos depois).',
    passos: [
      _Passo(
        'tipo',
        (_) => 'Qual é o tipo desta visão?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('grande_sonho', '🚀 Grande Sonho', 'Marcos épicos, realizações e conquistas'),
          _Opcao('pilar', '🌍 Estilo de Vida', 'Como quero viver no dia a dia'),
          _Opcao('id_pessoal', '🧬 Identidade', 'Quem eu quero me tornar'),
        ],
      ),
      _Passo(
        'titulo',
        (_) => 'Qual é o título da sua visão ou grande sonho?',
        _Tipo.texto,
        dica: 'Ex.: Minha Casa Moderna, Civic G10, Liberdade Geográfica',
      ),
      _Passo(
        'descricaoVivida',
        (_) => 'Descreva sua visão em 1ª pessoa no presente, como se já fosse realidade hoje:',
        _Tipo.texto,
        opcional: true,
        dica: 'Ex.: Eu começo meu dia no meu próprio ritmo...',
      ),
      _Passo(
        'categoria',
        (_) => 'Qual a categoria / área da vida?',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) => r['tipo'] == 'grande_sonho',
        sugestoes: (_) => const [
          'Conquista material',
          'Profissional',
          'Financeiro',
          'Pessoal',
          'Saúde',
          'Família',
          'Viagem',
          'Contribuição',
        ],
      ),
      _Passo(
        'prioridade',
        (_) => 'Qual a prioridade deste Grande Sonho?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (r) => r['tipo'] == 'grande_sonho',
        opcoes: (_) => const [
          _Opcao('alta', '🔴 Alta'),
          _Opcao('media', '🟡 Média'),
          _Opcao('baixa', '🟢 Baixa'),
        ],
      ),
      _Passo(
        'pilar',
        (_) => 'Conectar a qual pilar da vida?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (_) => opPilares.isNotEmpty,
        opcoes: (_) => opPilares,
      ),
      _Passo(
        'icone',
        (_) => 'Escolha um ícone para representar essa visão:',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => const [
          _Opcao('🚀', '🚀'),
          _Opcao('🏆', '🏆'),
          _Opcao('🏠', '🏠'),
          _Opcao('🚗', '🚗'),
          _Opcao('🏍️', '🏍️'),
          _Opcao('💻', '💻'),
          _Opcao('🌍', '🌍'),
          _Opcao('🧬', '🧬'),
          _Opcao('💎', '💎'),
          _Opcao('✨', '✨'),
        ],
      ),
      _Passo(
        'dataAlvo',
        (_) => 'Até quando pretende realizar?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => [
          _Opcao('$ano-12-31', '31/12/$ano'),
          _Opcao('${ano + 1}-12-31', '31/12/${ano + 1}'),
          _Opcao('${ano + 2}-12-31', '31/12/${ano + 2}'),
          const _Opcao('outra', '📅 Outra data'),
        ],
      ),
      _Passo(
        'dataAlvoOutra',
        (_) => 'Qual a data alvo? (dd/mm/aaaa)',
        _Tipo.texto,
        mostrar: (r) => r['dataAlvo'] == 'outra',
        validar: (v, _) => _dataBr(v) == null ? 'Use o formato dd/mm/aaaa.' : null,
      ),
    ],
    resumo: (r) {
      final tipoLabel = switch (r['tipo']) {
        'id_pessoal' => '🧬 Identidade',
        'pilar' => '🌍 Estilo de Vida',
        _ => '🚀 Grande Sonho',
      };
      final dataFinal = r['dataAlvo'] == 'outra'
          ? _dataBr('${r['dataAlvoOutra']}')
          : r['dataAlvo'] as String?;
      return [
        '${r['icone'] ?? '✨'} ${r['titulo']}',
        'Tipo: $tipoLabel',
        if (r['categoria'] != null) 'Categoria: ${r['categoria']}',
        if (r['prioridade'] != null) 'Prioridade: ${r['prioridade']}',
        if (r['descricaoVivida'] != null) '“${r['descricaoVivida']}”',
        if (r['pilar'] != null) 'Pilar: ${nomePilar(r['pilar'])}',
        if (dataFinal != null) 'Alvo: ${_br(dataFinal)}',
      ];
    },
    criar: (ref, r) async {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final dataFinal = r['dataAlvo'] == 'outra'
          ? _dataBr('${r['dataAlvoOutra']}')
          : r['dataAlvo'] as String?;
      final tipo = (r['tipo'] as String?) ?? 'grande_sonho';
      final idCriado = await repo.createVisao({
        'titulo': '${r['titulo']}'.trim(),
        'tipo': tipo,
        if (r['descricaoVivida'] != null) 'descricaoVivida': '${r['descricaoVivida']}'.trim(),
        if (r['categoria'] != null) 'categoria': '${r['categoria']}'.trim(),
        if (r['prioridade'] != null) 'prioridade': r['prioridade'],
        if (r['pilar'] != null) 'pillarId': r['pilar'],
        if (r['icone'] != null) 'icone': r['icone'],
        'ativa': true,
        'dataInsight': _iso(DateTime.now()),
        if (dataFinal != null) 'dataAlvo': dataFinal,
      });
      ref.invalidate(visionBoardProvider);
      ref.invalidate(zonaAlinhamentoProvider);
      return _Resultado(
        '✨ Visão "${r['titulo']}" criada com sucesso no seu Vision Board!',
        rota: '/alinhamento/visoes/$idCriado',
        rotuloRota: 'Abrir visão',
      );
    },
  );

  return {
    'visao': visao,
    'id': id,
    'meta': meta,
    'habito': habito,
    'antihabito': antihabito,
    'plano': plano,
  };
}
