part of '../assistente_bot.dart';

/// Novo pilar da vida: nasce pelo Tri (a tela de formulário só edita).
_Fluxo _fluxoPilar() {
  String? rotuloForca(dynamic api) => ForcaPilar.values
      .where((f) => f.api == api)
      .map((f) => '${f.emoji} ${f.label} · ${f.pilar}')
      .firstOrNull;
  String? rotuloNivel(dynamic nivel) => kNiveisPiramide
      .where((n) => n.nivel.toString() == '$nivel')
      .map((n) => '${n.emoji} ${n.nivel}. ${n.titulo}')
      .firstOrNull;

  return _Fluxo(
    chave: 'pilar',
    emoji: '🏛️',
    titulo: 'Novo pilar',
    sub: 'Uma área que sustenta a sua vida',
    intro: 'Vamos criar um pilar da sua vida.',
    passos: [
      _Passo(
        'titulo',
        (_) => 'Qual o nome do pilar?',
        _Tipo.texto,
        sugestoes: (_) => const [
          'Saúde',
          'Família',
          'Carreira',
          'Finanças',
          'Espiritualidade',
          'Lazer',
        ],
        dica: 'Ex.: Bem-estar',
      ),
      _Passo(
        'motivacao',
        (_) => 'Em uma frase: por que você cuida deste pilar?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'porque',
        (_) =>
            'Por que esse pilar é tão importante de ser preservado em sua vida?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'forca',
        (_) => 'Qual força interna este pilar alimenta?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => [
          for (final f in ForcaPilar.values)
            _Opcao(f.api, '${f.emoji} ${f.label}', f.pilar),
        ],
      ),
      _Passo(
        'nivelPiramide',
        (_) => 'Em que nível da Pirâmide da Vida Produtiva ele está?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => [
          for (final n in kNiveisPiramide)
            _Opcao('${n.nivel}', '${n.emoji} ${n.nivel}. ${n.titulo}'),
        ],
      ),
      _Passo(
        'horasSemana',
        (_) => 'Quantas horas por semana este pilar merece? (tempo-alvo)',
        _Tipo.numero,
        opcional: true,
        validar: (v, _) {
          final n = _num(v);
          return n == null || n <= 0 ? 'Informe um número maior que zero.' : null;
        },
      ),
    ],
    resumo: (r) => [
      '🏛️ ${r['titulo']}',
      if (r['motivacao'] != null) 'Motivação: ${r['motivacao']}',
      if (r['porque'] != null) 'Importância: ${r['porque']}',
      if (rotuloForca(r['forca']) != null) 'Força: ${rotuloForca(r['forca'])}',
      if (rotuloNivel(r['nivelPiramide']) != null)
        'Nível: ${rotuloNivel(r['nivelPiramide'])}',
      if (r['horasSemana'] != null)
        'Tempo-alvo: ${_fmt(_num('${r['horasSemana']}'))} h/semana',
    ],
    criar: (ref, r) async {
      final horas = _num('${r['horasSemana'] ?? ''}');
      final id = await ref.read(alinhamentoRepositoryProvider).createPilar({
        'titulo': '${r['titulo']}'.trim(),
        'motivacao': '${r['motivacao'] ?? ''}'.trim(),
        'porque': '${r['porque'] ?? ''}'.trim(),
        'forca': r['forca'],
        'nivelPiramide': r['nivelPiramide'] == null
            ? null
            : int.tryParse('${r['nivelPiramide']}'),
        'metaSemanalMin': horas == null || horas <= 0
            ? null
            : (horas * 60).round(),
      });
      _invalidarTudo(ref);
      return _Resultado(
        '🏛️ Pilar criado.',
        rota: '/alinhamento/pilares/$id',
        rotuloRota: 'Abrir pilar',
      );
    },
  );
}
