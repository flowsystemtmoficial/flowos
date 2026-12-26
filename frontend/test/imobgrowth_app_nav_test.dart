import 'package:flow_os/features/alinhamento/presentation/nav_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ImobGrowth: Produtos > ImobGrowth App substitui Versões e Logs', () {
    final nos = triforceNavSecoes(incluirOcultas: true).expand((s) => s.nos);
    final folhas = nos.expand((n) => n.folhas()).toList();
    final ids = folhas.map((f) => f.id).toSet();
    const base = '/alinhamento/operacao/infra-ia/imobgrowth';

    expect(ids, contains('imob-app'));
    expect(ids, isNot(contains('imob-versoes')));
    expect(ids, isNot(contains('imob-logs-erros')));

    final app = folhas.firstWhere((f) => f.id == 'imob-app');
    expect(app.rota, '$base/app');
    expect(app.ativo(Uri.parse('$base/app')), isTrue);
    expect(app.ativo(Uri.parse('$base/logs-erros')), isTrue);
    expect(app.ativo(Uri.parse('$base/mercado')), isFalse);

    // Sites vive dentro de Produtos, não solto.
    final apps = nos.expand((n) => [n, ...n.filhos]).expand((n) => [n, ...n.filhos]).expand((n) => [n, ...n.filhos]).firstWhere((n) => n.id == 'imob-apps');
    expect(apps.filhos.map((f) => f.id), containsAll(['imob-app', 'imob-sites']));
    final sites = folhas.firstWhere((f) => f.id == 'imob-sites');
    expect(sites.rota, '$base/sites');
    expect(sites.label, 'ImobGrowth Sites');
    expect(folhas.where((f) => f.label == 'Sites'), isEmpty);
  });
}
