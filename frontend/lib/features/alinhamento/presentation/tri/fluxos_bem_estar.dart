part of '../assistente_bot.dart';

String? _validarQuantidadeTri(String valor, int maximo) {
  final numero = _num(valor);
  return numero == null ||
          numero < 1 ||
          numero > maximo ||
          numero != numero.round()
      ? 'Informe um número inteiro de 1 a $maximo.'
      : null;
}

String _nomeRegistroTri(dynamic itens, dynamic id, String campo) =>
    _maps(itens)
        .where((x) => (x['id'] ?? x['_id']) == id)
        .firstOrNull?[campo]
        ?.toString() ??
    '';

/// "família, saúde; trabalho" → ['família', 'saúde', 'trabalho'].
List<String> _itensGratidaoTri(String texto) => [
  for (final t in texto.split(RegExp(r'[,;\n]')))
    if (t.trim().isNotEmpty) t.trim(),
];

Map<String, _Fluxo> _fluxosBemEstar(Map<String, dynamic> d) {
  final habitos = _maps(
    d['habitos'],
  ).where((h) => h['mauHabito'] != true && h['mau_habito'] != true).toList();
  return {
    'agua': _Fluxo(
      chave: 'agua',
      emoji: '💧',
      titulo: 'Adicionar garrafas',
      sub: 'Somar água bebida ao dia',
      intro: 'Vamos registrar sua água.',
      passos: [
        _Passo(
          'quantidade',
          (_) => 'Quantas garrafas você bebeu agora?',
          _Tipo.numero,
          sugestoes: (_) => const ['1', '2', '3'],
          validar: (v, _) => _validarQuantidadeTri(v, 40),
        ),
      ],
      resumo: (r) => [
        '💧 Adicionar ${_fmt(r['quantidade'] as num?)} garrafa(s)',
        'Dia: ${_br(r['dia'] as String?)}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final dia = r['dia'] as String;
        final registro = await repo.getDia(dia);
        final total =
            (registro.intDe('garrafas') ?? 0) +
            (r['quantidade'] as num).toInt();
        if (total > 40) {
          throw Exception('O dia comporta no máximo 40 garrafas.');
        }
        await repo.salvarDia({'dia': dia, 'garrafas': total});
        _invalidarRegistrosTri(ref, dia);
        return _Resultado(
          '💧 Água registrada. Total do dia: $total garrafa(s).',
          rota: '/alinhamento/dias/$dia',
          rotuloRota: 'Ver o dia',
        );
      },
    ),
    'refeicao': _Fluxo(
      chave: 'refeicao',
      emoji: '🍽️',
      titulo: 'Registrar refeição',
      sub: 'Registrar o que você comeu',
      intro: 'Vamos registrar uma refeição neste dia.',
      passos: [
        _Passo(
          'refeicaoId',
          (_) => 'Qual refeição você comeu?',
          _Tipo.escolha,
          mostrar: (r) => _maps(r['refeicoesDisponiveis']).isNotEmpty,
          opcoes: (r) => [
            for (final item in _maps(r['refeicoesDisponiveis']))
              _Opcao(item['id'].toString(), item['nome'].toString()),
            const _Opcao('nova', '➕ Nova refeição'),
          ],
        ),
        _Passo(
          'nome',
          (_) => 'O que você comeu?',
          _Tipo.texto,
          mostrar: (r) => r['refeicaoId'] == null || r['refeicaoId'] == 'nova',
          validar: (v, _) => v.length > 160 ? 'Use até 160 caracteres.' : null,
        ),
        _Passo(
          'saudavel',
          (_) => 'Foi uma refeição saudável?',
          _Tipo.escolha,
          mostrar: (r) => r['refeicaoId'] == null || r['refeicaoId'] == 'nova',
          opcoes: (_) => _simNao,
        ),
      ],
      resumo: (r) => [
        '🍽️ ${r['nome'] as String? ?? _nomeRegistroTri(r['refeicoesDisponiveis'], r['refeicaoId'], 'nome')}',
        if (r['saudavel'] != null)
          'Saudável: ${r['saudavel'] == 'sim' ? 'Sim' : 'Não'}',
        'Dia: ${_br(r['dia'] as String?)}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final dia = r['dia'] as String;
        var id = r['refeicaoId'] as String?;
        if (id == null || id == 'nova') {
          id = r['_refeicaoCriadaId'] as String?;
          if (id == null) {
            id = await repo.criarRefeicaoTri({
              'nome': r['nome'],
              'tipo': 'receita',
              'saudavel': r['saudavel'] == 'sim',
              'icone': '🍽️',
            });
            r['_refeicaoCriadaId'] = id;
          }
        }
        await repo.marcarRefeicaoDia(id, dia: dia, marcado: true);
        ref.invalidate(refeicoesProvider);
        _invalidarRegistrosTri(ref, dia);
        return _Resultado(
          '🍽️ Refeição registrada.',
          rota: '/alinhamento/dias/$dia',
          rotuloRota: 'Ver o dia',
        );
      },
    ),
    'treino': _Fluxo(
      chave: 'treino',
      emoji: '🏋️',
      titulo: 'Registrar treino',
      sub: 'Atividade e minutos de treino',
      intro: 'Qual treino você fez?',
      passos: [
        _Passo(
          'treino',
          (_) => 'Qual atividade você fez?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Musculação',
            'Corrida',
            'Caminhada',
            'Alongamento',
          ],
        ),
        _Passo(
          'minutos',
          (_) => 'Quantos minutos durou?',
          _Tipo.numero,
          sugestoes: (_) => const ['15', '30', '45', '60'],
          validar: (v, _) => _validarQuantidadeTri(v, 1440),
        ),
      ],
      resumo: (r) => [
        '🏋️ ${r['treino']} · ${_fmt(r['minutos'] as num?)} min',
        'Dia: ${_br(r['dia'] as String?)}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final dia = r['dia'] as String;
        final registro = await repo.getDia(dia);
        final minutos =
            (registro.intDe('treinoMin') ??
                registro.corridasDia?.minutos ??
                0) +
            (r['minutos'] as num).toInt();
        if (minutos > 1440) {
          throw Exception('O total do treino excede os minutos de um dia.');
        }
        final anterior = registro.textoDe('treinos')?.trim() ?? '';
        await repo.salvarDia({
          'dia': dia,
          'treinar': true,
          'treinoMin': minutos,
          'treinos': [
            if (anterior.isNotEmpty) anterior,
            '${r['treino']} · ${_fmt(r['minutos'] as num?)} min',
          ].join('\n'),
        });
        _invalidarRegistrosTri(ref, dia);
        return _Resultado(
          '🏋️ Treino registrado.',
          rota: '/alinhamento/dias/$dia',
          rotuloRota: 'Ver o dia',
        );
      },
    ),
    'gratidao': _Fluxo(
      chave: 'gratidao',
      emoji: '🙏',
      titulo: 'Diário de Gratidão',
      sub: 'Registrar pelo que você é grato',
      intro: 'Pelo que você é grato neste dia?',
      passos: [
        _Passo(
          'gratidaoId',
          (_) => 'Escolha uma gratidão ou escreva uma nova.',
          _Tipo.escolha,
          mostrar: (r) => _maps(r['gratidoesDisponiveis']).isNotEmpty,
          opcoes: (r) => [
            for (final item in _maps(r['gratidoesDisponiveis']))
              _Opcao(item['id'].toString(), item['titulo'].toString()),
            const _Opcao('nova', '➕ Nova gratidão'),
          ],
        ),
        _Passo(
          'titulo',
          (_) => 'Pelo que você é grato? Pode listar várias, separadas por vírgula.',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Minha família',
            'Minha saúde',
            'Meu trabalho',
            'Por mais um dia de vida',
          ],
          mostrar: (r) => r['gratidaoId'] == null || r['gratidaoId'] == 'nova',
          validar: (v, _) => v.length > 400 ? 'Use até 400 caracteres.' : null,
        ),
      ],
      resumo: (r) => [
        if (r['titulo'] is String)
          for (final t in _itensGratidaoTri(r['titulo'] as String)) '🙏 $t'
        else
          '🙏 ${_nomeRegistroTri(r['gratidoesDisponiveis'], r['gratidaoId'], 'titulo')}',
        'Dia: ${_br(r['dia'] as String?)}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final dia = r['dia'] as String;
        final id = r['gratidaoId'] as String?;
        if (id == null || id == 'nova') {
          for (final t in _itensGratidaoTri(r['titulo'] as String)) {
            await repo.salvarGratidao({'titulo': t, 'icone': '🙏', 'dia': dia});
          }
        } else {
          await repo.marcarGratidaoDia(id, dia: dia, marcado: true);
        }
        ref.invalidate(gratidaoProvider);
        ref.invalidate(gratidaoDetalheProvider);
        _invalidarRegistrosTri(ref, dia);
        return const _Resultado(
          '🙏 Gratidão registrada.',
          rota: '/alinhamento/gratidao',
          rotuloRota: 'Ver diário',
        );
      },
    ),
    'meditacao': _Fluxo(
      chave: 'meditacao',
      emoji: '🧘',
      titulo: 'Meditação',
      sub: 'Registrar uma sessão de meditação',
      intro: 'Vamos registrar sua meditação.',
      passos: [
        _Passo(
          'periodo',
          (_) => 'Em qual período você meditou?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('manha', '☀️ Manhã'),
            _Opcao('noite', '🌙 Noite'),
          ],
        ),
        _Passo(
          'minutos',
          (_) => 'Por quantos minutos?',
          _Tipo.numero,
          sugestoes: (_) => const ['5', '10', '15', '20'],
          validar: (v, _) => _validarQuantidadeTri(v, 1440),
        ),
      ],
      resumo: (r) => [
        '🧘 ${r['periodo'] == 'manha' ? 'Manhã' : 'Noite'} · ${_fmt(r['minutos'] as num?)} min',
        'Dia: ${_br(r['dia'] as String?)}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final dia = r['dia'] as String;
        final registro = await repo.getDia(dia);
        final minutos =
            (registro.intDe('meditacaoMin') ?? 0) +
            (r['minutos'] as num).toInt();
        if (minutos > 1440) {
          throw Exception('O total da meditação excede os minutos de um dia.');
        }
        await repo.salvarDia({
          'dia': dia,
          'meditacaoMin': minutos,
          r['periodo'] == 'manha' ? 'meditacaoManha' : 'meditacaoNoite': true,
        });
        _invalidarRegistrosTri(ref, dia);
        return _Resultado(
          '🧘 Meditação registrada.',
          rota: '/alinhamento/dias/$dia',
          rotuloRota: 'Ver o dia',
        );
      },
    ),
    'registrar_habito': _Fluxo(
      chave: 'registrar_habito',
      emoji: '✅',
      titulo: 'Marcar hábito de hoje',
      sub: 'Registrar um hábito já cadastrado',
      intro: 'Vamos marcar um hábito como feito hoje.',
      passos: [
        _Passo(
          'habitoId',
          (_) => 'Qual hábito você realizou hoje?',
          _Tipo.escolha,
          opcoes: (_) => [
            if (habitos.isEmpty)
              const _Opcao('__fluxo:habito', 'Criar meu primeiro hábito'),
            for (final h in _maps(d['habitos']))
              _Opcao((h['_id'] ?? h['id']).toString(), h['titulo'].toString()),
          ],
        ),
        _Passo(
          'modo',
          (_) => 'Fez a versão completa ou a versão mínima?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('completa', 'Versão completa'),
            _Opcao('mini', 'Versão mínima'),
          ],
        ),
      ],
      resumo: (r) => [
        '✅ ${_nomeRegistroTri(d['habitos'], r['habitoId'], 'titulo')}',
        r['modo'] == 'mini' ? 'Versão mínima' : 'Versão completa',
        'Dia: hoje',
      ],
      criar: (ref, r) async {
        if (r['dia'] != _iso(DateTime.now())) {
          throw Exception('Reabra o registro para marcar o hábito de hoje.');
        }
        final recompensa = await ref
            .read(alinhamentoRepositoryProvider)
            .marcarHoje(
              r['habitoId'] as String,
              true,
              mini: r['modo'] == 'mini',
            );
        ref.invalidate(habitosProvider);
        _invalidarRegistrosTri(ref, r['dia'] as String);
        return _Resultado(
          '✅ Hábito registrado.${recompensa == null ? '' : '\n🎁 $recompensa'}',
          rota: '/alinhamento/habitos',
          rotuloRota: 'Ver hábitos',
        );
      },
    ),
  };
}
