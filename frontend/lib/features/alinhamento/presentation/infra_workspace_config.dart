import 'package:flutter/material.dart';

import '../data/infra_sector.dart';

/// Telas padrão de uma infra gerada por config. Rotas, menu lateral e árvore do Triforce leem
/// esta lista: para uma infra ter uma tela, basta listá-la em [InfraWorkspaceConfig.screens].
enum InfraScreen {
  mercado('mercado', 'Mercado', Icons.public_rounded),
  nichos('nichos', 'Nichos', Icons.hub_rounded, prefix: true),
  dores('dores', 'Dores', Icons.healing_rounded),
  personas('personas', 'Persona', Icons.person_search_rounded),
  marca('marca', 'Marca', Icons.palette_outlined),
  oferta('oferta', 'Mecanismo / Oferta', Icons.diamond_rounded),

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
  financeiro('financeiro', 'Financeiro', Icons.account_balance_wallet_outlined);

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

/// Todas as telas que uma infra com app e site (o ImobGrowth) pode ter; as geradas usam um subconjunto.
const kInfraScreensWithoutApp = <InfraScreen>[
  InfraScreen.mercado,
  InfraScreen.nichos,
  InfraScreen.dores,
  InfraScreen.personas,
  InfraScreen.marca,
  InfraScreen.oferta,
  InfraScreen.infraestrutura,
  InfraScreen.mapaMental,
  InfraScreen.jarvis,
  InfraScreen.modulos,
  InfraScreen.precificacao,
  InfraScreen.relatorios,
  InfraScreen.tarefas,
  InfraScreen.financeiro,
];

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

  /// Exemplo de nome de nicho exibido no formulário.
  final String nicheHint;

  /// Vocabulário do setor nos prompts de IA.
  final InfraSector sector;

  /// Ecossistema do app da infra no Brand Studio (logo, cores, login). Nulo = ainda não há app.
  final String? brandEcosystem;

  /// Nome do app nesse ecossistema ("CorretorLink").
  final String? brandAppLabel;

  /// A infra já tem app/produto no ar com dados vivos (base de imóveis, integração app → site).
  /// Sem app, as camadas não mostram esses blocos nem as sugestões prontas do produto.
  final bool hasApp;

  /// A infra publica planos num site-catálogo (`/planos`). Sem site, a seção "Planos do site" some.
  final bool hasSitePlans;

  /// Ícone da infra no menu.
  final IconData icon;

  /// Telas geradas (rotas + menu). Vazio = infra legada com rotas e menu escritos à mão (ImobGrowth).
  final List<InfraScreen> screens;

  const InfraWorkspaceConfig({
    required this.key,
    required this.label,
    required this.accent,
    required this.nicheHint,
    required this.sector,
    this.icon = Icons.auto_awesome_rounded,
    this.screens = const [],
    this.brandEcosystem,
    this.brandAppLabel,
    this.hasApp = false,
    this.hasSitePlans = false,
  });

  String get basePath => '/alinhamento/operacao/infra-ia/$key';

  /// Rota de uma tela gerada (`.../growth-restaurante/mercado`).
  String screenPath(InfraScreen s) => '$basePath/${s.seg}';

  /// Palavras que ligam uma tarefa/plano a esta infra (Tarefas).
  List<String> get taskKeywords => [label.toLowerCase(), key];

  /// Tag de nota rápida das tarefas ("#growthrestaurante").
  String get taskTag => '#${key.replaceAll('-', '')}';

  /// Infras com menu e rotas gerados por esta config.
  static List<InfraWorkspaceConfig> get generated => [for (final c in all) if (c.screens.isNotEmpty) c];

  static const imobgrowth = InfraWorkspaceConfig(
    key: 'imobgrowth',
    label: 'ImobGrowth',
    accent: Color(0xFF0EA5E9),
    nicheHint: 'Ex.: Corretor de lançamentos',
    sector: kImobSector,
    icon: Icons.real_estate_agent_rounded,
    brandEcosystem: 'imobgrowth',
    brandAppLabel: 'ImobGrowth',
    hasApp: true,
    hasSitePlans: true,
  );

  static const growthRestaurante = InfraWorkspaceConfig(
    key: 'growth-restaurante',
    label: 'Growth Restaurante',
    accent: Color(0xFFFF6B00),
    nicheHint: 'Ex.: Pizzarias com delivery',
    sector: kRestauranteSector,
    icon: Icons.restaurant_rounded,
    screens: kInfraScreensWithoutApp,
    brandEcosystem: 'growth_restaurante',
    brandAppLabel: 'Growth Restaurante',
  );

  static const all = [imobgrowth, growthRestaurante];

  static InfraWorkspaceConfig? byKey(String key) {
    for (final c in all) {
      if (c.key == key) return c;
    }
    return null;
  }
}

/// Rota de uma tela da infra em exibição: `infraPath(context, 'nichos')`.
String infraPath(BuildContext context, String sub) => '${InfraWorkspaceScope.of(context).basePath}/$sub';

/// Entrega a [InfraWorkspaceConfig] às telas abaixo. Sem escopo, vale o ImobGrowth.
class InfraWorkspaceScope extends InheritedWidget {
  final InfraWorkspaceConfig config;

  const InfraWorkspaceScope({super.key, required this.config, required super.child});

  static InfraWorkspaceConfig of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InfraWorkspaceScope>()?.config ?? InfraWorkspaceConfig.imobgrowth;

  @override
  bool updateShouldNotify(InfraWorkspaceScope old) => old.config.key != config.key;
}
