import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/alinhamento/presentation/nav_node.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_imobgrowth_niche_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Probe extends ConsumerWidget {
  const _Probe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(imobGrowthWorkspaceProvider).valueOrNull;
    final cfg = InfraWorkspaceScope.of(context);
    return Text(
      '${cfg.key}|${ws?.infraId}|${ws?.marketId}|${infraPath(context, 'nichos')}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

void main() {
  testWidgets('InfraWorkspaceHost aponta as telas para o workspace da infra, sem afetar o ImobGrowth', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        imobGrowthWorkspaceProvider.overrideWith((ref) async => (infraId: 'i-imob', marketId: 'm-imob')),
        infraWorkspaceProvider.overrideWith((ref, key) async => (infraId: 'i-$key', marketId: 'm-$key')),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            _Probe(),
            InfraWorkspaceHost(config: InfraWorkspaceConfig.growthRestaurante, child: _Probe()),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('imobgrowth|i-imob|m-imob|/alinhamento/operacao/infra-ia/imobgrowth/nichos'), findsOneWidget);
    expect(
      find.text('growth-restaurante|i-growth-restaurante|m-growth-restaurante|'
          '/alinhamento/operacao/infra-ia/growth-restaurante/nichos'),
      findsOneWidget,
    );
  });

  test('menu: Growth Restaurante tem ids únicos e rotas próprias', () {
    // A infra está `oculta` no menu; a árvore dela continua sendo testada.
    final secoes = triforceNavSecoes(incluirOcultas: true);
    final folhas = [for (final s in secoes) for (final n in s.nos) ...n.folhas()];
    final ids = folhas.map((n) => n.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids de menu duplicados');
    final rest = folhas.where((n) => n.id.startsWith('growth-restaurante-')).toList();
    expect(rest.map((n) => n.id), containsAll(['growth-restaurante-mercado', 'growth-restaurante-nichos', 'growth-restaurante-dores']));
    expect(
      rest.map((n) => n.id),
      containsAll([
        'growth-restaurante-infra-dados',
        'growth-restaurante-infra-governanca',
        'growth-restaurante-modulos',
        'growth-restaurante-relatorios',
        'growth-restaurante-tarefas',
        'growth-restaurante-financeiro',
      ]),
    );
    expect(rest.every((n) => n.rota!.startsWith('/alinhamento/operacao/infra-ia/growth-restaurante/')), isTrue);
  });

  test('appKind: restaurante usa o GrillFlow e não herda os blocos do ImobGrowth', () {
    const imob = InfraWorkspaceConfig.imobgrowth;
    const rest = InfraWorkspaceConfig.growthRestaurante;
    expect(imob.hasImobApp, isTrue);
    expect(imob.hasGrillApp, isFalse);
    expect(rest.hasApp, isTrue);
    expect(rest.hasImobApp, isFalse, reason: 'base de imóveis e app→site são só do ImobGrowth');
    expect(rest.hasGrillApp, isTrue);
    expect(rest.screens, contains(InfraScreen.clientes));
  });

  test('menu: Growth Restaurante ganha Clientes (GrillFlow) e o ImobGrowth não', () {
    final folhas = [for (final s in triforceNavSecoes(incluirOcultas: true)) for (final n in s.nos) ...n.folhas()];
    expect(
      folhas.where((n) => n.id == 'growth-restaurante-clientes').map((n) => n.rota),
      ['/alinhamento/operacao/infra-ia/growth-restaurante/clientes'],
    );
    expect(folhas.any((n) => n.id == 'imobgrowth-clientes' && n.rota!.contains('growth-restaurante')), isFalse);
  });

  test('menu: Growth Restaurante tem Produtos › Growth Restaurante PDV no lugar de Versões do PDV', () {
    const rest = InfraWorkspaceConfig.growthRestaurante;
    expect(rest.screens, contains(InfraScreen.aplicacoes));
    expect(InfraScreen.values.map((s) => s.label), isNot(contains('Versões do PDV')));
    final folhas = [for (final s in triforceNavSecoes(incluirOcultas: true)) for (final n in s.nos) ...n.folhas()];
    expect(
      folhas.where((n) => n.id == 'growth-restaurante-app-pdv').map((n) => (n.label, n.rota)),
      [('Growth Restaurante PDV', '/alinhamento/operacao/infra-ia/growth-restaurante/aplicacoes/pdv')],
    );
  });

  test('GrillOperation lê o JSON do servidor', () {
    final op = GrillOperation.fromJson({
      'resumo': {'restaurantesTotal': 2, 'restaurantesPagantes': 1, 'mrr': 70, 'semVender30d': 1},
      'restaurantes': [
        {'slug': 'braga', 'nome': 'Braga', 'pagamento': 'em_dia', 'mensalidade': 70, 'vendas30d': 4, 'receita30d': 400.5},
        {'slug': 'novo', 'nome': 'Novo', 'appName': 'Novo Grill', 'pagamento': 'teste', 'fiadoEmAberto': {'qtd': 2, 'total': 90}},
      ],
    });
    expect(op.summary.mrr, 70);
    expect(op.restaurants.first.isPaying, isTrue);
    expect(op.restaurants.first.revenue30d, 400.5);
    expect(op.restaurants.last.displayName, 'Novo Grill');
    expect(op.restaurants.last.isIdle, isTrue);
    expect(op.restaurants.last.openCreditTotal, 90);
  });
}
