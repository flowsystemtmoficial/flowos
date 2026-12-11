part of '../assistente_bot.dart';

_Fluxo _fluxoHabilidade(Map<String, dynamic> d) {
  final vinculos = {
    'pillarId': ('pilares', 'pilar da vida'),
    'visionId': ('visoes', 'sonho'),
    'goalId': ('metas', 'meta'),
    'projectId': ('planos', 'projeto'),
  };
  return _Fluxo(
    chave: 'habilidade',
    emoji: '🧠',
    titulo: 'Nova habilidade',
    sub: 'Desenvolver uma hard ou soft skill',
    intro: 'Vamos cadastrar a habilidade que você quer desenvolver.',
    passos: [
      _Passo(
        'nome',
        (_) => 'Qual habilidade você quer desenvolver?',
        _Tipo.texto,
      ),
      _Passo(
        'tipoHabilidade',
        (_) => 'Essa habilidade é técnica ou comportamental?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('hard', 'Hard skill', 'Conhecimento técnico'),
          _Opcao('soft', 'Soft skill', 'Comportamento e relações'),
        ],
      ),
      _Passo(
        'proposito',
        (_) => 'Por que dominar essa habilidade importa?',
        _Tipo.texto,
        opcional: true,
      ),
      for (final v in vinculos.entries)
        _Passo(
          v.key,
          (_) => 'Quer vincular a um ${v.value.$2}?',
          _Tipo.escolha,
          opcional: true,
          mostrar: (_) => _maps(d[v.value.$1]).isNotEmpty,
          opcoes: (_) => [
            for (final item in _maps(d[v.value.$1]))
              _Opcao('${item['_id']}', '${item['titulo']}'),
          ],
        ),
    ],
    resumo: (r) => [
      '🧠 ${r['nome']}',
      'Tipo: ${r['tipoHabilidade'] == 'hard' ? 'Hard skill' : 'Soft skill'}',
      if (r['proposito'] != null) 'Propósito: ${r['proposito']}',
      for (final v in vinculos.entries)
        if (r[v.key] != null)
          '${v.value.$2}: ${_maps(d[v.value.$1]).where((x) => x['_id'] == r[v.key]).map((x) => x['titulo']).firstOrNull ?? '—'}',
    ],
    criar: (ref, r) async {
      await ref.read(alinhamentoRepositoryProvider).addRegistro('habilidade', {
        'nome': r['nome'],
        'tipoHabilidade': r['tipoHabilidade'],
        'proposito': r['proposito'] ?? '',
        'status': 'ativa',
        'inicio': _iso(DateTime.now()),
        'horas': 0,
        for (final chave in vinculos.keys)
          if (r[chave] != null) chave: r[chave],
      });
      _invalidarTudo(ref);
      ref.invalidate(habilidadesValiosasProvider);
      if (r['projectId'] != null) {
        ref.invalidate(
          habilidadesNecessariasProvider(r['projectId'] as String),
        );
      }
      return const _Resultado(
        '🧠 Habilidade criada.',
        rota: '/alinhamento/habilidades',
        rotuloRota: 'Ver habilidades',
      );
    },
  );
}
