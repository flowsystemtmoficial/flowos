import 'dart:convert';

import 'imob_market_map.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// Markdown legível do mapa de mercado, na mesma ordem dos capítulos da tela.
/// Capítulos vazios são omitidos. Cada `##` vira uma página no PDF.
String buildImobMarketMarkdown(
  ImobMarketMap map, {
  required String marketName,
  required String infraLabel,
  DateTime? exportedAt,
}) {
  final now = exportedAt ?? DateTime.now();
  final out = <String>[];

  out.add('# $infraLabel · Mercado');
  final meta = <String>[
    if (marketName.trim().isNotEmpty) marketName.trim(),
    '${(map.completeness * 100).round()}% mapeado',
    if (map.atualizadoEm.isNotEmpty) 'atualizado em ${map.atualizadoEm}',
    'exportado em ${_two(now.day)}/${_two(now.month)}/${now.year}',
  ];
  out.add('_${meta.join(' · ')}_');
  if (map.teseUmaLinha.isNotEmpty) out.add('**${map.teseUmaLinha}**');
  if (map.resumo.isNotEmpty) out.add(map.resumo);

  void chapter(String title, List<String> lines) {
    final body = lines.where((l) => l.trim().isNotEmpty).toList();
    if (body.isEmpty) return;
    out.add('## $title');
    out.add(body.join('\n'));
  }

  chapter('1. O tamanho do jogo', [
    for (final s in map.contextoSetor)
      '- **${s.valor.isEmpty ? '—' : s.valor}** ${s.rotulo}'
          '${[s.fonte, s.ano].where((e) => e.isNotEmpty).isEmpty ? '' : ' (${[s.fonte, s.ano].where((e) => e.isNotEmpty).join(', ')})'}',
  ]);

  chapter('2. Quanto vale', [
    for (final (sigla, nome, v) in [
      ('TAM', 'Mercado total', map.tam),
      ('SAM', 'Mercado alcançável', map.sam),
      ('SOM', 'Fatia obtível', map.som),
    ])
      if (!v.isEmpty) '- **$sigla · $nome:** ${v.valor}${v.conta.isEmpty ? '' : ' — ${v.conta}'}',
  ]);

  chapter('3. Quem compra', [
    for (final s in map.segmentos) ...[
      '### ${s.nome}',
      if (s.quantidade.isNotEmpty) '- **Quantidade:** ${s.quantidade}',
      if (s.ticket.isNotEmpty) '- **Ticket:** ${s.ticket}',
      if (s.dorPrincipal.isNotEmpty) '- **Dor principal:** ${s.dorPrincipal}',
      if (s.canal.isNotEmpty) '- **Canal:** ${s.canal}',
    ],
  ]);

  chapter('4. A jornada e onde a IA entra', [
    for (final st in map.jornada)
      if (!st.isEmpty) ...[
        '### ${st.titulo}${st.intensidadeIa.isEmpty ? '' : ' (IA: ${kImobAiIntensities[st.intensidadeIa]})'}',
        if (st.hoje.isNotEmpty) '- **Hoje:** ${st.hoje}',
        if (st.perda.isNotEmpty) '- **Perda:** ${st.perda}',
        if (st.pontosDeContato.isNotEmpty) '- **Pontos de contato:** ${st.pontosDeContato.join('; ')}',
        if (st.iaEntra.isNotEmpty) '- **Onde a IA entra:** ${st.iaEntra.join('; ')}',
        if (st.kpi.isNotEmpty) '- **KPI:** ${st.kpi}',
      ],
  ]);

  chapter('5. Quem já disputa', [
    for (final p in map.players) ...[
      '### ${p.nome}${p.tipo.isEmpty ? '' : ' (${p.tipo})'}',
      if (p.preco.isNotEmpty) '- **Preço:** ${p.preco}',
      if (p.forca.isNotEmpty) '- **Força:** ${p.forca}',
      if (p.fraqueza.isNotEmpty) '- **Fraqueza:** ${p.fraqueza}',
      if (p.brecha.isNotEmpty) '- **Brecha:** ${p.brecha}',
    ],
  ]);

  chapter('6. O que está mudando', [
    if (map.tendencias.isNotEmpty) ...['### Tendências', for (final t in map.tendencias) '- $t'],
    if (map.regulacao.isNotEmpty) ...['### Regulação', for (final t in map.regulacao) '- $t'],
  ]);

  chapter('7. A lógica da oportunidade', [
    for (final (k, label) in kImobThesisKeys)
      if ((map.teses[k] ?? '').isNotEmpty) '- **$label:** ${map.teses[k]}',
    for (final (k, label) in kImobQuestionKeys)
      if ((map.perguntas[k] ?? '').isNotEmpty) '- **$label** ${map.perguntas[k]}',
  ]);

  chapter('Fontes', [
    for (final f in map.fontes)
      '- ${[f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · ')}',
  ]);

  return '${out.join('\n\n')}\n';
}

/// Mesmo formato do "Importar mapeamento": dá para reimportar depois.
String buildImobMarketJson(ImobMarketMap map) => const JsonEncoder.withIndent('  ').convert(map.toJson());

/// Ex.: growth_restaurante_mercado_2026-12-20.pdf
String imobMarketExportFileName(String label, DateTime now, String ext) {
  final slug = label
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return '${slug.isEmpty ? 'mercado' : '${slug}_mercado'}_${now.year}-${_two(now.month)}-${_two(now.day)}.$ext';
}
