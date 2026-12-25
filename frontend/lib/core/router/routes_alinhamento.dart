import 'package:flutter_riverpod/flutter_riverpod.dart' show Consumer;
import 'package:flutter/material.dart' show Color, ValueKey, Widget;
import 'package:go_router/go_router.dart';
import '../../features/alinhamento/data/visao.dart' show TipoVisao;
import '../../features/alinhamento/presentation/business_leads_screen.dart';
import '../../features/alinhamento/presentation/investimentos_screen.dart';
import '../../features/alinhamento/presentation/patrimonio_screen.dart';
import '../../features/alinhamento/presentation/rendimentos_ativos_screen.dart';
import '../../features/alinhamento/presentation/vision_board_screen.dart';
import '../../features/alinhamento/presentation/visao_form_screen.dart';
import '../../features/alinhamento/presentation/visao_detail_screen.dart';
import '../../features/alinhamento/presentation/identidades_screen.dart';
import '../../features/alinhamento/presentation/revisao_screen.dart';
import '../../features/alinhamento/presentation/pilares_screen.dart';
import '../../features/alinhamento/presentation/habitos_screen.dart';
import '../../features/alinhamento/presentation/habito_stats_screen.dart';
import '../../features/alinhamento/presentation/projetos_screen.dart';
import '../../features/alinhamento/presentation/tarefas_screen.dart';
import '../../features/alinhamento/presentation/tarefa_form_screen.dart';
import '../../features/alinhamento/presentation/tarefa_detail_screen.dart';
import '../../features/alinhamento/presentation/cadastros_screen.dart';
import '../../features/alinhamento/presentation/triforce_screen.dart';
import '../../features/alinhamento/presentation/triforce_brand_studio_screen.dart';
import '../../features/alinhamento/presentation/inicio_screen.dart';
import '../../features/alinhamento/presentation/lei_da_atracao_screen.dart';
import '../../features/alinhamento/presentation/capsulas_screen.dart';
import '../../features/alinhamento/presentation/business_screen.dart';
import '../../features/alinhamento/presentation/business_iptv_screen.dart';
import '../../features/alinhamento/presentation/business_niches_hub_screen.dart';
import '../../features/alinhamento/presentation/business_products_screen.dart';
import '../../features/alinhamento/presentation/entradas_screen.dart';
import '../../features/alinhamento/presentation/saidas_screen.dart';
import '../../features/alinhamento/presentation/contas_screen.dart';
import '../../features/alinhamento/presentation/relatorios_screen.dart';
import '../../features/alinhamento/presentation/areas_categorias_screen.dart';
import '../../features/alinhamento/presentation/emprestimos_screen.dart';
import '../../features/alinhamento/presentation/planejamento_financeiro_screen.dart';
import '../../features/alinhamento/presentation/consultoria_screen.dart';
import '../../features/alinhamento/presentation/offer_details_screen.dart';
import '../../features/alinhamento/presentation/offer_editor_screen.dart';
import '../../features/alinhamento/presentation/niche_playbook_screen.dart';
import '../../features/alinhamento/presentation/commercial_pitch_deck_screen.dart';
import '../../features/alinhamento/data/playbook_data.dart';
import '../../features/alinhamento/data/business.dart' show BizOffer;
import '../../features/alinhamento/presentation/mentor_route.dart';
import '../../features/alinhamento/presentation/memory_screen.dart';
import '../../features/alinhamento/presentation/triforce_operacao_screen.dart';
import '../../features/alinhamento/presentation/triforce_domains_screen.dart';
import '../../features/alinhamento/presentation/triforce_chips_screen.dart';
import '../../features/alinhamento/presentation/triforce_corretorlink_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_app_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_sites_screen.dart';
import '../../features/alinhamento/presentation/triforce_clientes_leads_screen.dart';
import '../../features/alinhamento/presentation/triforce_growth_restaurante_client_detail_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_clients_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_support_screen.dart';
import '../../features/alinhamento/presentation/infra_workspace_config.dart';
import '../../features/alinhamento/presentation/triforce_infra_mind_map_screen.dart';
import '../../features/alinhamento/presentation/infra_product_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_niche_common.dart' show InfraWorkspaceHost;
import '../../features/alinhamento/presentation/triforce_imobgrowth_market_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_niches_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_niche_focus_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_niche_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_personas_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_pricing_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_pains_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_playbook_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_offer_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_brand_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_infra_layer_screen.dart';
import '../../features/alinhamento/presentation/business_pricing_screen.dart';
import '../../features/alinhamento/presentation/business_reports_screen.dart';
import '../../features/alinhamento/presentation/triforce_bioflow_versions_screen.dart';
import '../../features/alinhamento/presentation/triforce_bioflow_reports_screen.dart';
import '../../features/bioflow/presentation/bioflow_screen.dart';
import '../../features/alinhamento/presentation/triforce_self_versions_screen.dart';
import '../../features/alinhamento/presentation/triforce_self_reports_screen.dart';
import '../../features/alinhamento/presentation/triforce_fitflow_versions_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_commands_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_history_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_plans_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_vehicles_screen.dart';
import '../../features/alinhamento/presentation/triforce_fitflow_users_screen.dart';
import '../../features/alinhamento/presentation/triforce_plataformas_conexoes_screen.dart';
import '../../features/alinhamento/presentation/triforce_fitflow_user_detail_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_users_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_user_detail_screen.dart';
import '../../features/alinhamento/presentation/triforce_agenda_users_screen.dart';
import '../../features/alinhamento/presentation/triforce_agenda_user_detail_screen.dart';
import '../../features/alinhamento/presentation/triforce_agenda_image_library_screen.dart';
import '../../features/alinhamento/presentation/triforce_platform_finance_screens.dart';
import '../../features/alinhamento/presentation/triforce_agenda_tasks_screen.dart';
import '../../features/alinhamento/presentation/triforce_marketing_screens.dart';
import '../../features/alinhamento/presentation/odisseia_screen.dart';
import '../../features/alinhamento/presentation/estrategia_screen.dart';
import '../../features/alinhamento/data/bu_odisseia_io.dart' show kOdisseiaAlvos;
import '../../features/alinhamento/presentation/triforce_capital_screen.dart';
import '../../features/alinhamento/presentation/triforce_equipe_screen.dart';
import '../../features/alinhamento/presentation/triforce_infraestruturas_screen.dart';
import '../../features/alinhamento/presentation/triforce_regiao_screen.dart';
import '../../features/alinhamento/presentation/triforce_platform_users_screen.dart';
import '../../features/alinhamento/presentation/triforce_vps_monitor_screen.dart';
import '../../features/alinhamento/presentation/triforce_api_usage_screen.dart';
import '../../features/alinhamento/presentation/triforce_fitflow_reports_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_reports_screen.dart';
import '../../features/alinhamento/presentation/triforce_sentinela_versions_screen.dart';
import '../../features/alinhamento/presentation/triforce_autoflow_versions_screen.dart';
import '../../features/alinhamento/presentation/triforce_autoflow_reports_screen.dart';
import '../../features/alinhamento/presentation/triforce_platform_costs_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_niche_economics.dart' show NicheCostsMirror;
import '../../features/alinhamento/presentation/tribo_screen.dart';
import '../../features/alinhamento/presentation/piramide_screen.dart';
import '../../features/alinhamento/presentation/horizontes_screen.dart';
import '../../features/alinhamento/presentation/ciclos_screen.dart';
import '../../features/alinhamento/presentation/pessoas_screen.dart';
import '../../features/alinhamento/presentation/zona_screen.dart';
import '../../features/alinhamento/presentation/reforco_screen.dart';
import '../../features/alinhamento/presentation/governantes_screen.dart';
import '../../features/alinhamento/presentation/valor_screens.dart';
import '../../features/alinhamento/presentation/yinyang_screen.dart';
import '../../features/alinhamento/presentation/visoes_infinitas_screen.dart';
import '../../features/alinhamento/presentation/semana_ideal_screen.dart';
import '../../features/alinhamento/presentation/rituais_screen.dart';
import '../../features/alinhamento/presentation/planos_screen.dart';
import '../../features/alinhamento/presentation/zona_alinhamento_screen.dart';
import '../../features/alinhamento/presentation/planner_screen.dart';
import '../../features/alinhamento/presentation/plano_agil_screen.dart';
import '../../features/alinhamento/presentation/zona_acao_screen.dart';
import '../../features/alinhamento/presentation/resultados_screen.dart';
import '../../features/alinhamento/presentation/trimestre_screen.dart';
import '../../features/alinhamento/presentation/trimestres_screen.dart';
import '../../features/alinhamento/presentation/semanas_screen.dart';
import '../../features/alinhamento/presentation/meses_screen.dart';
import '../../features/alinhamento/presentation/anos_screen.dart';
import '../../features/alinhamento/presentation/metas_planner_screen.dart';
import '../../features/alinhamento/presentation/mapa_screen.dart';
import '../../features/alinhamento/presentation/zona_revisao_screen.dart';
import '../../features/alinhamento/presentation/comece_screen.dart';
import '../../features/alinhamento/presentation/configuracoes_screen.dart';
import '../../features/alinhamento/presentation/aln_page_widgets.dart'
    show AlnScaffold, AlnBottomNav;
import '../../features/alinhamento/presentation/assistente_bot.dart';
import '../../features/leads/presentation/fga_leads_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_kpis_screen.dart';
import '../../features/alinhamento/presentation/dias_screen.dart';
import '../../features/alinhamento/presentation/checkin_matinal_screen.dart';
import '../../features/alinhamento/presentation/fechamento_dia_screen.dart';
import '../../features/alinhamento/presentation/gratidao_screen.dart';
import '../../features/alinhamento/presentation/cardapio_screen.dart';
import '../../features/alinhamento/presentation/corridas_screen.dart';
import '../../features/alinhamento/presentation/sono_screen.dart';
import '../../features/alinhamento/presentation/rotina_vital_screen.dart';
import '../../features/alinhamento/presentation/bem_estar_screen.dart';
import '../../features/alinhamento/data/zona.dart' show EtapaZona;
import '../../features/alinhamento/presentation/projeto_form_screen.dart';
import '../../features/alinhamento/presentation/projeto_detail_screen.dart';
import '../../features/alinhamento/presentation/conquistas_screen.dart';
import '../../features/alinhamento/presentation/habilidades_screen.dart';
import '../../features/alinhamento/presentation/habilidade_form_screen.dart';
import '../../features/alinhamento/presentation/habilidade_detail_screen.dart';
import '../../features/alinhamento/presentation/conquista_form_screen.dart';
import '../../features/alinhamento/presentation/meta_form_screen.dart';
import '../../features/alinhamento/presentation/meta_detail_screen.dart';
import '../../features/alinhamento/data/identidade.dart' show CicloMeta;
import '../../features/alinhamento/presentation/habito_form_screen.dart';
import '../../features/alinhamento/presentation/pilar_form_screen.dart';
import '../../features/alinhamento/presentation/pilar_detail_screen.dart';
import '../../features/alinhamento/presentation/identidade_form_screen.dart';
import '../../features/alinhamento/presentation/identidade_detail_screen.dart';
import '../../features/dashboard/presentation/flowos_mindmaps_screen.dart';
import '../../features/dashboard/presentation/flowos_mindmap_editor_screen.dart';
import '../../features/dashboard/presentation/mindmap_api.dart';
import '../../features/alinhamento/presentation/infra_jarvis_screen.dart';
import '../../features/alinhamento/presentation/triforce_imobgrowth_manuals_screen.dart';
import '../../features/alinhamento/presentation/posicionamento_instagram_screen.dart';
import '../../features/alinhamento/presentation/posicionamento_jarvis_screen.dart';
import '../../features/alinhamento/presentation/infra_grill_pdv_screen.dart';
import '../../features/alinhamento/presentation/infra_grill_app_screen.dart';
import '../../features/alinhamento/presentation/infra_site_screen.dart';
import '../../features/alinhamento/presentation/infra_overview_screen.dart';
import '../../features/alinhamento/presentation/infra_finance_overview_screen.dart';
import '../../features/alinhamento/presentation/infra_competitors_screen.dart';
import '../../features/alinhamento/presentation/triforce_infra_mapping_screen.dart';
import '../../features/alinhamento/presentation/triforce_infra_positioning_screen.dart';
import '../../features/alinhamento/presentation/imob_database_screen.dart';
import '../../features/alinhamento/data/imob_database.dart';
import '../../features/alinhamento/presentation/funil_vendas_screen.dart';
import '../../features/alinhamento/presentation/empresa_financeiro_screen.dart';
import '../../features/alinhamento/presentation/placar_dia_screen.dart';
import '../../features/alinhamento/presentation/funil_detalhe_screen.dart';
import '../../features/alinhamento/presentation/infra_connections_screen.dart';

/// Rotas de uma infra gerada por [InfraWorkspaceConfig.screens] (Triforce › Infraestruturas de IA).
/// Reaproveitam as telas do ImobGrowth dentro de um [InfraWorkspaceHost], que troca o workspace e
/// os textos. Estáticas antes das irmãs com parâmetro (`nichos` antes de `nichos/:nicheId`).
/// Para criar outra infra, basta registrá-la em `InfraWorkspaceConfig.all` com `screens`.
List<RouteBase> _buildInfraRoutes(InfraWorkspaceConfig cfg) {
  final base = cfg.basePath;
  final id = cfg.key.replaceAll('-', '_');
  String name(String s) => 'alinhamento_operacao_${id}_$s';
  Widget host(Widget child) => InfraWorkspaceHost(config: cfg, child: child);

  List<RouteBase> routesOf(InfraScreen s) => switch (s) {
        InfraScreen.visaoGeral => [
            GoRoute(
              path: '$base/visao-geral',
              name: name('visao_geral'),
              builder: (context, state) => host(const InfraOverviewScreen()),
            ),
          ],
        InfraScreen.odisseia => [
            GoRoute(
              path: '$base/odisseia',
              name: name('odisseia'),
              builder: (context, state) => host(const InfraOdisseiaScreen()),
            ),
            GoRoute(
              path: '$base/odisseia/:produto',
              name: name('odisseia_produto'),
              redirect: (context, state) =>
                  cfg.odisseiaProducts.any((p) => p.$1 == state.pathParameters['produto']) ? null : '$base/odisseia',
              builder: (context, state) => host(InfraOdisseiaScreen(produto: state.pathParameters['produto'] ?? '')),
            ),
          ],
        InfraScreen.estrategia => [
            GoRoute(
              path: '$base/estrategia',
              name: name('estrategia'),
              builder: (context, state) => host(const EstrategiaScreen()),
            ),
            for (final (tipo, _) in kOdisseiaAlvos)
              GoRoute(
                path: '$base/estrategia/$tipo',
                name: name('estrategia_$tipo'),
                builder: (context, state) => host(EstrategiaScreen(key: ValueKey(tipo), tipo: tipo)),
              ),
          ],
        InfraScreen.funilVendas => [
            GoRoute(
              path: '$base/funil-de-vendas',
              name: name('funil'),
              builder: (context, state) => host(FunilVendasScreen(infra: cfg)),
            ),
            GoRoute(
              path: '$base/funil-de-vendas/:id',
              name: name('funil_detalhe'),
              builder: (context, state) => host(FunilDetalheScreen(id: state.pathParameters['id'] ?? '', infra: cfg)),
            ),
          ],
        InfraScreen.mapeamento => [
            GoRoute(
              path: '$base/mapeamento',
              name: name('mapeamento'),
              builder: (context, state) => host(const InfraMappingScreen()),
            ),
          ],
        InfraScreen.mercado => [
            GoRoute(
              path: '$base/mercado',
              name: name('mercado'),
              builder: (context, state) => host(const TriforceImobGrowthMarketScreen()),
            ),
          ],
        InfraScreen.concorrentes => [
            GoRoute(
              path: '$base/concorrentes',
              name: name('concorrentes'),
              builder: (context, state) => host(const InfraCompetitorsScreen()),
            ),
          ],
        InfraScreen.nichos => [
            GoRoute(
              path: '$base/nichos',
              name: name('nichos'),
              builder: (context, state) => host(const TriforceImobGrowthNichesScreen()),
            ),
            GoRoute(
              path: '$base/nichos/:nicheId',
              name: name('nicho'),
              builder: (context, state) =>
                  host(TriforceImobGrowthNicheFocusScreen(nicheId: state.pathParameters['nicheId'] ?? '')),
            ),
            GoRoute(
              path: '$base/nichos/:nicheId/editar',
              name: name('nicho_editar'),
              builder: (context, state) =>
                  host(TriforceImobGrowthNicheScreen(nicheId: state.pathParameters['nicheId'] ?? '')),
            ),
          ],
        InfraScreen.dores => [
            GoRoute(
              path: '$base/dores',
              name: name('dores'),
              builder: (context, state) => host(const TriforceImobGrowthPainsScreen()),
            ),
          ],
        InfraScreen.personas => [
            GoRoute(
              path: '$base/personas',
              name: name('personas'),
              builder: (context, state) => host(const TriforceImobGrowthPersonasScreen()),
            ),
          ],
        InfraScreen.posicionamento => [
            GoRoute(
              path: '$base/posicionamento',
              name: name('posicionamento'),
              builder: (context, state) => host(const InfraPositioningScreen()),
            ),
          ],
        InfraScreen.marca => [
            GoRoute(
              path: '$base/marca',
              name: name('marca'),
              builder: (context, state) => host(const TriforceImobGrowthBrandScreen()),
            ),
          ],
        InfraScreen.manuais => [
            GoRoute(
              path: '$base/manuais',
              name: name('manuais'),
              builder: (context, state) => host(const TriforceImobGrowthManualsScreen()),
            ),
          ],
        InfraScreen.oferta => [
            GoRoute(
              path: '$base/oferta',
              name: name('oferta'),
              builder: (context, state) => host(const TriforceImobGrowthOfferScreen()),
            ),
          ],
        InfraScreen.infraestrutura => [
            GoRoute(
              path: '$base/infraestrutura',
              name: name('infraestrutura'),
              redirect: (context, state) => '$base/infraestrutura/dados',
            ),
            // Recursos (estáticas antes de `:camada`): só infras com app GrillFlow têm o Site.
            if (cfg.hasGrillApp) ...[
              GoRoute(
                path: '$base/infraestrutura/recursos',
                name: name('infraestrutura_recursos'),
                redirect: (context, state) => '$base/infraestrutura/recursos/${kInfraResources.first.$1}',
              ),
              GoRoute(
                path: '$base/infraestrutura/recursos/site',
                name: name('infraestrutura_recursos_site'),
                builder: (context, state) => host(const InfraSiteScreen()),
              ),
            ],
            GoRoute(
              path: '$base/infraestrutura/conexoes',
              name: name('infraestrutura_conexoes'),
              builder: (context, state) => host(const InfraConnectionsScreen()),
            ),
            GoRoute(
              path: '$base/infraestrutura/:camada',
              name: name('infraestrutura_camada'),
              redirect: (context, state) => kInfraLayers.any((l) => l.$1 == state.pathParameters['camada'])
                  ? null
                  : '$base/infraestrutura/dados',
              builder: (context, state) =>
                  host(TriforceImobGrowthInfraLayerScreen(layerId: state.pathParameters['camada'] ?? 'dados')),
            ),
          ],
        InfraScreen.mapaMental => [
            GoRoute(
              path: '$base/mapa-mental',
              name: name('mapa_mental'),
              builder: (context, state) => host(const TriforceInfraMindMapScreen()),
            ),
          ],
        InfraScreen.jarvis => [
            GoRoute(
              path: '$base/jarvis',
              name: name('jarvis'),
              builder: (context, state) => host(const InfraJarvisScreen()),
            ),
          ],
        // Cada infra tem o seu Banco de Módulos (filtrado por `product` = chave da infra).
        InfraScreen.modulos => [
            GoRoute(
              path: '$base/modulos',
              name: name('modulos'),
              builder: (context, state) => host(BusinessScreen(initialTab: 1, moduleProduct: cfg.key)),
            ),
          ],
        InfraScreen.precificacao => [
            GoRoute(
              path: '$base/precificacao',
              name: name('precificacao'),
              builder: (context, state) => host(const TriforceImobGrowthPricingScreen()),
            ),
          ],
        InfraScreen.relatorios => [
            GoRoute(
              path: '$base/relatorios',
              name: name('relatorios'),
              builder: (context, state) => host(const BusinessReportsScreen(onlyImob: true)),
            ),
          ],
        InfraScreen.tarefas => [
            GoRoute(
              path: '$base/tarefas',
              name: name('tarefas'),
              builder: (context, state) => Consumer(
                // Nome salvo em Marca; palavras-chave e tag seguem o padrão para não perder tarefas já ligadas.
                builder: (context, ref, _) => TriforceAgendaTasksScreen(
                  productName: infraDisplayName(ref, cfg),
                  keywords: cfg.taskKeywords,
                  tag: cfg.taskTag,
                  accentColor: cfg.accent,
                  navIndex: AlnBottomNav.infraIa,
                ),
              ),
            ),
            GoRoute(
              path: '$base/tarefas/:id',
              name: name('tarefa_editar'),
              builder: (context, state) => host(TarefaFormScreen(
                tarefaId: state.pathParameters['id']!,
                rotaLista: '$base/tarefas',
              )),
            ),
          ],
        InfraScreen.clientes => [
            GoRoute(
              path: '$base/clientes',
              name: name('clientes'),
              // Clientes e usuários das infras moram na página unificada Operação › Clientes & Leads.
              redirect: (context, state) => clientesLeadsPath(),
            ),
          ],
        InfraScreen.aplicacoes => [
            GoRoute(
              path: '$base/aplicacoes',
              name: name('aplicacoes'),
              redirect: (context, state) => '$base/aplicacoes/${kInfraApplications.first.$1}',
            ),
            GoRoute(
              path: '$base/aplicacoes/pdv',
              name: name('aplicacoes_pdv'),
              builder: (context, state) => host(const InfraGrillPdvScreen()),
            ),
            GoRoute(
              path: '$base/aplicacoes/app',
              name: name('aplicacoes_app'),
              builder: (context, state) => host(const InfraGrillAppScreen()),
            ),
            // Rota antiga "Versões do PDV": links e favoritos continuam valendo.
            GoRoute(
              path: '$base/versoes',
              name: name('versoes'),
              redirect: (context, state) => '$base/aplicacoes/pdv',
            ),
          ],
        InfraScreen.usuarios => [
            GoRoute(
              path: '$base/usuarios',
              name: name('usuarios'),
              builder: (context, state) => cfg.hasImobApp
                  ? const TriforcePlatformUsersScreen(platformSlug: 'imobgrowth')
                  : cfg.hasGrillApp
                      ? const TriforcePlatformUsersScreen(platformSlug: 'grillflow')
                      : cfg.platformSlug == 'fitflow'
                          ? const TriforceFitflowUsersScreen()
                          : TriforcePlatformUsersScreen(platformSlug: cfg.platformSlug!),
            ),
          ],
        InfraScreen.financeiro => [
            GoRoute(
              path: '$base/financeiro/visao-geral',
              name: name('financeiro_visao_geral'),
              builder: (context, state) => host(const InfraFinanceOverviewScreen()),
            ),
            for (final (i, seg) in const [(0, ''), (1, '/investimentos'), (2, '/estoque')])
              GoRoute(
                path: '$base/financeiro$seg',
                name: name(i == 0 ? 'financeiro' : 'financeiro_${seg.substring(1)}'),
                builder: (context, state) => host(Consumer(
                  builder: (context, ref, _) => TriforcePlatformCostsScreen(
                    platformSlug: cfg.key,
                    platformTitle: infraDisplayName(ref, cfg),
                    aba: i,
                    custoPorCliente: const NicheCostsMirror(),
                  ),
                )),
              ),
          ],
      };

  return [
    for (final s in cfg.screens) ...routesOf(s),
    // Banco de dados: só o ImobGrowth.
    if (cfg.hasImobApp) ...[
      GoRoute(
        path: '$base/banco-de-dados',
        name: name('banco_de_dados'),
        redirect: (context, state) => '$base/banco-de-dados/${kImobDbTables.first.$1}',
      ),
      GoRoute(
        path: '$base/banco-de-dados/:tabela',
        name: name('banco_de_dados_tabela'),
        redirect: (context, state) => kImobDbTables.any((t) => t.$1 == state.pathParameters['tabela'])
            ? null
            : '$base/banco-de-dados',
        builder: (context, state) {
          final table = state.pathParameters['tabela'] ?? kImobDbTables.first.$1;
          // A chave zera busca, ordem e página ao trocar de tabela.
          return host(ImobDatabaseScreen(key: ValueKey(table), table: table));
        },
      ),
    ],
  ];
}

/// Rotas de todas as infras geradas por config.
List<RouteBase> buildInfraWorkspaceRoutes() => [
      for (final cfg in InfraWorkspaceConfig.generated) ...[
        ..._buildInfraRoutes(cfg),
        // Produto criado no mapa mental da infra, ainda sem tela própria.
        GoRoute(
          path: '${cfg.basePath}/produtos/:nodeId',
          name: 'alinhamento_operacao_${cfg.key.replaceAll('-', '_')}_produto',
          builder: (context, state) => InfraWorkspaceHost(
            config: cfg,
            child: InfraProductScreen(config: cfg, nodeId: state.pathParameters['nodeId']!),
          ),
        ),
      ],
    ];

List<RouteBase> buildAlinhamentoRoutes() => [
  // === ROTAS: ALINHAMENTO ===
  // Habilidades Valiosas — /nova antes de /:id.
  GoRoute(
    path: '/alinhamento/habilidades',
    name: 'alinhamento_habilidades',
    builder: (context, state) => const HabilidadesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/habilidades/nova',
    name: 'alinhamento_habilidade_nova',
    redirect: (context, state) => '/alinhamento/habilidades',
  ),
  GoRoute(
    path: '/alinhamento/habilidades/:id',
    name: 'alinhamento_habilidade_detalhe',
    builder: (context, state) =>
        HabilidadeDetailScreen(habilidadeId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/habilidades/:id/editar',
    name: 'alinhamento_habilidade_editar',
    builder: (context, state) =>
        HabilidadeFormScreen(habilidadeId: state.pathParameters['id']!),
  ),
  // Conquistas da Jornada — /nova antes de /:id.
  GoRoute(
    path: '/alinhamento/conquistas',
    name: 'alinhamento_conquistas',
    builder: (context, state) => const ConquistasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/conquistas/nova',
    name: 'alinhamento_conquista_nova',
    builder: (context, state) => const ConquistaFormScreen(),
  ),
  GoRoute(
    path: '/alinhamento/conquistas/:id',
    name: 'alinhamento_conquista_editar',
    builder: (context, state) =>
        ConquistaFormScreen(conquistaId: state.pathParameters['id']!),
  ),
  // Metas — /nova antes de /:id.
  GoRoute(
    path: '/alinhamento/rituais',
    name: 'alinhamento_rituais',
    builder: (context, state) => const RituaisScreen(),
  ),
  GoRoute(
    path: '/alinhamento/rituais/novo',
    name: 'alinhamento_ritual_novo',
    builder: (context, state) => const RitualFormScreen(),
  ),
  GoRoute(
    path: '/alinhamento/rituais/:id',
    name: 'alinhamento_ritual',
    builder: (context, state) =>
        RitualFormScreen(ritualId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/rituais/:id/executar',
    name: 'alinhamento_ritual_executar',
    builder: (context, state) => RitualExecucaoScreen(
      ritualId: state.pathParameters['id']!,
      taskId: state.uri.queryParameters['tarefa'],
      tarefaTitulo: state.uri.queryParameters['titulo'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/bem-estar',
    name: 'alinhamento_bem_estar',
    builder: (context, state) => const BemEstarScreen(),
  ),
  GoRoute(
    path: '/alinhamento/rotina-vital',
    name: 'alinhamento_rotina_vital',
    builder: (context, state) => const RotinaVitalScreen(),
  ),
  GoRoute(
    path: '/alinhamento/sono',
    name: 'alinhamento_sono',
    builder: (context, state) => const SonoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/corridas',
    name: 'alinhamento_corridas',
    builder: (context, state) => const CorridasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/corridas/nova',
    name: 'alinhamento_corrida_nova',
    builder: (context, state) =>
        CorridaFormScreen(dia: state.uri.queryParameters['dia']),
  ),
  GoRoute(
    path: '/alinhamento/corridas/:id',
    name: 'alinhamento_corrida',
    builder: (context, state) =>
        CorridaFormScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/cardapio',
    name: 'alinhamento_cardapio',
    builder: (context, state) => const CardapioScreen(),
  ),
  GoRoute(
    path: '/alinhamento/cardapio/item/novo',
    name: 'alinhamento_cardapio_item_novo',
    builder: (context, state) => const AlimentoFormScreen(),
  ),
  GoRoute(
    path: '/alinhamento/cardapio/item/:id',
    name: 'alinhamento_cardapio_item',
    builder: (context, state) =>
        AlimentoFormScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/cardapio/refeicao/nova',
    name: 'alinhamento_cardapio_refeicao_nova',
    builder: (context, state) => const RefeicaoFormScreen(),
  ),
  GoRoute(
    path: '/alinhamento/cardapio/refeicao/:id',
    name: 'alinhamento_cardapio_refeicao',
    builder: (context, state) =>
        RefeicaoFormScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/gratidao',
    name: 'alinhamento_gratidao',
    builder: (context, state) => const GratidaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/gratidao/:id',
    name: 'alinhamento_gratidao_detalhe',
    builder: (context, state) =>
        GratidaoDetalheScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/checkin',
    name: 'alinhamento_checkin',
    builder: (context, state) =>
        CheckinMatinalScreen(gate: state.uri.queryParameters['gate'] == '1'),
  ),
  GoRoute(
    path: '/alinhamento/fechamento',
    name: 'alinhamento_fechamento',
    builder: (context, state) => FechamentoDiaScreen(
      gate: state.uri.queryParameters['gate'] == '1',
      dia: state.uri.queryParameters['dia'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/dia',
    name: 'alinhamento_dia_hoje',
    builder: (context, state) {
      final now = DateTime.now();
      final hoje = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      return DiaFormScreen(
        dia: state.uri.queryParameters['data'] ?? hoje,
        autoAbrirCheckin: state.uri.queryParameters['checkin'] == '1',
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/dias',
    name: 'alinhamento_dias',
    builder: (context, state) =>
        DiasScreen(cicloId: state.uri.queryParameters['ciclo']),
  ),
  GoRoute(
    path: '/alinhamento/dias/:dia',
    name: 'alinhamento_dia',
    builder: (context, state) =>
        DiaFormScreen(dia: state.pathParameters['dia']!),
  ),
  GoRoute(
    path: '/alinhamento/zona',
    name: 'alinhamento_zona',
    builder: (context, state) => const ZonaAlinhamentoScreen(),
  ),
  // 🧠 Mapas Mentais (o mesmo editor do FGA OS, com os dados do Triforce).
  GoRoute(
    path: '/alinhamento/mapas-mentais',
    name: 'alinhamento_mapas_mentais',
    // Faz parte do 2º Cérebro: a barra destaca o 2º Cérebro.
    builder: (context, state) => const AlnScaffold(
      navIndex: AlnBottomNav.cerebro,
      mostrarAssistente: false,
      body: FlowOSMindMapsScreen(api: MindMapApi.triforce),
    ),
  ),
  GoRoute(
    path: '/alinhamento/mapas-mentais/:mapId',
    name: 'alinhamento_mapa_mental',
    builder: (context, state) => FlowOSMindMapEditorScreen(
      mapId: state.pathParameters['mapId'] ?? '',
      initialMap: state.extra is Map
          ? Map<String, dynamic>.from(state.extra as Map)
          : null,
      api: MindMapApi.triforce,
    ),
  ),
  GoRoute(
    path: '/alinhamento/configuracoes',
    name: 'alinhamento_configuracoes',
    builder: (context, state) => const ConfiguracoesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/comece',
    name: 'alinhamento_comece',
    builder: (context, state) =>
        ComeceAquiScreen(forcar: state.uri.queryParameters['ver'] == '1'),
  ),
  GoRoute(
    path: '/alinhamento/revisao',
    name: 'alinhamento_revisao',
    builder: (context, state) => ZonaRevisaoScreen(abrir: state.uri.queryParameters['abrir']),
  ),
  GoRoute(
    path: '/alinhamento/mapa',
    name: 'alinhamento_mapa',
    builder: (context, state) => const MapaDecomposicaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/metas-planner',
    name: 'alinhamento_metas_planner',
    builder: (context, state) => const MetasPlannerScreen(),
  ),
  GoRoute(
    path: '/alinhamento/anos',
    name: 'alinhamento_anos',
    builder: (context, state) => const AnosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/anos/:ano',
    name: 'alinhamento_ano',
    builder: (context, state) => AnoScreen(
      ano:
          int.tryParse(state.pathParameters['ano'] ?? '') ??
          DateTime.now().year,
    ),
  ),
  GoRoute(
    path: '/alinhamento/meses',
    name: 'alinhamento_meses',
    builder: (context, state) => const MesesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/trimestres',
    name: 'alinhamento_trimestres',
    builder: (context, state) => const TrimestresScreen(),
  ),
  GoRoute(
    path: '/alinhamento/trimestre/revisao',
    name: 'alinhamento_trimestre_revisao',
    builder: (context, state) => TrimestreRevisaoScreen(
      cicloId: state.uri.queryParameters['ciclo'] ?? '',
    ),
  ),
  GoRoute(
    path: '/alinhamento/semanas',
    name: 'alinhamento_semanas',
    builder: (context, state) => const SemanasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/semanas/:inicio',
    name: 'alinhamento_semana_registro',
    builder: (context, state) =>
        SemanaRegistroScreen(inicio: state.pathParameters['inicio']!),
  ),
  GoRoute(
    path: '/alinhamento/trimestre',
    name: 'alinhamento_trimestre',
    builder: (context, state) =>
        TrimestreScreen(cicloId: state.uri.queryParameters['ciclo'] ?? ''),
  ),
  GoRoute(
    path: '/alinhamento/resultados',
    name: 'alinhamento_resultados',
    // Unificada: Ciclos & Resultados agora é a Revisão de Ciclos.
    redirect: (context, state) => '/alinhamento/revisao',
  ),
  GoRoute(
    path: '/alinhamento/resultados/mes',
    name: 'alinhamento_resultados_mes',
    builder: (context, state) =>
        MesScreen(mes: state.uri.queryParameters['mes'] ?? ''),
  ),
  GoRoute(
    path: '/alinhamento/resultados/refinamentos',
    name: 'alinhamento_resultados_refinamentos',
    builder: (context, state) => const RefinamentosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/semana',
    name: 'alinhamento_semana',
    // Unificada: o Planejamento Semanal agora vive no item Semana da Revisão de Ciclos.
    redirect: (context, state) => '/alinhamento/revisao?abrir=semana',
  ),
  GoRoute(
    path: '/alinhamento/acao',
    name: 'alinhamento_acao',
    builder: (context, state) => const ZonaAcaoScreen(),
  ),
  // Planner de Ação ⚡ (estáticas antes de /:id).
  GoRoute(
    path: '/alinhamento/planner',
    name: 'alinhamento_planner',
    builder: (context, state) => const PlannerScreen(),
  ),
  GoRoute(
    path: '/alinhamento/planner/novo',
    name: 'alinhamento_planner_novo',
    // Plano poderoso só nasce pelo 🤖 Tri.
    builder: (context, state) => const AssistenteRedirectScreen(fluxo: 'plano'),
  ),
  GoRoute(
    path: '/alinhamento/planner/kaizen',
    name: 'alinhamento_planner_kaizen',
    builder: (context, state) => const KaizenScreen(),
  ),
  GoRoute(
    path: '/alinhamento/planner/:id',
    name: 'alinhamento_planner_plano',
    builder: (context, state) => PlanoAgilScreen(
      id: state.pathParameters['id']!,
      aba: state.uri.queryParameters['aba'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/calendario',
    name: 'alinhamento_calendario',
    builder: (context, state) => const CalendarioVitalScreen(),
  ),
  GoRoute(
    path: '/alinhamento/planner-financeiro',
    name: 'alinhamento_planner_financeiro',
    builder: (context, state) => const PlannerFinanceiroScreen(),
  ),
  GoRoute(
    path: '/alinhamento/entradas',
    name: 'alinhamento_entradas',
    builder: (context, state) => const EntradasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/saidas',
    name: 'alinhamento_saidas',
    builder: (context, state) => const SaidasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/contas',
    name: 'alinhamento_contas',
    builder: (context, state) => const ContasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/relatorios',
    name: 'alinhamento_relatorios',
    builder: (context, state) => const RelatoriosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/areas-categorias',
    name: 'alinhamento_areas_categorias',
    builder: (context, state) => const AreasCategoriasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/emprestimos',
    name: 'alinhamento_emprestimos',
    builder: (context, state) => const EmprestimosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/planejamento',
    name: 'alinhamento_planejamento',
    builder: (context, state) => const PlanejamentoFinanceiroScreen(),
  ),
  GoRoute(
    path: '/alinhamento/patrimonio',
    name: 'alinhamento_patrimonio',
    builder: (context, state) => const PatrimonioScreen(),
  ),
  GoRoute(
    path: '/alinhamento/investimentos',
    name: 'alinhamento_investimentos',
    builder: (context, state) => const InvestimentosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/rendimentos-ativos',
    name: 'alinhamento_rendimentos_ativos',
    builder: (context, state) => const RendimentosAtivosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/gamificacao',
    name: 'alinhamento_gamificacao',
    builder: (context, state) => const GamificacaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/diario',
    name: 'alinhamento_diario',
    builder: (context, state) => const DiarioScreen(),
  ),
  GoRoute(
    path: '/alinhamento/diario/novo',
    name: 'alinhamento_diario_novo',
    builder: (context, state) => DiarioFormScreen(
      projectId: state.uri.queryParameters['projeto'],
      taskId: state.uri.queryParameters['tarefa'],
      titulo: state.uri.queryParameters['titulo'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/diario/:id',
    name: 'alinhamento_diario_registro',
    builder: (context, state) =>
        DiarioFormScreen(registroId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/fatores',
    name: 'alinhamento_fatores',
    builder: (context, state) => const FatoresScreen(),
  ),
  GoRoute(
    path: '/alinhamento/semana-ideal',
    name: 'alinhamento_semana_ideal',
    builder: (context, state) => const SemanaIdealScreen(),
  ),
  GoRoute(
    path: '/alinhamento/visoes-infinitas',
    name: 'alinhamento_visoes_infinitas',
    // Unificada: as 3 Visões Infinitas agora vivem dentro do Vision Board.
    redirect: (context, state) => '/alinhamento/visoes',
  ),
  GoRoute(
    path: '/alinhamento/visoes-infinitas/:id',
    name: 'alinhamento_visao_infinita',
    builder: (context, state) =>
        VisaoInfinitaDetailScreen(viId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/yinyang',
    name: 'alinhamento_yinyang',
    builder: (context, state) => const YinYangScreen(),
  ),
  GoRoute(
    path: '/alinhamento/governantes',
    name: 'alinhamento_governantes',
    builder: (context, state) => const GovernantesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/valores/:id',
    name: 'alinhamento_valor_detalhe',
    builder: (context, state) =>
        ValorDetailScreen(valorId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/bussola',
    name: 'alinhamento_bussola',
    builder: (context, state) => const BussolaScreen(),
  ),
  GoRoute(
    path: '/alinhamento/planejar',
    name: 'alinhamento_planejar',
    builder: (context, state) => const ZonaEtapaScreen(etapa: EtapaZona.crie),
  ),
  GoRoute(
    path: '/alinhamento/executar',
    name: 'alinhamento_executar',
    builder: (context, state) => const ZonaEtapaScreen(etapa: EtapaZona.siga),
  ),
  GoRoute(
    path: '/alinhamento/revisar',
    name: 'alinhamento_revisar',
    builder: (context, state) => const ZonaEtapaScreen(etapa: EtapaZona.revise),
  ),
  GoRoute(
    path: '/alinhamento/revisar/semana',
    name: 'alinhamento_revisar_semana',
    // Unificada: a revisão semanal agora é o registro da semana (Semanas).
    redirect: (context, state) {
      final h = DateTime.now();
      final seg = DateTime(
        h.year,
        h.month,
        h.day,
      ).subtract(Duration(days: h.weekday - 1));
      return '/alinhamento/semanas/${seg.year}-${seg.month.toString().padLeft(2, '0')}-${seg.day.toString().padLeft(2, '0')}';
    },
  ),
  GoRoute(
    path: '/alinhamento/revisar/dia',
    name: 'alinhamento_revisar_dia',
    builder: (context, state) => const FechamentoDiaScreen(),
  ),
  GoRoute(
    path: '/alinhamento/revisar/ano',
    name: 'alinhamento_revisar_ano',
    builder: (context, state) => RevisaoAnoScreen(
      ano: int.tryParse(state.uri.queryParameters['ano'] ?? ''),
    ),
  ),
  GoRoute(
    path: '/alinhamento/revisar/insights',
    name: 'alinhamento_revisar_insights',
    builder: (context, state) => const InsightsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/ciclos/:id/reforco',
    name: 'alinhamento_ciclo_reforco',
    builder: (context, state) =>
        ReforcoCicloScreen(cicloId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/piramide',
    name: 'alinhamento_piramide',
    builder: (context, state) => const PiramideScreen(),
  ),
  GoRoute(
    path: '/alinhamento/horizontes',
    name: 'alinhamento_horizontes',
    builder: (context, state) => const HorizontesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/ciclos',
    name: 'alinhamento_ciclos',
    builder: (context, state) => const CiclosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/ciclos/:id',
    name: 'alinhamento_ciclo_detalhe',
    builder: (context, state) =>
        CicloDetailScreen(cicloId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/pessoas',
    name: 'alinhamento_pessoas',
    builder: (context, state) => const PessoasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/cerebro',
    name: 'alinhamento_cerebro',
    // "Visão geral e notas" foi removida: a entrada do Segundo Cérebro agora é a Zona de Maestria.
    redirect: (context, state) => '/cerebro/zona',
  ),
  GoRoute(
    path: '/alinhamento/triforce',
    name: 'alinhamento_triforce',
    builder: (context, state) => const TriforceScreen(),
  ),
  GoRoute(
    path: '/alinhamento/inicio',
    name: 'alinhamento_inicio',
    builder: (context, state) => const InicioScreen(),
  ),
  GoRoute(
    path: '/alinhamento/lei-atracao',
    name: 'alinhamento_lei_atracao',
    builder: (context, state) => const LeiDaAtracaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/business',
    name: 'alinhamento_business',
    builder: (context, state) {
      final abaParam = state.uri.queryParameters['aba'];
      final initialTab = abaParam != null ? int.tryParse(abaParam) : null;
      return BusinessScreen(initialTab: initialTab);
    },
  ),
  GoRoute(
    path: '/alinhamento/business/oferta',
    name: 'alinhamento_business_oferta',
    builder: (context, state) {
      final id = state.uri.queryParameters['id'] ?? '';
      final initialOffer = state.extra is BizOffer
          ? state.extra as BizOffer
          : null;
      return OfferDetailsScreen(offerId: id, initialOffer: initialOffer);
    },
  ),
  GoRoute(
    path: '/alinhamento/business/oferta/editar',
    name: 'alinhamento_business_oferta_editar',
    builder: (context, state) {
      final id = state.uri.queryParameters['id'] ?? '';
      final initialOffer = state.extra is BizOffer
          ? state.extra as BizOffer
          : null;
      final offer = initialOffer ?? BizOffer.fromJson({'id': id});
      return OfferEditorScreen(offer: offer);
    },
  ),
  GoRoute(
    path: '/alinhamento/business/playbook',
    name: 'alinhamento_business_playbook',
    builder: (context, state) {
      final nicheId = state.uri.queryParameters['nicheId'];
      final marketId = state.uri.queryParameters['marketId'];
      final playbook = state.extra is PlaybookData
          ? state.extra as PlaybookData
          : null;
      return NichePlaybookScreen(
        initialNicheId: nicheId,
        initialMarketId: marketId,
        initialPlaybookData: playbook,
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/business/apresentacao',
    name: 'alinhamento_business_apresentacao',
    builder: (context, state) {
      final nicheId = state.uri.queryParameters['nicheId'];
      final marketId = state.uri.queryParameters['marketId'];
      final playbook = state.extra is PlaybookData
          ? state.extra as PlaybookData
          : null;
      return CommercialPitchDeckScreen(
        initialData: playbook,
        nicheId: nicheId,
        marketId: marketId,
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/consultoria',
    name: 'alinhamento_consultoria',
    builder: (context, state) => const ConsultoriaScreen(),
  ),
  GoRoute(
    path: '/alinhamento/business/produtos',
    name: 'alinhamento_business_produtos',
    builder: (context, state) => const BusinessProductsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/business/iptv',
    name: 'alinhamento_business_iptv',
    builder: (context, state) => const BusinessIptvScreen(secao: 'clientes'),
  ),
  GoRoute(
    path: '/alinhamento/business/iptv/clientes',
    name: 'alinhamento_business_iptv_clientes',
    builder: (context, state) => const BusinessIptvScreen(secao: 'clientes'),
  ),
  GoRoute(
    path: '/alinhamento/business/iptv/paineis',
    name: 'alinhamento_business_iptv_paineis',
    builder: (context, state) => const BusinessIptvScreen(secao: 'paineis'),
  ),
  GoRoute(
    path: '/alinhamento/business/precificacao',
    name: 'alinhamento_business_precificacao',
    builder: (context, state) => const BusinessPricingScreen(),
  ),
  GoRoute(
    path: '/alinhamento/business/relatorios',
    name: 'alinhamento_business_relatorios',
    builder: (context, state) => const BusinessReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/business/nichos',
    name: 'alinhamento_business_nichos',
    builder: (context, state) => const BusinessNichesHubScreen(),
  ),
  GoRoute(
    path: '/alinhamento/mentor',
    name: 'alinhamento_mentor',
    builder: buildMentorRoute,
  ),
  GoRoute(
    path: '/alinhamento/memoria',
    name: 'alinhamento_memoria',
    builder: (context, state) => const MemoryScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao',
    name: 'alinhamento_operacao',
    redirect: (context, state) => '/alinhamento/operacao/atendimento',
  ),
  GoRoute(
    path: '/alinhamento/operacao/atendimento',
    name: 'alinhamento_operacao_atendimento',
    builder: (context, state) => const TriforceOperacaoScreen(initialTab: 0),
  ),
  GoRoute(
    path: '/alinhamento/operacao/conexao',
    name: 'alinhamento_operacao_conexao',
    builder: (context, state) => const TriforceOperacaoScreen(initialTab: 1),
  ),
  GoRoute(
    path: '/alinhamento/operacao/leads',
    name: 'alinhamento_operacao_leads',
    builder: (context, state) => const AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: BusinessLeadsScreen(),
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/clientes',
    name: 'alinhamento_operacao_clientes',
    builder: (context, state) {
      return const TriforceClientesLeadsScreen();
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/extracao-maps',
    name: 'alinhamento_operacao_extracao_maps_legado',
    redirect: (context, state) {
      final q = state.uri.query;
      return '/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps${q.isEmpty ? '' : '?$q'}';
    },
  ),
  GoRoute(
    // Funil de prospecção do ImobGrowth: o CRM de leads (gt_leads) filtrado pelo produto.
    path: '/alinhamento/operacao/infra-ia/imobgrowth/prospeccao',
    name: 'alinhamento_operacao_imobgrowth_prospeccao',
    builder: (context, state) => const AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      mostrarAssistente: false,
      body: FgaLeadsScreen(
        initialProductId: 'imobgrowth',
        embedded: true,
        searchRoute: '/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps',
      ),
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps',
    name: 'alinhamento_operacao_extracao_maps',
    builder: (context, state) {
      final niche = state.uri.queryParameters['niche'];
      final city = state.uri.queryParameters['city'];
      final marketId = state.uri.queryParameters['marketId'];
      return TriforceOperacaoScreen(
        initialTab: 3,
        initialNiche: niche,
        initialCity: city,
        initialMarketId: marketId,
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/dominios',
    name: 'alinhamento_operacao_dominios',
    builder: (context, state) => const TriforceDomainsScreen(),
  ),
  // ── Infraestruturas de IA ──
  GoRoute(
    path: '/alinhamento/operacao/infra-ia',
    name: 'alinhamento_operacao_infra_ia',
    redirect: (context, state) => '/alinhamento/operacao/clientes',
  ),
  ...buildInfraWorkspaceRoutes(),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/logs-erros',
    name: 'alinhamento_operacao_imobgrowth_logs_erros',
    builder: (context, state) => const TriforceImobgrowthErrorLogsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/sites',
    name: 'alinhamento_operacao_imobgrowth_sites',
    builder: (context, state) => const TriforceImobGrowthSitesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/app',
    name: 'alinhamento_operacao_imobgrowth_app',
    builder: (context, state) => const TriforceImobGrowthAppScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/versoes',
    name: 'alinhamento_operacao_imobgrowth_versoes',
    redirect: (context, state) => '/alinhamento/operacao/infra-ia/imobgrowth/app',
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/kpis',
    name: 'alinhamento_operacao_imobgrowth_kpis',
    builder: (context, state) => const TriforceImobGrowthKpisScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/playbook',
    name: 'alinhamento_operacao_imobgrowth_playbook',
    builder: (context, state) => const TriforceImobGrowthPlaybookScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/clientes',
    name: 'alinhamento_operacao_imobgrowth_clientes',
    redirect: (context, state) => '/alinhamento/operacao/clientes',
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/suporte',
    name: 'alinhamento_operacao_imobgrowth_suporte',
    builder: (context, state) => const TriforceImobGrowthSupportScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/imobgrowth/clientes/:id',
    name: 'alinhamento_operacao_imobgrowth_cliente_detalhe',
    builder: (context, state) =>
        TriforceImobGrowthClientDetailScreen(tenantId: state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/alinhamento/operacao/infra-ia/growth-restaurante/clientes/:slug',
    name: 'alinhamento_operacao_growth_restaurante_cliente_detalhe',
    builder: (context, state) =>
        TriforceGrowthRestauranteClientDetailScreen(slug: state.pathParameters['slug'] ?? ''),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/conexoes',
    name: 'alinhamento_operacao_plataformas_conexoes',
    builder: (context, state) => const TriforcePlataformasConexoesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/fitflow/usuarios',
    name: 'alinhamento_operacao_fitflow_usuarios',
    builder: (context, state) => const TriforceFitflowUsersScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/fitflow/usuarios/:id',
    name: 'alinhamento_operacao_fitflow_usuario_detalhes',
    builder: (context, state) {
      final id = state.pathParameters['id'] ?? '';
      final extra = state.extra as Map<String, dynamic>?;
      return TriforceFitflowUserDetailScreen(userId: id, userData: extra);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/fitflow/usuarios',
    name: 'alinhamento_operacao_fitflow_usuarios_short',
    redirect: (context, state) =>
        '/alinhamento/operacao/plataformas/fitflow/usuarios',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/usuarios',
    name: 'alinhamento_operacao_sentinela_usuarios',
    builder: (context, state) => const TriforceSentinelaUsersScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/usuarios/:id',
    name: 'alinhamento_operacao_sentinela_usuario_detalhes',
    builder: (context, state) {
      final id = state.pathParameters['id'] ?? '';
      final extra = state.extra as Map<String, dynamic>?;
      return TriforceSentinelaUserDetailScreen(clientId: id, clientData: extra);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/sentinela/usuarios',
    name: 'alinhamento_operacao_sentinela_usuarios_short',
    redirect: (context, state) =>
        '/alinhamento/operacao/plataformas/sentinela/usuarios',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/agenda/usuarios',
    name: 'alinhamento_operacao_agenda_usuarios',
    builder: (context, state) => const TriforceAgendaUsersScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/agenda/usuarios/:id',
    name: 'alinhamento_operacao_agenda_usuario_detalhes',
    builder: (context, state) {
      final id = state.pathParameters['id'] ?? '';
      final extra = state.extra as Map<String, dynamic>?;
      return TriforceAgendaUserDetailScreen(userId: id, userData: extra);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/agenda/usuarios',
    name: 'alinhamento_operacao_agenda_usuarios_short',
    redirect: (context, state) =>
        '/alinhamento/operacao/plataformas/agenda/usuarios',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/agenda/biblioteca-imagens',
    name: 'alinhamento_operacao_agenda_biblioteca_imagens',
    builder: (context, state) => const TriforceAgendaImageLibraryScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/agenda/biblioteca-imagens',
    name: 'alinhamento_operacao_agenda_biblioteca_imagens_short',
    redirect: (context, state) =>
        '/alinhamento/operacao/plataformas/agenda/biblioteca-imagens',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/financas',
    name: 'alinhamento_operacao_plataformas_financas',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'agenda';
      return TriforcePlatformFinancePricingScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/simulador-contrato',
    name: 'alinhamento_operacao_plataformas_simulador_contrato',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'agenda';
      return TriforcePlatformPricingCalculatorScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/agenda/tarefas',
    name: 'alinhamento_operacao_agenda_tarefas',
    builder: (context, state) => const TriforceAgendaTasksScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/agenda/tarefas',
    name: 'alinhamento_operacao_agenda_tarefas_short',
    redirect: (context, state) =>
        '/alinhamento/operacao/plataformas/agenda/tarefas',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/fitflow/planos',
    name: 'alinhamento_operacao_fitflow_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(
      ecosystem: 'fitflow',
      platformTitle: 'FitFlow',
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/fitflow/versoes',
    name: 'alinhamento_operacao_fitflow_versoes',
    builder: (context, state) => const TriforceFitflowVersionsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/planos',
    name: 'alinhamento_operacao_sentinela_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/ambiente-teste',
    name: 'alinhamento_operacao_plataformas_ambiente_teste_root',
    builder: (context, state) =>
        const TriforcePlatformTestEnvironmentScreen(platformSlug: 'sentinela'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/ambiente-teste',
    name: 'alinhamento_operacao_plataformas_ambiente_teste',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'agenda';
      return TriforcePlatformTestEnvironmentScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/personalizar-marca',
    name: 'alinhamento_operacao_plataformas_personalizar_marca',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'agenda';
      return TriforcePlatformCustomizeBrandScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/whitelabel',
    name: 'alinhamento_operacao_plataformas_whitelabel',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'agenda';
      return TriforcePlatformWhiteLabelScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/fitflow/relatorios',
    name: 'alinhamento_operacao_fitflow_relatorios',
    builder: (context, state) => const TriforceFitflowReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/rastreadores',
    name: 'alinhamento_operacao_sentinela_rastreadores',
    builder: (context, state) => const TriforceSentinelaTrackersScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/veiculos',
    name: 'alinhamento_operacao_sentinela_veiculos',
    builder: (context, state) => const TriforceSentinelaVehiclesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/mapa',
    name: 'alinhamento_operacao_sentinela_mapa',
    builder: (context, state) => const TriforceSentinelaLiveMapScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/historico',
    name: 'alinhamento_operacao_sentinela_historico',
    builder: (context, state) => const TriforceSentinelaHistoryScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/comandos',
    name: 'alinhamento_operacao_sentinela_comandos',
    builder: (context, state) => const TriforceSentinelaCommandsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/custos',
    name: 'alinhamento_operacao_plataformas_custos',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'fitflow';
      final title = switch (platform) {
        'fitflow' => 'FitFlow',
        'sentinela' => 'Sentinela GPS',
        'agenda' => 'Agenda OS',
        'grillflow' => 'GrillFlow',
        'autoflow' => 'AutoFlow',
        'conectaplay' => 'ConectaPlay',
        'triforce' => 'Triforce',
        'corretorlink' => 'CorretorLink',
        'bioflow' => 'BioFlow',
        _ => platform,
      };
      return TriforcePlatformCostsScreen(
        platformSlug: platform,
        platformTitle: title,
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/marca',
    name: 'alinhamento_operacao_sentinela_marca',
    builder: (context, state) => const TriforceBrandStudioScreen(
      initialEcosystem: 'guardian_tracker',
      lockEcosystem: true,
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/versoes',
    name: 'alinhamento_operacao_sentinela_versoes',
    builder: (context, state) => const TriforceSentinelaVersionsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/relatorios',
    name: 'alinhamento_operacao_sentinela_relatorios',
    builder: (context, state) => const TriforceSentinelaReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/logs-erros',
    name: 'alinhamento_operacao_plataformas_logs_erros_all',
    builder: (context, state) =>
        const TriforcePlatformErrorLogsScreen(platformSlug: 'all'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/logs-erros',
    name: 'alinhamento_operacao_plataformas_logs_erros',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'sentinela';
      return TriforcePlatformErrorLogsScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/instalacoes',
    name: 'alinhamento_operacao_plataformas_instalacoes_all',
    builder: (context, state) =>
        const TriforcePlatformAppClientsScreen(platformSlug: 'all'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/:platform/instalacoes',
    name: 'alinhamento_operacao_plataformas_instalacoes',
    builder: (context, state) {
      final platform = state.pathParameters['platform'] ?? 'sentinela';
      return TriforcePlatformAppClientsScreen(platformSlug: platform);
    },
  ),
  GoRoute(
    path: '/alinhamento/business/imagens-marketing',
    name: 'alinhamento_business_imagens_marketing',
    builder: (context, state) => const TriforceMarketingImagesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sentinela/financeiro',
    name: 'alinhamento_operacao_sentinela_financeiro',
    builder: (context, state) => const TriforceSentinelaFinanceiroScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/odisseia',
    name: 'alinhamento_operacao_empresa_odisseia',
    builder: (context, state) => const EmpresaOdisseiaScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/equipe',
    name: 'alinhamento_operacao_empresa_equipe',
    builder: (context, state) => const TriforceEquipeScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/infraestruturas',
    name: 'alinhamento_operacao_empresa_infraestruturas',
    builder: (context, state) => const TriforceInfraestruturasScreen(),
  ),
  GoRoute(
    path: kPlacarDiaRota,
    name: 'alinhamento_operacao_empresa_placar',
    builder: (context, state) => const PlacarDiaScreen(),
  ),
  GoRoute(
    path: kEmpresaFinanceiroRota,
    name: 'alinhamento_operacao_empresa_financeiro',
    builder: (context, state) => const EmpresaFinanceiroScreen(),
  ),
  GoRoute(
    path: kFunilEmpresaRota,
    name: 'alinhamento_operacao_empresa_funil',
    builder: (context, state) => const FunilVendasScreen(),
  ),
  GoRoute(
    path: '$kFunilEmpresaRota/estrategias',
    name: 'alinhamento_operacao_empresa_funil_estrategias',
    builder: (context, state) => const FunilVendasScreen(estrategias: true),
  ),
  GoRoute(
    path: '$kFunilEmpresaRota/:id',
    name: 'alinhamento_operacao_empresa_funil_detalhe',
    builder: (context, state) => FunilDetalheScreen(id: state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/regiao',
    name: 'alinhamento_operacao_empresa_regiao',
    builder: (context, state) => const TriforceRegiaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/cultura/crescimento',
    name: 'alinhamento_operacao_empresa_cultura_crescimento',
    builder: (context, state) => const TriforceCapitalScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/empresa/cultura',
    name: 'alinhamento_operacao_empresa_cultura',
    builder: (context, state) => const TriforceEmpresaCulturaScreen(),
  ),
  GoRoute(
    path: kPosicionamentoJarvisRota,
    name: 'alinhamento_operacao_empresa_posicionamento_jarvis',
    builder: (context, state) => const PosicionamentoJarvisScreen(),
  ),
  GoRoute(
    path: kPosicionamentoInstagramRota,
    name: 'alinhamento_operacao_empresa_posicionamento_instagram',
    builder: (context, state) => const PosicionamentoInstagramScreen(),
  ),
  GoRoute(
    path: '/alinhamento/odisseia',
    name: 'alinhamento_odisseia',
    builder: (context, state) => const OdisseiaScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/grillflow/usuarios',
    name: 'alinhamento_operacao_grillflow_usuarios',
    redirect: (context, state) => clientesLeadsPath(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/autoflow/usuarios',
    name: 'alinhamento_operacao_autoflow_usuarios',
    builder: (context, state) =>
        const TriforcePlatformUsersScreen(platformSlug: 'autoflow'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/autoflow/planos',
    name: 'alinhamento_operacao_autoflow_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(
      ecosystem: 'auto_flow',
      platformTitle: 'AutoFlow',
      accentColor: Color(0xFF14B8A6),
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/autoflow/marca',
    name: 'alinhamento_operacao_autoflow_marca',
    builder: (context, state) => const TriforceBrandStudioScreen(
      initialEcosystem: 'auto_flow',
      lockEcosystem: true,
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/autoflow/versoes',
    name: 'alinhamento_operacao_autoflow_versoes',
    builder: (context, state) => const TriforceAutoflowVersionsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/autoflow/relatorios',
    name: 'alinhamento_operacao_autoflow_relatorios',
    builder: (context, state) => const TriforceAutoflowReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/conectaplay/usuarios',
    name: 'alinhamento_operacao_conectaplay_usuarios',
    builder: (context, state) =>
        const TriforcePlatformUsersScreen(platformSlug: 'conectaplay'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/triforce/usuarios',
    name: 'alinhamento_operacao_triforce_usuarios',
    builder: (context, state) =>
        const TriforcePlatformUsersScreen(platformSlug: 'triforce'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/triforce/planos',
    name: 'alinhamento_operacao_triforce_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(
      ecosystem: 'alinhamento',
      platformTitle: 'Triforce',
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/triforce/marca',
    name: 'alinhamento_operacao_triforce_marca',
    builder: (context, state) => const TriforceBrandStudioScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/triforce/versoes',
    name: 'alinhamento_operacao_triforce_versoes',
    builder: (context, state) => const TriforceSelfVersionsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/triforce/relatorios',
    name: 'alinhamento_operacao_triforce_relatorios',
    builder: (context, state) => const TriforceSelfReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/operacao',
    name: 'alinhamento_operacao_corretorlink_operacao',
    builder: (context, state) => const TriforceCorretorLinkScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/usuarios',
    name: 'alinhamento_operacao_corretorlink_usuarios',
    builder: (context, state) =>
        const TriforcePlatformUsersScreen(platformSlug: 'corretorlink'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/planos',
    name: 'alinhamento_operacao_corretorlink_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(
      ecosystem: 'corretor_link',
      platformTitle: 'CorretorLink',
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/marca',
    name: 'alinhamento_operacao_corretorlink_marca',
    redirect: (context, state) => '/alinhamento/operacao/infra-ia/imobgrowth/marca',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/versoes',
    name: 'alinhamento_operacao_corretorlink_versoes',
    redirect: (context, state) => '/alinhamento/operacao/infra-ia/imobgrowth/app',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/relatorios',
    name: 'alinhamento_operacao_corretorlink_relatorios',
    redirect: (context, state) => '/alinhamento/operacao/infra-ia/imobgrowth/relatorios',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/corretorlink/financeiro',
    name: 'alinhamento_operacao_corretorlink_financeiro',
    redirect: (context, state) => '/alinhamento/operacao/infra-ia/imobgrowth/financeiro',
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/sites',
    name: 'alinhamento_operacao_plataformas_sites',
    builder: (context, state) => const TriforceSitesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow',
    name: 'alinhamento_operacao_plataformas_bioflow',
    builder: (context, state) => const BioFlowScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/biosites',
    name: 'alinhamento_operacao_bioflow_biosites',
    builder: (context, state) => const BioFlowScreen(section: BioFlowSection.biosites),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/plaquinhas',
    name: 'alinhamento_operacao_bioflow_plaquinhas',
    builder: (context, state) => const BioFlowScreen(section: BioFlowSection.tags),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/analises',
    name: 'alinhamento_operacao_bioflow_analises',
    builder: (context, state) => const BioFlowScreen(section: BioFlowSection.analytics),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/usuarios',
    name: 'alinhamento_operacao_bioflow_usuarios',
    builder: (context, state) =>
        const TriforcePlatformUsersScreen(platformSlug: 'bioflow'),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/planos',
    name: 'alinhamento_operacao_bioflow_planos',
    builder: (context, state) => const TriforceSentinelaPlansScreen(
      ecosystem: 'bioflow',
      platformTitle: 'BioFlow',
      accentColor: Color(0xFF8B5CF6),
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/marca',
    name: 'alinhamento_operacao_bioflow_marca',
    builder: (context, state) => const TriforceBrandStudioScreen(
      initialEcosystem: 'bioflow',
      lockEcosystem: true,
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/versoes',
    name: 'alinhamento_operacao_bioflow_versoes',
    builder: (context, state) => const TriforceBioFlowVersionsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/relatorios',
    name: 'alinhamento_operacao_bioflow_relatorios',
    builder: (context, state) => const TriforceBioFlowReportsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/plataformas/bioflow/financeiro',
    name: 'alinhamento_operacao_bioflow_financeiro',
    builder: (context, state) => const TriforcePlatformCostsScreen(
      platformSlug: 'bioflow',
      platformTitle: 'BioFlow',
    ),
  ),
  GoRoute(
    path: '/alinhamento/operacao/vps',
    name: 'alinhamento_operacao_vps',
    builder: (context, state) => const TriforceVpsMonitorScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/consumo-api',
    name: 'alinhamento_operacao_consumo_api',
    builder: (context, state) => const TriforceApiUsageScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/chips',
    name: 'alinhamento_operacao_chips',
    builder: (context, state) => const TriforceChipsScreen(),
  ),
  GoRoute(
    path: '/alinhamento/operacao/monitor-vps',
    name: 'alinhamento_operacao_monitor_vps',
    redirect: (context, state) => '/alinhamento/operacao/vps',
  ),
  GoRoute(
    path: '/alinhamento/business/infra/nova',
    name: 'alinhamento_business_infra_nova',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_infra'),
  ),
  GoRoute(
    path: '/alinhamento/business/modulos/novo',
    name: 'alinhamento_business_modulo_novo',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_module'),
  ),
  GoRoute(
    path: '/alinhamento/business/ferramentas/nova',
    name: 'alinhamento_business_ferramenta_nova',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_tool'),
  ),
  GoRoute(
    path: '/alinhamento/business/servidores/novo',
    name: 'alinhamento_business_servidor_novo',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_server'),
  ),
  GoRoute(
    path: '/alinhamento/business/estrategia/nova',
    name: 'alinhamento_business_estrategia_nova',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_strategy'),
  ),
  GoRoute(
    path: '/alinhamento/business/oferta/nova',
    name: 'alinhamento_business_oferta_nova',
    builder: (context, state) =>
        const AssistenteRedirectScreen(fluxo: 'business_offer'),
  ),
  GoRoute(
    path: '/alinhamento/tribo',
    name: 'alinhamento_tribo',
    builder: (context, state) => const TriboScreen(),
  ),
  GoRoute(
    path: '/alinhamento/capsulas',
    name: 'alinhamento_capsulas',
    builder: (context, state) => const CapsulasScreen(),
  ),
  GoRoute(
    path: '/alinhamento/lista-nao',
    name: 'alinhamento_lista_nao',
    builder: (context, state) => const ListaNaoScreen(),
  ),
  GoRoute(
    path: '/alinhamento/tarefas',
    name: 'alinhamento_tarefas',
    builder: (context, state) => TarefasScreen(
      projetoId: state.uri.queryParameters['projeto'],
      visaoInicial: state.uri.queryParameters['visao'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/tarefas/nova',
    name: 'alinhamento_tarefa_nova',
    // Tarefas vitais só nascem pelo 🤖 Tri.
    builder: (context, state) {
      final q = state.uri.queryParameters;
      return AssistenteRedirectScreen(
        fluxo: 'tarefa',
        preset: {'plano': ?q['projeto'], 'batalha': ?q['batalha']},
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/tarefas/cadastros',
    name: 'alinhamento_cadastros',
    builder: (context, state) => const CadastrosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/tarefas/:id',
    name: 'alinhamento_tarefa_detalhe',
    builder: (context, state) =>
        TarefaDetailScreen(tarefaId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/tarefas/:id/editar',
    name: 'alinhamento_tarefa_editar',
    builder: (context, state) =>
        TarefaFormScreen(tarefaId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/projetos',
    name: 'alinhamento_projetos',
    builder: (context, state) => const ProjetosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/projetos/novo',
    name: 'alinhamento_projeto_novo',
    builder: (context, state) =>
        ProjetoFormScreen(visionId: state.uri.queryParameters['visionId']),
  ),
  GoRoute(
    path: '/alinhamento/projetos/:id',
    name: 'alinhamento_projeto_detalhe',
    builder: (context, state) =>
        ProjetoDetailScreen(projetoId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/projetos/:id/editar',
    name: 'alinhamento_projeto_editar',
    builder: (context, state) =>
        ProjetoFormScreen(projetoId: state.pathParameters['id']!),
  ),
  // Unificada: a lista de metas agora é o Planner de Metas.
  GoRoute(
    path: '/alinhamento/metas',
    name: 'alinhamento_metas',
    redirect: (context, state) => '/alinhamento/metas-planner',
  ),
  GoRoute(
    path: '/alinhamento/metas/nova',
    name: 'alinhamento_meta_nova',
    builder: (context, state) {
      final q = state.uri.queryParameters;
      // Meta anual (sem meta-mãe) só nasce pelo 🤖 Tri.
      if (q['pai'] == null && (q['ciclo'] == null || q['ciclo'] == 'anual')) {
        return AssistenteRedirectScreen(
          fluxo: 'meta',
          preset: {if (q['sonho'] != null) 'visao': q['sonho']},
        );
      }
      return MetaFormScreen(
        parentIdInicial: q['pai'],
        cicloInicial: CicloMeta.fromApi(q['ciclo']),
        visionIdInicial: q['sonho'],
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/metas/:id',
    name: 'alinhamento_meta_detalhe',
    builder: (context, state) =>
        MetaDetailScreen(metaId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/metas/:id/editar',
    name: 'alinhamento_meta_editar',
    builder: (context, state) =>
        MetaFormScreen(metaId: state.pathParameters['id']!),
  ),
  // Hábitos e Rotina — /novo antes de /:id.
  GoRoute(
    path: '/alinhamento/habitos',
    name: 'alinhamento_habitos',
    builder: (context, state) => const HabitosScreen(),
  ),
  GoRoute(
    path: '/alinhamento/habitos/novo',
    name: 'alinhamento_habito_novo',
    // Hábitos só nascem pelo 🤖 Tri.
    builder: (context, state) {
      final q = state.uri.queryParameters;
      return AssistenteRedirectScreen(
        fluxo: 'habito',
        preset: {
          'pilar': ?q['pilar'],
          'meta': ?q['meta'],
          'identidade': ?q['identidade'],
        },
      );
    },
  ),
  GoRoute(
    path: '/alinhamento/habitos/:id/estatisticas',
    name: 'alinhamento_habito_estatisticas',
    builder: (context, state) =>
        HabitoStatsScreen(habitId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/habitos/:id',
    name: 'alinhamento_habito_editar',
    builder: (context, state) =>
        HabitoFormScreen(habitoId: state.pathParameters['id']!),
  ),
  // Pilares da Vida Significativa — /novo antes de /:id.
  GoRoute(
    path: '/alinhamento/pilares',
    name: 'alinhamento_pilares',
    builder: (context, state) => const PilaresScreen(),
  ),
  GoRoute(
    path: '/alinhamento/pilares/novo',
    name: 'alinhamento_pilar_novo',
    // Pilares só nascem pelo 🤖 Tri.
    builder: (context, state) => const AssistenteRedirectScreen(fluxo: 'pilar'),
  ),
  GoRoute(
    path: '/alinhamento/pilares/:id',
    name: 'alinhamento_pilar_detalhe',
    builder: (context, state) =>
        PilarDetailScreen(pilarId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/pilares/:id/editar',
    name: 'alinhamento_pilar_editar',
    builder: (context, state) =>
        PilarFormScreen(pilarId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/hoje',
    name: 'alinhamento_hoje',
    // Unificada: "Hoje" agora é a Zona de Ação.
    redirect: (context, state) => '/alinhamento/acao',
  ),
  // /nova antes de /:id para o parâmetro não engolir o literal.
  GoRoute(
    path: '/alinhamento/visoes',
    name: 'alinhamento_visoes',
    builder: (context, state) => const VisionBoardScreen(),
  ),
  GoRoute(
    path: '/alinhamento/visoes/nova',
    name: 'alinhamento_visao_nova',
    builder: (context, state) => VisaoFormScreen(
      tipoInicial: TipoVisao.fromApi(state.uri.queryParameters['tipo']),
      pillarIdInicial: state.uri.queryParameters['pilar'],
      dreamIdInicial: state.uri.queryParameters['sonho'],
    ),
  ),
  GoRoute(
    path: '/alinhamento/visoes/:id',
    name: 'alinhamento_visao_detalhe',
    builder: (context, state) =>
        VisaoDetailScreen(visaoId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/visoes/:id/editar',
    name: 'alinhamento_visao_editar',
    builder: (context, state) =>
        VisaoFormScreen(visaoId: state.pathParameters['id']!),
  ),
  // ID Pessoal — /novo antes de /:id.
  GoRoute(
    path: '/alinhamento/ids',
    name: 'alinhamento_ids',
    builder: (context, state) => const IdentidadesScreen(),
  ),
  GoRoute(
    path: '/alinhamento/ids/novo',
    name: 'alinhamento_id_novo',
    builder: (context, state) => const AssistenteRedirectScreen(fluxo: 'id'),
  ),
  GoRoute(
    path: '/alinhamento/ids/assistente',
    name: 'alinhamento_id_assistente',
    builder: (context, state) => const AssistenteRedirectScreen(fluxo: 'id'),
  ),
  GoRoute(
    path: '/alinhamento/ids/:id',
    name: 'alinhamento_id_detalhe',
    builder: (context, state) =>
        IdentidadeDetailScreen(identidadeId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/ids/:id/editar',
    name: 'alinhamento_id_editar',
    builder: (context, state) =>
        IdentidadeFormScreen(identidadeId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/alinhamento/ids/:id/revisao',
    name: 'alinhamento_id_revisao',
    builder: (context, state) =>
        RevisaoScreen(identidadeId: state.pathParameters['id']!),
  ),
];
