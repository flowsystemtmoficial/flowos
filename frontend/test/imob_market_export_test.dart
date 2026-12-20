import 'package:flow_os/features/alinhamento/data/imob_market_export.dart';
import 'package:flow_os/features/alinhamento/data/imob_market_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const map = ImobMarketMap(
    resumo: 'Resumo do mercado.',
    teseUmaLinha: 'Tese em uma linha.',
    atualizadoEm: '15/12/2026',
    contextoSetor: [ImobSectorStat(valor: 'R\$ 495 bi', rotulo: 'faturamento', fonte: 'Abrasel', ano: '2025')],
    tam: ImobSize(valor: 'R\$ 495 bi', conta: 'faturamento fora do lar'),
    segmentos: [ImobSegment(nome: 'Delivery', dorPrincipal: 'Comissão')],
    tendencias: ['Reforma tributária'],
  );

  test('markdown traz capítulos preenchidos e omite os vazios', () {
    final md = buildImobMarketMarkdown(map,
        marketName: 'Alimentação', infraLabel: 'Growth Restaurante', exportedAt: DateTime(2026, 12, 20));
    expect(md, contains('# Growth Restaurante · Mercado'));
    expect(md, contains('Tese em uma linha.'));
    expect(md, contains('## 1. O tamanho do jogo'));
    expect(md, contains('## 2. Quanto vale'));
    expect(md, contains('### Delivery'));
    expect(md, contains('- Reforma tributária'));
    expect(md, isNot(contains('## 5. Quem já disputa')));
    expect(md, isNot(contains('## Fontes')));
    expect(md, contains('exportado em 20/12/2026'));
  });

  test('JSON exportado reimporta com as mesmas contagens', () {
    final back = ImobMarketMap.fromAiText(buildImobMarketJson(map));
    expect(back.counts, map.counts);
    expect(back.teseUmaLinha, map.teseUmaLinha);
  });

  test('nome do arquivo usa slug e data', () {
    final now = DateTime(2026, 12, 20);
    expect(imobMarketExportFileName('Growth Restaurante', now, 'pdf'), 'growth_restaurante_mercado_2026-12-20.pdf');
    expect(imobMarketExportFileName('···', now, 'md'), 'mercado_2026-12-20.md');
  });
}
