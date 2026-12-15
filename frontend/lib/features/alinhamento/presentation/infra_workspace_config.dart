import 'package:flutter/material.dart';

import '../data/infra_sector.dart';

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

  const InfraWorkspaceConfig({
    required this.key,
    required this.label,
    required this.accent,
    required this.nicheHint,
    required this.sector,
    this.brandEcosystem,
    this.brandAppLabel,
    this.hasApp = false,
    this.hasSitePlans = false,
  });

  String get basePath => '/alinhamento/operacao/infra-ia/$key';

  static const imobgrowth = InfraWorkspaceConfig(
    key: 'imobgrowth',
    label: 'ImobGrowth',
    accent: Color(0xFF0EA5E9),
    nicheHint: 'Ex.: Corretor de lançamentos',
    sector: kImobSector,
    brandEcosystem: 'corretor_link',
    brandAppLabel: 'CorretorLink',
    hasApp: true,
    hasSitePlans: true,
  );

  static const growthRestaurante = InfraWorkspaceConfig(
    key: 'growth-restaurante',
    label: 'Growth Restaurante',
    accent: Color(0xFFFF6B00),
    nicheHint: 'Ex.: Pizzarias com delivery',
    sector: kRestauranteSector,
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
