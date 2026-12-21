import 'dart:convert';

import 'package:flow_os/features/alinhamento/data/imob_market_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const aiAnswer = '''
Claro! Segue o mapeamento:
```json
{
  "resumo": "Mercado grande e fragmentado.",
  "tese_uma_linha": "Corretor perde lead por demora.",
  "contexto_setor": [{"valor": "+400 mil", "rotulo": "corretores ativos", "fonte": "COFECI", "ano": "2024"}],
  "tamanho": {"tam": {"valor": "R\$ 1 bi", "conta": "400 mil x R\$ 200 x 12"}},
  "segmentos": [{"nome": "Corretor autônomo", "ticket": "R\$ 99/mês"}],
  "jornada": [
    {"etapa": "Captura", "ia_entra": ["Responder lead em 1 min"], "intensidade_ia": "alta", "pontos_de_contato": ["WhatsApp"]}
  ],
  "players": [{"nome": "CRM X", "tipo": "CRM"}],
  "tendencias": ["IA generativa"],
  "teses": {"problema": "Lead esfria."},
  "fontes": [{"titulo": "COFECI", "url": "https://cofeci.gov.br"}]
}
```
Qualquer dúvida, é só falar.
''';

  test('importa resposta da IA com texto em volta e bloco ```json', () {
    final map = ImobMarketMap.fromAiText(aiAnswer);
    expect(map.resumo, 'Mercado grande e fragmentado.');
    expect(map.contextoSetor.single.fonte, 'COFECI');
    expect(map.tam.valor, 'R\$ 1 bi');
    expect(map.jornada.length, 5, reason: 'sempre as 5 etapas');
    final captura = map.stage('captura');
    expect(captura.iaEntra, ['Responder lead em 1 min']);
    expect(captura.intensidadeIa, 'alta');
    expect(map.teses['problema'], 'Lead esfria.');
    expect(map.counts['Segmentos'], 1);
  });

  test('erros de importação têm mensagem clara', () {
    expect(() => ImobMarketMap.fromAiText('sem json aqui'), throwsFormatException);
    expect(() => ImobMarketMap.fromAiText('{"resumo": '), throwsFormatException);
    expect(() => ImobMarketMap.fromAiText('{"outra_coisa": 1}'), throwsFormatException);
  });

  test('mesclar preenche só o vazio e não duplica; substituir sobrescreve', () {
    const current = ImobMarketMap(
      resumo: 'Meu resumo',
      segmentos: [ImobSegment(nome: 'Corretor autônomo', ticket: 'R\$ 79/mês')],
      contextoSetor: [ImobSectorStat(valor: '—', rotulo: 'imobiliárias')],
    );
    final incoming = ImobMarketMap.fromAiText(aiAnswer);

    final merged = current.merge(incoming);
    expect(merged.resumo, 'Meu resumo');
    expect(merged.segmentos.single.ticket, 'R\$ 79/mês');
    expect(merged.contextoSetor.map((e) => e.rotulo), ['corretores ativos'], reason: 'placeholder "—" sai');
    expect(merged.players.single.nome, 'CRM X');

    final replaced = current.merge(incoming, replace: true);
    expect(replaced.resumo, 'Mercado grande e fragmentado.');
    expect(replaced.segmentos.single.ticket, 'R\$ 99/mês');
  });

  test('substituir corta ideias de IA da etapa importada; mesclar preserva', () {
    const current = ImobMarketMap(jornada: [
      ImobJourneyStage(etapa: 'entrega', iaEntra: ['Conferir documentos']),
      ImobJourneyStage(etapa: 'captura', iaEntra: ['Responder lead']),
    ]);
    const incoming = ImobMarketMap(jornada: [ImobJourneyStage(etapa: 'entrega', intensidadeIa: 'baixa')]);

    final replaced = current.merge(incoming, replace: true);
    expect(replaced.stage('entrega').iaEntra, isEmpty);
    expect(replaced.stage('captura').iaEntra, ['Responder lead'], reason: 'etapa que não veio fica como está');
    expect(current.merge(incoming).stage('entrega').iaEntra, ['Conferir documentos']);
  });

  test('grava no details e lê de volta, espelhando os campos antigos', () {
    final map = ImobMarketMap.fromAiText(aiAnswer);
    final fields = map.toDetailsFields();
    expect(fields['description'], 'Mercado grande e fragmentado.');
    expect(fields['tese_problema'], 'Lead esfria.');
    expect(jsonDecode(fields['value_chain_json'] as String)['captura'], ['WhatsApp']);
    expect(jsonDecode(fields['sector_context_json'] as String).single['label'], 'corretores ativos');

    final back = ImobMarketMap.fromDetails(fields);
    expect(back.stage('captura').iaEntra, ['Responder lead em 1 min']);
    expect(back.players.single.nome, 'CRM X');
  });

  test('lê mercado antigo só com os campos legados', () {
    final map = ImobMarketMap.fromDetails({
      'description': 'Antigo',
      'tese_mercado': 'Quem investe',
      'sector_context_json': jsonEncode([
        {'value': '+80 mil', 'label': 'imobiliárias'},
      ]),
      'value_chain_json': jsonEncode({
        'atrai': ['Portais'],
      }),
    });
    expect(map.resumo, 'Antigo');
    expect(map.teses['mercado'], 'Quem investe');
    expect(map.contextoSetor.single.valor, '+80 mil');
    expect(map.stage('atrai').pontosDeContato, ['Portais']);
  });

  test('prompt foca só no mercado e traz o formato JSON', () {
    final prompt = buildImobMarketPrompt();
    expect(prompt, contains('"tamanho"'));
    expect(prompt, contains('"ia_entra"'));
    expect(prompt, isNot(contains('Mecanismo')));
    expect(prompt, isNot(contains('Oferta')));
    expect(prompt, contains('SOMENTE com um JSON'));
  });
}
