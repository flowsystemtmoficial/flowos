import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/dynamic_config_service.dart' show ecosystemNamesProvider;

import '../data/infra_sector.dart';

/// Telas padrão de uma infra gerada por config. Rotas, menu lateral e árvore do Triforce leem
/// esta lista: para uma infra ter uma tela, basta listá-la em [InfraWorkspaceConfig.screens].
enum InfraScreen {
  /// KPIs e DRE mensal da BU (MRR, clientes, custo, margem, tarefas).
  visaoGeral('visao-geral', 'Visão geral', Icons.insights_rounded),

  /// Plano Odisseia da BU e de cada produto (2027–2031): grupo com "Geral" e um item por [InfraWorkspaceConfig.odisseiaProducts].
  odisseia('odisseia', 'Odisseia', Icons.explore_rounded, prefix: true),
  /// Objetivos, Metas e Projetos Alvo das Odisseias (Geral + produtos): grupo com a visão geral e um item por tipo.
  estrategia('estrategia', 'Estratégia', Icons.flag_rounded, prefix: true),
  /// Funis de venda ligados a esta infra (os mesmos de Empresa › Funil de Vendas).
  funilVendas('funil-de-vendas', 'Funil de Vendas', Icons.filter_alt_rounded, prefix: true),
  /// Visão estratégica do mapeamento; no menu, abre o grupo com [kInfraMappingScreens].
  mapeamento('mapeamento', 'Mapeamento', Icons.map_rounded),
  mercado('mercado', 'Mercado', Icons.public_rounded),
  concorrentes('concorrentes', 'Concorrentes', Icons.groups_2_rounded),
  nichos('nichos', 'Nichos', Icons.hub_rounded, prefix: true),
  dores('dores', 'Dores', Icons.healing_rounded),
  personas('personas', 'Persona', Icons.person_search_rounded),
  /// Visão estratégica do posicionamento; no menu, abre o grupo com [kInfraPositioningScreens].
  posicionamento('posicionamento', 'Posicionamento', Icons.track_changes_rounded),
  marca('marca', 'Marca', Icons.palette_outlined),
  /// Vendas, onboarding, suporte e jurídico da infra.
  manuais('manuais', 'Manuais', Icons.library_books_outlined),
  oferta('oferta', 'Oferta', Icons.diamond_rounded),

  /// Grupo com as 5 camadas ([kInfraLayers]); a rota raiz redireciona para `dados`.
  infraestrutura('infraestrutura', 'Infraestrutura', Icons.layers_rounded, prefix: true),
  /// Mapa mental estratégico da infra (camadas, inventário e módulos), no editor de Mapas Mentais.
  mapaMental('mapa-mental', 'Mapa Mental', Icons.account_tree_rounded),
  /// Jarvis travado nesta infra: lê todos os dados dela e executa ações (nichos, dores, tarefas…).
  jarvis('jarvis', 'Jarvis', Icons.auto_awesome_rounded),
  modulos('modulos', 'Banco de Módulos', Icons.extension_rounded),
  precificacao('precificacao', 'Precificação', Icons.price_change_outlined),
  relatorios('relatorios', 'Relatórios', Icons.assignment_outlined),
  tarefas('tarefas', 'Tarefas', Icons.task_alt_rounded),
  /// Logins do produto da infra; no menu, fica dentro do grupo "Operação".
  usuarios('usuarios', 'Usuários', Icons.people_outline_rounded),
  financeiro('financeiro', 'Financeiro', Icons.account_balance_wallet_outlined),

  /// Clientes do app da infra (restaurantes GrillFlow). Só para infras com `appKind` próprio e telas geradas.
  clientes('clientes', 'Clientes', Icons.storefront_rounded),

  /// Grupo "Produtos" com os apps da infra ([kInfraApplications]); a rota raiz redireciona para o primeiro.
  aplicacoes('aplicacoes', 'Produtos', Icons.apps_rounded, prefix: true);

  final String seg;
  final String label;
  final IconData icon;

  /// O item fica selecionado em qualquer subcaminho (`nichos/:id`, `infraestrutura/dados`).
  final bool prefix;
  const InfraScreen(this.seg, this.label, this.icon, {this.prefix = false});
}

/// As 5 camadas da infraestrutura (segmento da URL, nome, ícone).
const kInfraLayers = <(String, String, IconData)>[
  ('dados', 'Dados', Icons.storage_rounded),
  ('inteligencia', 'Inteligência', Icons.psychology_rounded),
  ('orquestracao', 'Orquestração', Icons.account_tree_rounded),
  ('interface', 'Interface', Icons.forum_rounded),
  ('governanca', 'Governança', Icons.verified_user_rounded),
];

/// Recursos da infra (segmento da URL, nome, ícone): grupo "Recursos" dentro de Infraestrutura.
/// Cada um precisa de uma rota `.../infraestrutura/recursos/<seg>`. Só infras com app GrillFlow.
const kInfraResources = <(String, String, IconData)>[
  ('site', 'Site', Icons.language_rounded),
];

/// Aplicações da infra (segmento da URL, nome, ícone): o PDV desktop e o app GrillFlow do Growth Restaurante.
/// A primeira é o destino de `.../aplicacoes`. Cada uma precisa de uma rota `.../aplicacoes/<seg>`.
/// O nome é só o sufixo ("PDV", "App"): o menu exibe `<nome da infra> <sufixo>` via [infraApplicationLabel],
/// então renomear a infra (Marca › Nome da infraestrutura) renomeia as aplicações junto.
const kInfraApplications = <(String, String, IconData)>[
  ('pdv', 'PDV', Icons.point_of_sale_rounded),
  ('app', 'App', Icons.smartphone_rounded),
];

/// Nome completo de uma aplicação da infra: "ChefGrowth PDV", "ChefGrowth App".
String infraApplicationLabel(String infraName, String suffix) => '$infraName $suffix';

/// Telas que o menu agrupa dentro de "Mapeamento", depois da Visão geral dele.
const kInfraMappingScreens = <InfraScreen>[
  InfraScreen.mercado,
  InfraScreen.concorrentes,
  InfraScreen.nichos,
  InfraScreen.dores,
  InfraScreen.personas,
];

/// Telas que o menu agrupa dentro de "Posicionamento", depois da Visão geral dele.
const kInfraPositioningScreens = <InfraScreen>[
  InfraScreen.marca,
  InfraScreen.manuais,
  InfraScreen.oferta,
];

/// Todas as telas que uma infra com app e site (o ImobGrowth) pode ter; as geradas usam um subconjunto.
const kInfraScreensWithoutApp = <InfraScreen>[
  InfraScreen.visaoGeral,
  InfraScreen.odisseia,
  InfraScreen.estrategia,
  InfraScreen.funilVendas,
  InfraScreen.mapeamento,
  InfraScreen.mercado,
  InfraScreen.concorrentes,
  InfraScreen.nichos,
  InfraScreen.dores,
  InfraScreen.personas,
  InfraScreen.posicionamento,
  InfraScreen.marca,
  InfraScreen.manuais,
  InfraScreen.oferta,
  InfraScreen.infraestrutura,
  InfraScreen.mapaMental,
  InfraScreen.jarvis,
  InfraScreen.modulos,
  InfraScreen.precificacao,
  InfraScreen.relatorios,
  InfraScreen.tarefas,
  InfraScreen.usuarios,
  InfraScreen.financeiro,
];

/// As mesmas telas de [kInfraScreensWithoutApp] mais "Clientes": infra cujo app é o GrillFlow.
const kInfraScreensWithGrillApp = <InfraScreen>[
  InfraScreen.visaoGeral,
  InfraScreen.odisseia,
  InfraScreen.estrategia,
  InfraScreen.funilVendas,
  InfraScreen.mapeamento,
  InfraScreen.mercado,
  InfraScreen.concorrentes,
  InfraScreen.nichos,
  InfraScreen.dores,
  InfraScreen.personas,
  InfraScreen.posicionamento,
  InfraScreen.marca,
  InfraScreen.manuais,
  InfraScreen.oferta,
  InfraScreen.infraestrutura,
  InfraScreen.mapaMental,
  InfraScreen.jarvis,
  InfraScreen.clientes,
  InfraScreen.aplicacoes,
  InfraScreen.modulos,
  InfraScreen.precificacao,
  InfraScreen.relatorios,
  InfraScreen.tarefas,
  InfraScreen.usuarios,
  InfraScreen.financeiro,
];

/// Qual app sustenta a infra. Decide os widgets que dependem da operação real do produto:
/// `imob` liga base de imóveis, memória e app→site; `grill` liga os restaurantes (GrillFlow) como clientes.
enum InfraAppKind { none, imob, grill }

/// Uma "Infraestrutura de IA" do Triforce (Operação › Infraestruturas de IA).
///
/// O servidor garante uma infra + um mercado fixos por [key] (`system_key`, ver
/// `servidor/src/business/system-workspace.js`). As telas de gestão (Mercado, Nichos, Dores…)
/// leem esta config em vez de ter o nome e o caminho do ImobGrowth escritos à mão.
class InfraWorkspaceConfig {
  /// `system_key` no servidor e segmento da URL (`/infra-ia/<key>/...`).
  final String key;
  final String label;
  final Color accent;

  /// Nome do assistente desta infra (a tela [InfraScreen.jarvis]).
  final String iaName;

  /// Exemplo de nome de nicho exibido no formulário.
  final String nicheHint;

  /// Vocabulário do setor nos prompts de IA.
  final InfraSector sector;

  /// Ecossistema do app da infra no Brand Studio (logo, cores, login). Nulo = ainda não há app.
  final String? brandEcosystem;

  /// Nome do app nesse ecossistema ("CorretorLink").
  final String? brandAppLabel;

  /// App/produto da infra com dados vivos. `imob`: base de imóveis e integração app → site.
  /// `grill`: restaurantes GrillFlow como clientes. `none`: sem blocos nem sugestões prontas do produto.
  final InfraAppKind appKind;

  /// A infra publica planos num site-catálogo (`/planos`). Sem site, a seção "Planos do site" some.
  final bool hasSitePlans;

  /// Ícone da infra no menu.
  final IconData icon;

  /// Linha de apoio da infra em Marca. Só vale com [brandEcosystem].
  final String brandSubtitle;

  /// Ícone da infra em Marca, quando é diferente do ícone do menu.
  final IconData? brandIcon;

  /// Slug do app em `/plataformas/<slug>/...` mostrado em "Produtos" (FightGrowth → FitFlow).
  /// As telas de cada slug ficam em `nav_node.dart`. Infras com app Imob ou Grill não usam.
  final String? platformSlug;

  /// Aplicações que aceitam ajuste próprio no Design System (chave salva, nome). Mantenha as chaves
  /// iguais às de `servidor/src/design_system.js`.
  final List<(String, String)> designApps;

  /// Telas geradas (rotas + menu). Vazio = infra sem menu nem rotas gerados.
  final List<InfraScreen> screens;

  /// Some do menu e da busca do Triforce; rotas, telas e dados continuam valendo.
  final bool oculta;

  /// Palavras extras que ligam uma tarefa a esta infra (além do nome e da chave).
  final List<String> extraTaskKeywords;

  /// Produtos da infra que têm Odisseia própria (segmento da URL, nome). Mantenha igual a `BU_PRODUCTS`
  /// em `servidor/src/business/bu-odisseia.js`: o servidor recusa produto fora dessa lista.
  final List<(String, String)> odisseiaProducts;

  const InfraWorkspaceConfig({
    required this.key,
    required this.label,
    required this.accent,
    required this.iaName,
    required this.nicheHint,
    required this.sector,
    this.icon = Icons.auto_awesome_rounded,
    this.screens = const [],
    this.oculta = false,
    this.brandEcosystem,
    this.brandAppLabel,
    this.brandSubtitle = '',
    this.brandIcon,
    this.platformSlug,
    this.appKind = InfraAppKind.none,
    this.hasSitePlans = false,
    this.extraTaskKeywords = const [],
    this.odisseiaProducts = const [],
    this.designApps = const [('app', 'App')],
  });

  /// Mesma infra com outro nome de exibição (o salvo em Marca › Nome da infraestrutura).
  InfraWorkspaceConfig withLabel(String newLabel) => newLabel == label
      ? this
      : InfraWorkspaceConfig(
          key: key,
          label: newLabel,
          accent: accent,
          iaName: iaName,
          nicheHint: nicheHint,
          sector: sector,
          icon: icon,
          screens: screens,
          oculta: oculta,
          brandEcosystem: brandEcosystem,
          brandAppLabel: brandAppLabel,
          brandSubtitle: brandSubtitle,
          brandIcon: brandIcon,
          platformSlug: platformSlug,
          appKind: appKind,
          hasSitePlans: hasSitePlans,
          extraTaskKeywords: extraTaskKeywords,
          odisseiaProducts: odisseiaProducts,
          designApps: designApps,
        );

  /// Nome do produto (`app` → "App") ou o próprio segmento se não for conhecido.
  String productLabel(String seg) => odisseiaProducts.firstWhere((p) => p.$1 == seg, orElse: () => (seg, seg)).$2;

  /// Existe um app com operação real por trás da infra (qualquer tipo).
  bool get hasApp => appKind != InfraAppKind.none;

  /// Blocos exclusivos do ImobGrowth (base de imóveis, memória, app → site, módulos do app).
  bool get hasImobApp => appKind == InfraAppKind.imob;

  /// O app da infra é o GrillFlow: os clientes são os restaurantes.
  bool get hasGrillApp => appKind == InfraAppKind.grill;

  String get basePath => '/alinhamento/operacao/infra-ia/$key';

  /// Nome da tela no menu e na busca.
  String screenLabel(InfraScreen s) => s == InfraScreen.jarvis ? iaName : s.label;

  /// Rota de uma tela gerada (`.../growth-restaurante/mercado`).
  String screenPath(InfraScreen s) => '$basePath/${s.seg}';

  /// Palavras que ligam uma tarefa/plano a esta infra (Tarefas).
  List<String> get taskKeywords => [label.toLowerCase(), key, ...extraTaskKeywords];

  /// Tag de nota rápida das tarefas ("#growthrestaurante").
  String get taskTag => '#${key.replaceAll('-', '')}';

  /// Infras com menu e rotas gerados por esta config.
  static List<InfraWorkspaceConfig> get generated => [for (final c in all) if (c.screens.isNotEmpty) c];

  static const imobgrowth = InfraWorkspaceConfig(
    key: 'imobgrowth',
    label: 'ImobGrowth',
    // Hoje o produto é o Next.js (`pagina/`). Remova para voltar ao menu quando houver app.
    oculta: true,
    iaName: 'Imob IA',
    accent: Color(0xFF0EA5E9),
    nicheHint: 'Ex.: Corretor de lançamentos',
    sector: kImobSector,
    icon: Icons.real_estate_agent_rounded,
    brandEcosystem: 'imobgrowth',
    brandAppLabel: 'ImobGrowth',
    brandSubtitle: 'Infraestrutura de Growth Imobiliário',
    brandIcon: Icons.trending_up_rounded,
    appKind: InfraAppKind.imob,
    hasSitePlans: true,
    screens: kInfraScreensWithoutApp,
    extraTaskKeywords: ['imob growth', 'corretorlink'],
    odisseiaProducts: [('app', 'App'), ('web', 'Web'), ('sites', 'Sites')],
  );

  static const growthRestaurante = InfraWorkspaceConfig(
    key: 'growth-restaurante',
    label: 'Growth Restaurante',
    // O produto é o Next.js (`pagina/`). Remova para voltar ao menu.
    oculta: true,
    iaName: 'Restaurante IA',
    accent: Color(0xFFFF6B00),
    nicheHint: 'Ex.: Pizzarias com delivery',
    sector: kRestauranteSector,
    icon: Icons.restaurant_rounded,
    screens: kInfraScreensWithGrillApp,
    appKind: InfraAppKind.grill,
    brandEcosystem: 'growth_restaurante',
    brandAppLabel: 'Growth Restaurante',
    brandSubtitle: 'Infraestrutura de Growth para Restaurantes',
    odisseiaProducts: [('pdv', 'PDV'), ('app', 'App')],
    designApps: [('app', 'App'), ('pdv', 'PDV')],
  );

  static const fightGrowth = InfraWorkspaceConfig(
    key: 'fightgrowth',
    label: 'FightGrowth',
    iaName: 'Fight IA',
    accent: Color(0xFFE11D48),
    nicheHint: 'Ex.: Academias de jiu-jitsu',
    sector: kFightSector,
    icon: Icons.sports_martial_arts_rounded,
    screens: kInfraScreensWithoutApp,
    brandEcosystem: 'fightgrowth',
    brandAppLabel: 'FightGrowth',
    brandSubtitle: 'Infraestrutura de Growth para Artes Marciais',
    platformSlug: 'fitflow',
    odisseiaProducts: [('app', 'App'), ('web', 'Web'), ('sites', 'Sites')],
  );

  static const autoGrowth = InfraWorkspaceConfig(
    key: 'autogrowth',
    label: 'AutoGrowth',
    iaName: 'Auto IA',
    accent: Color(0xFF14B8A6),
    nicheHint: 'Ex.: Revendas multimarcas de carros e motos',
    sector: kAutoSector,
    icon: Icons.directions_car_rounded,
    screens: kInfraScreensWithoutApp,
    brandEcosystem: 'autogrowth',
    brandAppLabel: 'AutoGrowth',
    brandSubtitle: 'Infraestrutura de Growth para Revendas de Veículos',
    platformSlug: 'autoflow',
    extraTaskKeywords: ['auto growth'],
    odisseiaProducts: [('app', 'App')],
  );

  static const all = [imobgrowth, growthRestaurante, fightGrowth, autoGrowth];

  static InfraWorkspaceConfig? byKey(String key) {
    for (final c in all) {
      if (c.key == key) return c;
    }
    return null;
  }
}

/// Nome de exibição da infra (o salvo em Marca) ou o padrão da config. Assina mudanças.
String infraDisplayName(WidgetRef ref, InfraWorkspaceConfig cfg) {
  final eco = cfg.brandEcosystem;
  final name = eco == null ? null : ref.watch(ecosystemNamesProvider).asData?.value[eco];
  return name == null || name.isEmpty ? cfg.label : name;
}

/// Rota de uma tela da infra em exibição: `infraPath(context, 'nichos')`.
String infraPath(BuildContext context, String sub) => '${InfraWorkspaceScope.of(context).basePath}/$sub';

/// Entrega a [InfraWorkspaceConfig] às telas abaixo. Sem escopo, vale o ImobGrowth.
/// O `label` entregue já é o nome personalizado da infra (Brand Studio › Marca), quando houver.
class InfraWorkspaceScope extends ConsumerWidget {
  final InfraWorkspaceConfig config;
  final Widget child;

  const InfraWorkspaceScope({super.key, required this.config, required this.child});

  static InfraWorkspaceConfig of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InfraScopeInherited>()?.config ?? InfraWorkspaceConfig.imobgrowth;

  /// Lê sem assinar mudanças (initState).
  static InfraWorkspaceConfig read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InfraScopeInherited>()?.config ?? InfraWorkspaceConfig.imobgrowth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eco = config.brandEcosystem;
    final name = eco == null ? null : ref.watch(ecosystemNamesProvider).asData?.value[eco];
    return _InfraScopeInherited(
      config: name == null || name.isEmpty ? config : config.withLabel(name),
      child: child,
    );
  }
}

class _InfraScopeInherited extends InheritedWidget {
  final InfraWorkspaceConfig config;

  const _InfraScopeInherited({required this.config, required super.child});

  @override
  bool updateShouldNotify(_InfraScopeInherited old) =>
      old.config.key != config.key || old.config.label != config.label;
}
