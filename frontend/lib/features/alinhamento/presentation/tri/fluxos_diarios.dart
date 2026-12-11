part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosDiarios() {
  final checkinDia = _Fluxo(
    chave: 'checkin_dia',
    emoji: '📅',
    titulo: 'Check-in do Dia',
    sub: 'Mente e sono com o TRI',
    intro:
        'Vamos cuidar da sua mente e do seu sono. O foco vem do planejamento da semana.',
    passos: [
      _Passo(
        '_pendenciaDiaAnterior',
        (r) =>
            '⚠️ O dia anterior (${r['_diaAnteriorBr'] ?? 'ontem'}) ainda não foi fechado!\n\nPara manter seu alinhamento e consistência, você precisa fechar o dia anterior antes de abrir um novo dia.',
        _Tipo.escolha,
        mostrar: (r) => r['_diaAnteriorPendente'] == true,
        opcoes: (r) => [
          _Opcao(
            'fechar_agora',
            '🌙 Fechar dia anterior agora (${r['_diaAnteriorBr'] ?? 'ontem'})',
            'Registrar fechamento de ontem e depois abrir o novo dia',
          ),
          const _Opcao(
            'abrir_mesmo_assim',
            '⚡ Abrir novo dia mesmo assim',
            'Exceção: prosseguir sem fechar o dia anterior',
          ),
        ],
      ),
      _Passo(
        'comoMeSinto',
        (_) => 'Como você se sente neste dia?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('5', '🤩 Excelente'),
          _Opcao('4', '🙂 Bem'),
          _Opcao('3', '😐 Ok'),
          _Opcao('2', '😕 Mal'),
          _Opcao('1', '😞 Péssimo'),
        ],
      ),
      _Passo(
        'mindset',
        (_) => 'Qual é o seu mindset de performance?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const [
          'Foco no que controlo',
          'Consistência vence intensidade',
          'Disciplina é liberdade',
        ],
      ),
      _Passo(
        'horaDormi',
        (_) => 'Que horas você dormiu? Use HH:MM, por exemplo 23:00.',
        _Tipo.texto,
        opcional: true,
        validar: (v, _) => _validarHoraDia(v),
      ),
      _Passo(
        'horaAcordei',
        (_) => 'Que horas você acordou? Use HH:MM, por exemplo 07:00.',
        _Tipo.texto,
        opcional: true,
        validar: (v, _) => _validarHoraDia(v),
      ),
      _Passo(
        'horasSono',
        (_) =>
            'Quantas horas dormiu? Vou usar esse valor se os horários não estiverem completos.',
        _Tipo.numero,
        opcional: true,
        mostrar: (r) => r['horaDormi'] == null || r['horaAcordei'] == null,
        validar: (v, _) => _num(v) == null || _num(v)! <= 0 || _num(v)! > 24
            ? 'Informe de 0 a 24 horas, acima de zero.'
            : null,
        sugestoes: (_) => const ['6', '7', '7.5', '8'],
      ),
      _Passo(
        'detalhes',
        (_) => 'Quer acrescentar detalhes ao check-in?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('nao', 'Só o essencial'),
          _Opcao('sim', 'Adicionar detalhes'),
        ],
      ),
      _Passo(
        'observacoesSono',
        (_) => 'Como foi seu sono? Alguma observação?',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
      ),
      _Passo(
        'sonho',
        (_) => 'Lembra de algum sonho? Conte para mim.',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
      ),
      _Passo(
        'exercicioMin',
        (_) => 'Quantos minutos de exercício fez?',
        _Tipo.numero,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
        validar: (v, _) => _num(v) == null || _num(v)! < 0 || _num(v)! > 1440
            ? 'Informe de 0 a 1440 minutos.'
            : null,
      ),
      _Passo(
        'descanso',
        (_) => 'Descansou de verdade neste dia?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
        opcoes: (_) => _simNao,
      ),
      _Passo(
        'autocuidado',
        (_) => 'Fez algo só por você?',
        _Tipo.escolha,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
        opcoes: (_) => _simNao,
      ),
    ],
    resumo: (r) => [
      '📅 Check-in de ${_br(r['dia'] as String?)}',
      'Sentimento: ${r['comoMeSinto']}/5',
      'Foco da semana: ${r['focoSemana'] ?? 'defina no planejamento semanal'}',
      if (r['mindset'] != null) 'Mindset: ${r['mindset']}',
      if (r['horaDormi'] != null) 'Dormi às ${r['horaDormi']}',
      if (r['horaAcordei'] != null) 'Acordei às ${r['horaAcordei']}',
      if (r['horasSono'] != null) 'Sono: ${_fmt(r['horasSono'] as num?)} horas',
      if (r['observacoesSono'] != null) 'Sono: ${r['observacoesSono']}',
      if (r['sonho'] != null) 'Sonho: ${r['sonho']}',
      if (r['exercicioMin'] != null)
        'Exercício: ${_fmt(r['exercicioMin'] as num?)} min',
      for (final campo in ['descanso', 'autocuidado'])
        if (r[campo] != null) '$campo: ${r[campo] == 'sim' ? 'Sim' : 'Não'}',
      if (r['garrafas'] != null) 'Água: ${r['garrafas']} garrafa(s)',
    ],
    criar: (ref, r) async {
      final dia = r['dia'] as String? ?? _iso(DateTime.now());
      final sonoH = (r['horasSono'] as num?)?.toDouble();
      await ref.read(alinhamentoRepositoryProvider).salvarDia({
        'dia': dia,
        for (final campo in [
          'mindset',
          'horaDormi',
          'horaAcordei',
          'observacoesSono',
          'sonho',
        ])
          if (r[campo] != null) campo: r[campo],
        if (r['comoMeSinto'] != null)
          'comoMeSinto': int.parse('${r['comoMeSinto']}'),
        if (r['_sonoManual'] == true && sonoH != null)
          'minutosSonoManual': (sonoH * 60).round()
        else if (r['horaDormi'] != null && r['horaAcordei'] != null)
          'minutosSonoManual': null
        else if (sonoH != null)
          'minutosSonoManual': (sonoH * 60).round(),
        if (r['garrafas'] != null)
          'garrafas': _num('${r['garrafas']}')?.toInt(),
        if (r['treinar'] != null) 'treinar': r['treinar'] == 'sim',
        if (r['dieta'] != null) 'dieta': r['dieta'] == 'sim',
      });
      if (['exercicioMin', 'descanso', 'autocuidado'].any(r.containsKey)) {
        await ref.read(alinhamentoRepositoryProvider).salvarCheckinDia({
          'dia': dia,
          if (r['exercicioMin'] != null)
            'exercicioMin': (r['exercicioMin'] as num).toInt(),
          for (final campo in ['descanso', 'autocuidado'])
            if (r[campo] != null) campo: r[campo] == 'sim',
        });
      }
      _invalidarRegistrosTri(ref, dia);
      return _Resultado(
        '📅 Check-in salvo pelo TRI.',
        rota: '/alinhamento/dias/$dia',
        rotuloRota: 'Ver o dia',
      );
    },
  );

  final fechamentoDia = _Fluxo(
    chave: 'fechamento_dia',
    emoji: '🌙',
    titulo: 'Fechamento do Dia',
    sub: 'Avalie o dia e prepare o amanhã',
    intro:
        'Vamos fechar o dia: disciplina, produtividade, vitórias e o Vital 3 de amanhã.',
    passos: [
      for (final campo in ['disciplina', 'produtividade'])
        _Passo(
          campo,
          (_) => campo == 'disciplina'
              ? 'Como foi sua disciplina hoje (1–5)?'
              : 'Como foi sua produtividade hoje (1–5)?',
          _Tipo.escolha,
          opcoes: (_) => [for (var i = 1; i <= 5; i++) _Opcao('$i', '$i/5')],
        ),
      _Passo(
        'funcionou',
        (_) => 'Quais foram suas vitórias? O que funcionou hoje?',
        _Tipo.texto,
      ),
      _Passo(
        'nota',
        (_) => 'Que nota você dá ao dia (1–5)?',
        _Tipo.escolha,
        opcoes: (_) => [for (var i = 1; i <= 5; i++) _Opcao('$i', '⭐ $i/5')],
      ),
      _Passo(
        'detalhes',
        (_) => 'Quer refletir um pouco mais?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('nao', 'Só o essencial'),
          _Opcao('sim', 'Adicionar reflexão'),
        ],
      ),
      _Passo(
        'melhorar',
        (_) => 'O que você quer melhorar?',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
      ),
      _Passo(
        'insight',
        (_) => 'Qual aprendizado ou insight quer guardar?',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) => r['detalhes'] == 'sim',
      ),
      for (final (campo, pergunta) in [
        ('autonomia', 'Agiu com autonomia hoje?'),
        ('aprendi', 'Aprendeu algo ou desenvolveu uma habilidade?'),
        ('contribui', 'Contribuiu para alguém ou para algo maior?'),
      ])
        _Passo(
          campo,
          (_) => pergunta,
          _Tipo.escolha,
          opcional: true,
          mostrar: (r) => r['detalhes'] == 'sim',
          opcoes: (_) => _simNao,
        ),
      _Passo(
        'planejarAmanha',
        (_) => 'Quer preparar as batalhas de amanhã?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('nao', 'Concluir agora'),
          _Opcao('sim', 'Planejar amanhã'),
        ],
      ),
      _Passo(
        'vital3Ids',
        (_) => 'Escolha até 3 batalhas para amanhã.',
        _Tipo.multipla,
        opcional: true,
        mostrar: (r) =>
            r['planejarAmanha'] == 'sim' &&
            ((r['candidatas'] as List?) ?? const []).isNotEmpty,
        opcoes: (r) => [
          for (final c in _maps(r['candidatas']))
            _Opcao('${c['id']}', '${c['titulo']}'),
        ],
      ),
      _Passo(
        'nova',
        (_) => 'Quer acrescentar uma nova batalha para amanhã?',
        _Tipo.texto,
        opcional: true,
        mostrar: (r) =>
            r['planejarAmanha'] == 'sim' &&
            ((r['vital3Ids'] as List?) ?? const []).length < 3,
      ),
    ],
    resumo: (r) => [
      '🌙 Fechamento de ${_br(r['dia'] as String?)}',
      'Disciplina: ${r['disciplina']}/5 · Produtividade: ${r['produtividade']}/5',
      'Vitórias: ${r['funcionou']}',
      if (r['melhorar'] != null) 'Melhorar: ${r['melhorar']}',
      if (r['insight'] != null) 'Insight: ${r['insight']}',
      'Nota: ${r['nota']}/5',
      for (final campo in ['autonomia', 'aprendi', 'contribui'])
        if (r[campo] != null) '$campo: ${r[campo] == 'sim' ? 'Sim' : 'Não'}',
      for (final c in _maps(r['candidatas']))
        if (((r['vital3Ids'] as List?) ?? const []).contains(c['id']))
          'Amanhã: ${c['titulo']}',
      if (r['nova'] != null) 'Nova batalha: ${r['nova']}',
    ],
    criar: (ref, r) async {
      final dia = r['dia'] as String? ?? _iso(DateTime.now());
      final hoje = _iso(DateTime.now());
      if (dia.compareTo(hoje) > 0) {
        throw Exception('Não é possível fechar um dia futuro.');
      }
      final ids = ((r['vital3Ids'] as List?) ?? const []).cast<String>();
      if (ids.length + (r['nova'] == null ? 0 : 1) > 3) {
        throw Exception('Escolha no máximo 3 batalhas para amanhã.');
      }
      final repo = ref.read(alinhamentoRepositoryProvider);
      await repo.salvarDia({
        'dia': dia,
        'disciplina': int.parse('${r['disciplina']}'),
        'produtividade': int.parse('${r['produtividade']}'),
      });
      await repo.salvarFechamento({
        'dia': dia,
        'funcionou': r['funcionou'],
        for (final campo in ['melhorar', 'insight'])
          if (r.containsKey(campo)) campo: r[campo],
        'nota': int.parse('${r['nota']}'),
        for (final campo in ['autonomia', 'aprendi', 'contribui'])
          if (r[campo] != null) campo: r[campo] == 'sim',
        if (r.containsKey('vital3Ids')) 'vital3Ids': ids,
        if (r['nova'] != null) 'novas': [r['nova']],
      });
      _invalidarRegistrosTri(ref, dia);
      final msg = dia == hoje
          ? '🌙 Fechamento de hoje salvo pelo TRI.'
          : '🌙 Fechamento do dia ${_br(dia)} salvo com sucesso! Agora você pode abrir o novo dia.';
      return _Resultado(
        msg,
        rota: '/alinhamento/dias/$dia',
        rotuloRota: 'Ver o dia',
      );
    },
  );

  return {'checkin_dia': checkinDia, 'fechamento_dia': fechamentoDia};
}
