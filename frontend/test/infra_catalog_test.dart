import 'dart:io';

import 'package:flow_os/core/router/routes_alinhamento.dart';
import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/data/imob_market_map.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_map.dart';
import 'package:flow_os/features/alinhamento/data/infra_competitors.dart';
import 'package:flow_os/features/alinhamento/data/infra_sector.dart';
import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';
import 'package:flow_os/features/alinhamento/presentation/nav_node.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Guarda de TODAS as infras do catálogo: uma infra nova em `InfraWorkspaceConfig.all` cai
/// automaticamente nestas verificações (chave, rotas, menu e vocabulário dos prompts).
void _paths(List<RouteBase> routes, Set<String> out) {
  for (final r in routes) {
    if (r is GoRoute) out.add(r.path);
    _paths(r.routes, out);
  }
}

void main() {
  final generated = InfraWorkspaceConfig.generated;

  test('chaves únicas, sem espaço, e a infra gerada tem telas', () {
    final keys = InfraWorkspaceConfig.all.map((c) => c.key).toList();
    expect(keys.toSet().length, keys.length, reason: 'chave de infra duplicada');
    for (final c in InfraWorkspaceConfig.all) {
      expect(RegExp(r'^[a-z0-9-]{1,40}$').hasMatch(c.key), isTrue, reason: '${c.key}: system_key inválida (máx. 40)');
    }
    expect(generated, isNotEmpty);
    for (final c in generated) {
      expect(c.screens.toSet().length, c.screens.length, reason: '${c.key}: tela repetida');
      expect(c.screens, contains(InfraScreen.mercado), reason: '${c.key}: o workspace nasce em Mercado');
    }
  });

  test('toda chave de infra existe no registro do servidor (system-workspace.js)', () {
    final file = File('../servidor/src/business/system-workspace.js');
    if (!file.existsSync()) {
      markTestSkipped('servidor/ não está ao lado do frontend');
      return;
    }
    final src = file.readAsStringSync();
    for (final c in InfraWorkspaceConfig.all) {
      expect(src, contains("'${c.key}'"), reason: '${c.key}: falta em SYSTEM_WORKSPACES no servidor');
    }
  });

  test('produtos com Odisseia iguais no app e no servidor', () {
    final file = File('../servidor/src/business/system-workspace.js');
    if (!file.existsSync()) {
      markTestSkipped('servidor/ não está ao lado do frontend');
      return;
    }
    final src = file.readAsStringSync();
    for (final c in InfraWorkspaceConfig.all) {
      final constante = '${c.key.replaceAll('-', '_').toUpperCase()}_KEY';
      final lista = RegExp('\\[$constante\\]:\\{[^\n]*products:\\[([^\\]]*)\\]').firstMatch(src)?.group(1);
      expect(lista, isNotNull, reason: '${c.key}: sem `products` em SYSTEM_WORKSPACES');
      final noServidor = [for (final m in RegExp("'([^']+)'").allMatches(lista!)) m.group(1)];
      expect(noServidor, [for (final p in c.odisseiaProducts) p.$1], reason: '${c.key}: produtos diferentes');
    }
  });

  test('toda tela da config tem rota, e toda rota do menu existe', () {
    final paths = <String>{};
    _paths(buildAlinhamentoRoutes(), paths);
    for (final c in generated) {
      for (final s in c.screens) {
        expect(paths, contains(c.screenPath(s)), reason: '${c.key}: sem rota para ${s.seg}');
      }
      if (c.screens.contains(InfraScreen.nichos)) {
        expect(paths, contains('${c.basePath}/nichos/:nicheId'));
        expect(paths, contains('${c.basePath}/nichos/:nicheId/editar'));
      }
      if (c.screens.contains(InfraScreen.infraestrutura)) {
        expect(paths, contains('${c.basePath}/infraestrutura/:camada'));
      }
    }

    final folhas = [for (final s in triforceNavSecoes(incluirOcultas: true)) for (final n in s.nos) ...n.folhas()];
    final ids = folhas.map((n) => n.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids de menu duplicados');
    for (final c in generated) {
      final doMenu = folhas.where((n) => n.rota?.startsWith('${c.basePath}/') ?? false).toList();
      for (final n in doMenu) {
        final rota = n.rota!;
        final existe = paths.contains(rota) ||
            // camada: .../infraestrutura/<seg> casa com .../infraestrutura/:camada
            (rota.startsWith('${c.basePath}/infraestrutura/') && paths.contains('${c.basePath}/infraestrutura/:camada')) ||
            // banco de dados: .../banco-de-dados/<tabela> casa com .../banco-de-dados/:tabela
            (rota.startsWith('${c.basePath}/banco-de-dados/') && paths.contains('${c.basePath}/banco-de-dados/:tabela')) ||
            // Odisseia por produto: .../odisseia/<produto> casa com .../odisseia/:produto
            c.odisseiaProducts.any((p) => rota == '${c.basePath}/odisseia/${p.$1}' && paths.contains('${c.basePath}/odisseia/:produto'));
        expect(existe, isTrue, reason: 'menu aponta para rota inexistente: $rota');
      }
      // Grupos (infraestrutura, aplicações) não têm folha própria: as folhas são as camadas/apps do grupo.
      // O Jarvis é o copilot flutuante: tem rota, mas não item de menu.
      for (final s in c.screens.where((s) => s != InfraScreen.infraestrutura && s != InfraScreen.aplicacoes && s != InfraScreen.jarvis)) {
        expect(doMenu.map((n) => n.rota), contains(c.screenPath(s)), reason: '${c.key}: ${s.seg} fora do menu');
      }
      if (c.screens.contains(InfraScreen.aplicacoes)) {
        for (final (seg, _, _) in kInfraApplications) {
          expect(doMenu.map((n) => n.rota), contains('${c.basePath}/aplicacoes/$seg'), reason: '${c.key}: app $seg fora do menu');
          expect(paths, contains('${c.basePath}/aplicacoes/$seg'), reason: '${c.key}: sem rota para o app $seg');
        }
      }
    }
  });

  test('prompts de cada infra não usam vocabulário de outro setor', () {
    const proibidas = ['imobili', 'corretor', 'imóve', 'COFECI'];
    for (final c in generated.where((c) => !identical(c.sector, kImobSector))) {
      const niche = MarketNiche(id: 'n', name: 'Nicho de teste', status: 'foco');
      final prompts = [
        buildImobMarketPrompt(sector: c.sector),
        buildCompetitorsPrompt(infraName: c.label, sector: c.sector),
        buildImobNichesPrompt(infraName: c.label, sector: c.sector),
        buildImobNichePrompt(niche, infraName: c.label, sector: c.sector),
        buildImobPainsPrompt(niche, infraName: c.label, sector: c.sector),
        buildImobNicheMapPrompt(niche, infraName: c.label, sector: c.sector),
        buildImobPersonaPrompt(infraName: c.label, sector: c.sector),
        buildImobBrandPrompt(infraName: c.label, sector: c.sector),
        buildImobMechanismOfferPrompt(infraName: c.label, sector: c.sector),
        buildImobPricingPrompt(infraName: c.label, sector: c.sector),
      ];
      for (final p in prompts) {
        for (final w in proibidas) {
          expect(p.toLowerCase(), isNot(contains(w.toLowerCase())), reason: '${c.key}: "$w" num prompt');
        }
      }
    }
  });
}
