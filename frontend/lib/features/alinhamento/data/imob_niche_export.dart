import 'dart:convert';

import 'business_market.dart';
import 'imob_market_map.dart';
import 'imob_niche_io.dart';
import 'imob_niche_map.dart';

String _two(int n) => n.toString().padLeft(2, '0');

String _range(String min, String max, {String prefix = '', String suffix = ''}) {
  final a = min.trim(), b = max.trim();
  if (a.isEmpty && b.isEmpty) return '';
  if (a.isEmpty || b.isEmpty || a == b) return '$prefix${a.isEmpty ? b : a}$suffix';
  return '$prefix$a–$b$suffix';
}

String _bullet(String label, String value) => value.trim().isEmpty ? '' : '- **$label:** ${value.trim()}';

/// Markdown legível do nicho, na mesma ordem dos capítulos da tela.
/// Capítulos vazios são omitidos. Cada `##` vira uma página no PDF.
String buildImobNicheMarkdown(
  MarketNiche niche,
  ImobNicheMap map, {
  required String infraLabel,
  DateTime? exportedAt,
}) {
  final now = exportedAt ?? DateTime.now();
  final d = niche.marketData;
  final out = <String>[];

  out.add('# $infraLabel · Nicho ${niche.name}');
  final meta = <String>[
    if (niche.isEmFoco) 'nicho em foco',
    if (niche.score.evaluatedCount > 0)
      'Niche Score ${niche.score.totalScore}/50 (${imobScoreLabel(niche.score.totalScore)})',
    if (map.atualizadoEm.isNotEmpty) 'atualizado em ${map.atualizadoEm}',
    'exportado em ${_two(now.day)}/${_two(now.month)}/${now.year}',
  ];
  out.add('_${meta.join(' · ')}_');
  if (map.teseUmaLinha.isNotEmpty) out.add('**${map.teseUmaLinha}**');
  if (niche.description.isNotEmpty) out.add(niche.description);
  if (map.resumo.isNotEmpty) out.add(map.resumo);

  var n = 0;
  void chapter(String title, List<String> lines) {
    final body = lines.where((l) => l.trim().isNotEmpty).toList();
    if (body.isEmpty) return;
    out.add('## ${++n}. $title');
    out.add(body.join('\n'));
  }

  chapter('O tamanho do nicho', [
    _bullet('Cidade/região', d.hasContent ? d.cidadeFoco : ''),
    _bullet('Negócios no nicho', _range(d.numEmpresasMin, d.numEmpresasMax)),
    _bullet('Crescimento ao ano', _range(d.crescimentoMin, d.crescimentoMax, suffix: '%')),
    _bullet('Atendimentos por mês', _range(d.capacidadeMin, d.capacidadeMax)),
    _bullet('Faturamento anual típico', _range(d.receitaMin, d.receitaMax, prefix: 'R\$ ')),
    _bullet('LTV por cliente', _range(d.ltvMin, d.ltvMax, prefix: 'R\$ ')),
  ]);

  chapter('Quem é o cliente', [
    _bullet('Quem', map.perfil.quem),
    _bullet('Decisor', map.perfil.decisor),
    _bullet('Porte', map.perfil.porte),
    _bullet('Rotina', map.perfil.rotina),
    _bullet('Ferramentas', map.perfil.ferramentas.join('; ')),
    _bullet('Como fala', map.perfil.comoFalam.join('; ')),
  ]);

  chapter('Onde dói', [
    for (final p in map.dores) ...[
      '### ${p.titulo}',
      _bullet('Onde', p.onde),
      _bullet('Custo', p.custo),
      _bullet('Frequência', kImobPainFrequencies[p.frequencia] ?? ''),
      _bullet('Evidência', p.evidencia),
    ],
  ]);

  chapter('Por que este nicho, e por que agora', [
    _bullet('Por que este mercado', niche.whyMarket),
    _bullet('Por que agora', niche.whyNow),
  ]);

  chapter('O Niche Score', [
    if (niche.score.evaluatedCount > 0)
      for (final (k, label, _) in kImobScoreCriteria)
        _bullet(
          kNicheScoreWeights[k] == null ? label : '$label (peso ${kNicheScoreWeights[k]})',
          '${imobScoreOf(niche.score, k) == 0 ? '—' : '${imobScoreOf(niche.score, k)}/5'}'
          '${map.justificativas[k] == null ? '' : ' — ${map.justificativas[k]}'}',
        ),
  ]);

  chapter('A jornada e onde a IA entra', [
    for (final st in map.jornada)
      if (!st.isEmpty) ...[
        '### ${st.titulo}${st.intensidadeIa.isEmpty ? '' : ' (IA: ${kImobAiIntensities[st.intensidadeIa]})'}',
        _bullet('Hoje', st.hoje),
        _bullet('Perda', st.perda),
        _bullet('Pontos de contato', st.pontosDeContato.join('; ')),
        _bullet('Onde a IA entra', st.iaEntra.join('; ')),
        _bullet('KPI', st.kpi),
      ],
  ]);

  chapter('Quem já atende este nicho', [
    for (final p in map.players) ...[
      '### ${p.nome}${p.tipo.isEmpty ? '' : ' (${p.tipo})'}',
      _bullet('Preço', p.preco),
      _bullet('Força', p.forca),
      _bullet('Fraqueza', p.fraqueza),
      _bullet('Brecha', p.brecha),
    ],
  ]);

  chapter('Quanto gastam hoje', [
    for (final g in map.gastosHoje)
      '- **${g.item}:** ${g.valor}${g.fonte.isEmpty ? '' : ' (${g.fonte})'}',
  ]);

  chapter('Quanto vou cobrar', [
    for (final t in d.tickets)
      if (t.min.isNotEmpty || t.max.isNotEmpty || t.label.isNotEmpty)
        '- **${t.label.isEmpty ? 'Serviço' : t.label}** (${t.type}): '
            '${_range(t.min, t.max, prefix: 'R\$ ')}',
  ]);

  chapter('Como chegar neles', [
    _bullet('Achar', d.facilidadeEncontrar),
    _bullet('Abrir a conversa', d.facilidadeReunioes),
    _bullet('Mostrar o potencial', d.potencialEconomico),
  ]);

  final a = map.abordagem;
  chapter('A abordagem', [
    _bullet('Gancho', a.gancho),
    _bullet('Primeira mensagem', a.primeiraMensagem),
    _bullet('Canais', a.canais.join('; ')),
    if (a.objecoes.isNotEmpty) '### Objeções',
    for (final o in a.objecoes) '- **${o.objecao}** ${o.resposta}',
  ]);

  chapter('O que está mudando', [for (final t in map.tendencias) '- $t']);

  chapter('A lógica da oportunidade', [
    for (final (k, label) in kImobThesisKeys) _bullet(label, map.teses[k] ?? ''),
  ]);

  chapter('Fontes', [
    for (final f in map.fontes) '- ${[f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · ')}',
  ]);

  return '${out.join('\n\n')}\n';
}

/// Mesmo formato do "Importar resposta": dá para reimportar depois.
String buildImobNicheJson(MarketNiche niche, ImobNicheMap map) {
  final base = niche.toJson();
  return const JsonEncoder.withIndent('  ').convert({
    ...map.toJson(),
    for (final k in kImobNicheDataSections) k: base[k],
  });
}

/// Ex.: corretores_nicho_2026-12-21.pdf
String imobNicheExportFileName(String name, DateTime now, String ext) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return '${slug.isEmpty ? 'nicho' : '${slug}_nicho'}_${now.year}-${_two(now.month)}-${_two(now.day)}.$ext';
}
