import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';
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
    final secoes = triforceNavSecoes();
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
}
