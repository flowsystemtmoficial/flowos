import 'package:flow_os/features/alinhamento/data/bu_odisseia_io.dart';
import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';
import 'package:flow_os/features/alinhamento/presentation/nav_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final folhas = [for (final s in triforceNavSecoes(incluirOcultas: true)) for (final n in s.nos) ...n.folhas()];
  const imob = '/alinhamento/operacao/infra-ia/imobgrowth';
  const rest = '/alinhamento/operacao/infra-ia/growth-restaurante';

  test('ImobGrowth: menu gerado por config mantém as telas exclusivas e não repete ids', () {
    final ids = folhas.map((f) => f.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids de menu duplicados');
    expect(ids, containsAll(['imob-visao-geral', 'imob-mercado', 'imob-financeiro', 'imob-tarefas', 'op-maps', 'imob-app', 'imob-sites']));
    expect(folhas.firstWhere((f) => f.id == 'op-maps').rota, '$imob/extracao-maps');
    expect(folhas.firstWhere((f) => f.id == 'imob-sites').rota, '$imob/sites');
    expect(InfraWorkspaceConfig.imobgrowth.taskKeywords, containsAll(['imobgrowth', 'imob growth', 'corretorlink']));
  });

  test('FightGrowth: menu gerado com Odisseia por produto', () {
    const fight = '/alinhamento/operacao/infra-ia/fightgrowth';
    expect(
      folhas.where((f) => f.id.startsWith('fightgrowth-odisseia')).map((f) => f.rota),
      ['$fight/odisseia', '$fight/odisseia/app', '$fight/odisseia/web', '$fight/odisseia/sites'],
    );
  });

  test('FightGrowth: o FitFlow fica em Produtos, não em Plataformas', () {
    final nos = triforceNavSecoes(incluirOcultas: true).expand((s) => s.nos);
    final infra = nos.firstWhere((n) => n.id == 'op-infra');
    final fight = infra.filhos.firstWhere((n) => n.id == 'fightgrowth');
    final apps = fight.filhos.firstWhere((n) => n.id == 'fightgrowth-aplicacoes');
    expect(apps.filhos.single.label, 'FightGrowth App');

    const fitflow = '/alinhamento/operacao/plataformas/fitflow';
    expect(
      apps.folhas().map((f) => f.rota),
      [for (final s in ['usuarios', 'planos', 'whitelabel', 'versoes', 'relatorios', 'custos']) '$fitflow/$s'],
    );
    final plataformas = nos.firstWhere((n) => n.id == 'op-plataformas');
    expect(plataformas.folhas().where((f) => f.rota!.startsWith(fitflow)), isEmpty);
  });

  test('AutoGrowth: o AutoFlow fica em Produtos, não em Plataformas', () {
    final nos = triforceNavSecoes(incluirOcultas: true).expand((s) => s.nos);
    final infra = nos.firstWhere((n) => n.id == 'op-infra');
    final auto = infra.filhos.firstWhere((n) => n.id == 'autogrowth');
    final apps = auto.filhos.firstWhere((n) => n.id == 'autogrowth-aplicacoes');
    expect(apps.filhos.single.label, 'AutoGrowth App');

    const autoflow = '/alinhamento/operacao/plataformas/autoflow';
    expect(
      apps.folhas().map((f) => f.rota),
      [for (final s in ['usuarios', 'planos', 'marca', 'versoes', 'relatorios', 'financeiro']) '$autoflow/$s'],
    );
    final plataformas = nos.firstWhere((n) => n.id == 'op-plataformas');
    expect(plataformas.folhas().where((f) => f.rota!.startsWith(autoflow)), isEmpty);
  });

  test('Odisseia: Geral + um item por produto, no ImobGrowth e no ChefGrowth', () {
    expect(
      folhas.where((f) => f.id.startsWith('imobgrowth-odisseia')).map((f) => f.rota),
      ['$imob/odisseia', '$imob/odisseia/app', '$imob/odisseia/web', '$imob/odisseia/sites'],
    );
    expect(
      folhas.where((f) => f.id.startsWith('growth-restaurante-odisseia')).map((f) => f.rota),
      ['$rest/odisseia', '$rest/odisseia/pdv', '$rest/odisseia/app'],
    );
  });

  test('Odisseia da Empresa está no menu EMPRESA', () {
    final f = folhas.firstWhere((f) => f.id == 'op-empresa-odisseia');
    expect(f.rota, '/alinhamento/operacao/empresa/odisseia');
  });

  test('Financeiro da Empresa está no menu EMPRESA', () {
    final f = folhas.firstWhere((f) => f.id == 'op-empresa-financeiro');
    expect(f.rota, '/alinhamento/operacao/empresa/financeiro');
  });

  test('Funil de Vendas: em EMPRESA e no Planejamento de cada infra', () {
    final rotas = folhas.map((f) => f.rota).toList();
    const empresa = '/alinhamento/operacao/empresa/funil-de-vendas';
    expect(rotas, containsAll([empresa, '$empresa/estrategias']));
    for (final c in InfraWorkspaceConfig.generated) {
      expect(rotas, contains('${c.basePath}/funil-de-vendas'));
    }
  });

  test('Odisseia das BUs: 2027 a 2031 e chave separada da pessoal', () {
    expect(kOdisseiaBuAnoInicio, 2027);
    expect(kOdisseiaBuAnoInicio + kOdisseiaBuAnos - 1, 2031);
    const e = OdisseiaEscopo(key: 'imobgrowth', produto: 'app', titulo: 'ImobGrowth · App');
    expect(odisseiaChave(2027, e), (ano: 2027, bu: 'imobgrowth', produto: 'app'));
    expect(odisseiaChave(2027, null), (ano: 2027, bu: '', produto: ''));
    expect(odisseiaChave(2027, OdisseiaEscopo.empresa), (ano: 2027, bu: 'empresa', produto: ''));
    expect(InfraWorkspaceConfig.imobgrowth.productLabel('sites'), 'Sites');
  });
}
