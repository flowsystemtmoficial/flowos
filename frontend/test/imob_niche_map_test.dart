import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_map.dart';
import 'package:flutter_test/flutter_test.dart';

const _ai = '''
Segue o mapeamento:
```json
{
  "nicho": {
    "tese_uma_linha": "O dono é o gargalo.",
    "why_now": "Portais encareceram.",
    "perfil": {"quem": "Dono de imobiliária", "como_falam": ["Perco lead no WhatsApp"]},
    "dores": [{"titulo": "Lead esfria", "frequencia": "Alta", "custo": "R\$ 5 mil/mês"}],
    "jornada": [{"etapa": "atrai", "ia_entra": ["Responder em 1 min"], "intensidade_ia": "média"}],
    "abordagem": {"gancho": "Quantos leads você perdeu hoje?", "objecoes": [{"objecao": "Já uso CRM", "resposta": "..."}]},
    "teses": {"mercado": "Grande"}
  }
}
```
''';

void main() {
  test('importa o mapeamento da IA (com texto em volta e "nicho" na raiz)', () {
    final r = ImobNicheMap.fromAiText(_ai);
    expect(r.map.teseUmaLinha, 'O dono é o gargalo.');
    expect(r.map.perfil.comoFalam, ['Perco lead no WhatsApp']);
    expect(r.map.dores.single.frequencia, 'alta');
    expect(r.map.jornada, hasLength(5));
    expect(r.map.stage('atrai').intensidadeIa, 'media');
    expect(r.map.abordagem.objecoes.single.objecao, 'Já uso CRM');
    expect(r.nicheSections, ['why_now']);
    expect(r.counts['Dores'], 1);
  });

  test('JSON sem nenhum campo do mapeamento é recusado', () {
    expect(() => ImobNicheMap.fromAiText('{"foo": 1}'), throwsFormatException);
  });

  test('grava e lê por nicho em details, sem perder o de outro nicho', () {
    final a = ImobNicheMap.fromAiText(_ai).map;
    final details = <String, dynamic>{};
    final d1 = {...details, ...a.toDetailsFields(details, 'n1')};
    final b = const ImobNicheMap(resumo: 'outro');
    final d2 = {...d1, ...b.toDetailsFields(d1, 'n2')};
    expect(ImobNicheMap.fromDetails(d2, 'n1').dores, hasLength(1));
    expect(ImobNicheMap.fromDetails(d2, 'n2').resumo, 'outro');
    expect(ImobNicheMap.fromDetails(d2, 'n3').isEmpty, isTrue);
  });

  test('mesclar preenche só o vazio; substituir deixa a IA vencer', () {
    const mine = ImobNicheMap(resumo: 'meu', tendencias: ['a']);
    const other = ImobNicheMap(resumo: 'ia', tendencias: ['a', 'b']);
    final merged = mine.merge(other);
    expect(merged.resumo, 'meu');
    expect(merged.tendencias, ['a', 'b']);
    expect(mine.merge(other, replace: true).resumo, 'ia');
  });

  test('o prompt menciona o nicho e pede as chaves do JSON', () {
    final p = buildImobNicheMapPrompt(MarketNiche.createDefault(name: 'Corretores'), infraName: 'ImobGrowth');
    expect(p, contains('"Corretores"'));
    expect(p, contains('"abordagem"'));
  });
}
