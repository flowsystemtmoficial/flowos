import 'package:flow_os/features/alinhamento/data/imob_market_map.dart';
import 'package:flow_os/features/alinhamento/data/infra_competitors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ai = '''Segue:
```json
{"funcionalidades":[{"nome":"App","nos":""}],
 "concorrentes":[{"nome":"Acme","site":"acme.com","canais":{"instagram":"@acme"},
   "planos":[{"nome":"Pro","preco":"R\$ 1.200,00/mês"},{"nome":"Basic","preco":"R\$ 99,90"}],
   "funcionalidades":{"App":"Não"},"images":[{"id":"inventada.png"}]}]}
```''';

  test('lê a resposta da IA, ignora imagens e vai e volta pelo details', () {
    final map = CompetitorMap.fromAiText(ai);
    final back = CompetitorMap.fromDetails(map.toDetailsFields()).concorrentes.single;
    expect(back.images, isEmpty);
    expect(back.instagram, '@acme');
    expect(back.funcionalidades, {'app': 'nao'});
    expect(back.menorPreco, 'R\$ 99,90');
    expect(() => CompetitorMap.fromAiText('{"concorrentes":[]}'), throwsFormatException);
  });

  test('mesclar preserva o que foi editado; substituir troca; nenhum remove prints', () {
    const mine = CompetitorMap(concorrentes: [
      Competitor(nome: 'ACME', site: 'meu.com', images: [CompetitorImage(id: 'a.png')], funcionalidades: {'app': 'sim'}),
      Competitor(nome: 'Outro'),
    ]);
    final incoming = CompetitorMap.fromAiText(ai);

    final merged = mine.merge(incoming);
    expect(merged.concorrentes.map((c) => c.nome), ['ACME', 'Outro']);
    expect(merged.concorrentes.first.site, 'meu.com');
    expect(merged.concorrentes.first.instagram, '@acme');
    expect(merged.concorrentes.first.funcionalidades['app'], 'sim');

    final replaced = mine.merge(incoming, replace: true);
    expect(replaced.concorrentes, hasLength(2));
    expect(replaced.concorrentes.first.site, 'acme.com');
    expect(replaced.concorrentes.first.funcionalidades['app'], 'nao');
    expect(replaced.concorrentes.first.images.single.id, 'a.png');
  });

  test('traz os players do Mercado sem duplicar', () {
    const map = CompetitorMap(concorrentes: [Competitor(nome: 'Acme', forca: 'minha')]);
    final next = map.mergePlayers(const [
      ImobPlayer(nome: 'acme', forca: 'do mercado'),
      ImobPlayer(nome: 'Beta', preco: 'R\$ 50'),
    ]);
    expect(next.concorrentes, hasLength(2));
    expect(next.concorrentes.first.forca, 'minha');
    expect(next.concorrentes.last.planos.single.preco, 'R\$ 50');
  });
}
