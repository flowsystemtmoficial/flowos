import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('capacidade financeira e recorrência pesam em dobro, na escala de 50', () {
    const max = MarketNicheScore(
      mercadoGrande: 5,
      mercadoCrescendo: 5,
      capacidadeFinanceira: 5,
      dorFrequente: 5,
      dorRelevante: 5,
      facilEncontrar: 5,
      facilReunioes: 5,
      valorMensuravel: 5,
      iaFechaGap: 5,
      potencialRecorrencia: 5,
    );
    expect(max.totalScore, 50);
    // Soma simples seria 42; o caixa fraco e a recorrência incerta derrubam para 39.
    expect(
      max.copyWith(mercadoCrescendo: 4, capacidadeFinanceira: 2, facilReunioes: 4, valorMensuravel: 4, potencialRecorrencia: 3).totalScore,
      39,
    );
    expect(const MarketNicheScore().totalScore, 0);
  });

  test('justificativas e gastos de hoje são importados, mesclados e relidos', () {
    final incoming = ImobNicheMap.fromAiText(
      '{"justificativas": {"mercado_grande": "Muitos.", "inexistente": "x"}, '
      '"gastos_hoje": [{"item": "Portal", "valor": "R\$ 90", "fonte": "ZAP"}]}',
    );
    expect(incoming.map.counts['Justificativas da nota'], 1);
    final merged = const ImobNicheMap(justificativas: {'mercado_grande': 'Minha.'}).merge(incoming.map);
    expect(merged.justificativas['mercado_grande'], 'Minha.');
    final back = ImobNicheMap.fromDetails(merged.toDetailsFields({}, 'n1'), 'n1');
    expect(back.gastosHoje.single.valor, 'R\$ 90');
    expect(back.isEmpty, isFalse);
  });
}
