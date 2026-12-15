import 'package:flutter/material.dart';

import '../../dashboard/presentation/fga_financeiro_screen.dart';
import '../../dashboard/presentation/flowos_customize_brand_screen.dart';
import '../../dashboard/presentation/flowos_fitflow_app_clients_screen.dart';
import '../../dashboard/presentation/flowos_fitflow_error_logs_screen.dart';
import '../../dashboard/presentation/flowos_pricing_calculator_screen.dart';
import '../../dashboard/presentation/flowos_product_finance_pricing_screen.dart';
import '../../dashboard/presentation/flowos_product_test_environment_screen.dart';
import '../../dashboard/presentation/flowos_product_users_screen.dart';
import '../../planning/presentation/planning_culture_screen.dart';
import '../../tracking/presentation/map_screen.dart';
import 'aln_page_widgets.dart';
import 'triforce_fitflow_whitelabel_screen.dart';
import 'triforce_sites_management_screen.dart';
export 'triforce_sentinela_trackers_screen.dart' show TriforceSentinelaTrackersScreen;

Map<String, dynamic> _platformMeta(String platformSlug) {
  switch (platformSlug) {
    case 'all':
    case 'ecossistema':
      return {
        'id': 'flowos',
        'name': 'Ecossistema',
        'color': const Color(0xFF00E5FF),
        'icon': Icons.bug_report_rounded,
      };
    case 'fitflow':
      return {
        'id': 'fitflow',
        'name': 'FitFlow',
        'color': const Color(0xFF00E5FF),
        'icon': Icons.fitness_center_rounded,
      };
    case 'sentinela':
    case 'guardian':
      return {
        'id': 'guardian',
        'name': 'Sentinela GPS',
        'color': const Color(0xFF00E5FF),
        'icon': Icons.gps_fixed_rounded,
      };
    case 'agenda':
    case 'barberflow':
      return {
        'id': 'barberflow',
        'name': 'Agenda OS',
        'color': const Color(0xFF8B5CF6),
        'icon': Icons.calendar_month_rounded,
      };
    case 'grillflow':
      return {
        'id': 'grillflow',
        'name': 'GrillFlow',
        'color': const Color(0xFFFF6B00),
        'icon': Icons.restaurant_rounded,
      };
    case 'triforce':
    case 'alinhamento':
      return {
        'id': 'alinhamento',
        'name': 'Triforce',
        'color': const Color(0xFFA855F7),
        'icon': Icons.auto_awesome_rounded,
      };
    case 'corretorlink':
      return {
        'id': 'corretorlink',
        'name': 'CorretorLink',
        'color': const Color(0xFF10B981),
        'icon': Icons.real_estate_agent_rounded,
      };
    case 'autoflow':
    default:
      return {
        'id': 'autoflow',
        'name': 'AutoFlow',
        'color': const Color(0xFF10B981),
        'icon': Icons.directions_car_filled_rounded,
      };
  }
}

/// Wrapper do Triforce Operação para a tela de Preço, Margem e Finanças por plataforma.
class TriforcePlatformFinancePricingScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformFinancePricingScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSProductFinancePricingScreen(
        key: ValueKey('finance_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Wrapper do Triforce Operação para o Simulador de Preço do Contrato por plataforma.
class TriforcePlatformPricingCalculatorScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformPricingCalculatorScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSPricingCalculatorScreen(
        key: ValueKey('calc_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Wrapper do Triforce Operação para o Ambiente de Teste por plataforma.
class TriforcePlatformTestEnvironmentScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformTestEnvironmentScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSProductTestEnvironmentScreen(
        key: ValueKey('test_env_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Wrapper do Triforce Operação para Personalizar Marca por plataforma.
class TriforcePlatformCustomizeBrandScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformCustomizeBrandScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSCustomizeBrandScreen(
        key: ValueKey('brand_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Wrapper do Triforce Operação para Branding White Label por plataforma.
class TriforcePlatformWhiteLabelScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformWhiteLabelScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    if (platformSlug == 'fitflow') {
      return const TriforceFitflowWhiteLabelScreen();
    }
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSProductUsersScreen(
        key: ValueKey('whitelabel_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        initialTab: 1,
        hideTabBar: true,
        embeddedInTriforce: true,
      ),
    );
  }
}

// Tela de Rastreadores re-exportada de triforce_sentinela_trackers_screen.dart.

/// Wrapper do Triforce Operação para Logs de Erros por plataforma.
class TriforcePlatformErrorLogsScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformErrorLogsScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSFitflowErrorLogsScreen(
        key: ValueKey('error_logs_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Logs de Erros só do ImobGrowth (app Flutter + site).
class TriforceImobgrowthErrorLogsScreen extends StatelessWidget {
  const TriforceImobgrowthErrorLogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: FlowOSFitflowErrorLogsScreen(
        key: const ValueKey('error_logs_imobgrowth'),
        productId: 'imobgrowth',
        productData: const {'id': 'imobgrowth', 'color': Color(0xFF0EA5E9)},
        embeddedInTriforce: true,
        scopedSourceApps: const ['imobgrowth', 'imobgrowth_site'],
        scopeTitle: 'Logs de Erros · ImobGrowth',
        scopeSubtitle:
            'Exceções, crashes e stack traces do app e do site ImobGrowth',
      ),
    );
  }
}

/// Sites dos clientes ImobGrowth (ligar/desligar).
class TriforceImobgrowthSitesScreen extends StatelessWidget {
  const TriforceImobgrowthSitesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: TriforceSitesManagementScreen(onlyInfra: true),
    );
  }
}

/// Wrapper do Triforce Operação para Instalações do App por plataforma.
class TriforcePlatformAppClientsScreen extends StatelessWidget {
  final String platformSlug;

  const TriforcePlatformAppClientsScreen({
    super.key,
    required this.platformSlug,
  });

  @override
  Widget build(BuildContext context) {
    final meta = _platformMeta(platformSlug);
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowOSFitflowAppClientsScreen(
        key: ValueKey('app_clients_${meta['id']}'),
        productId: meta['id'] as String,
        productData: meta,
        embeddedInTriforce: true,
      ),
    );
  }
}

/// Wrapper do Triforce Operação para o Financeiro (Sentinela GPS / FGA).
class TriforceSentinelaFinanceiroScreen extends StatelessWidget {
  const TriforceSentinelaFinanceiroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.business,
      body: FgaFinanceiroScreen(embeddedInTriforce: true),
    );
  }
}

/// Wrapper do Triforce Operação -> Empresa para Cultura & Propósito.
class TriforceEmpresaCulturaScreen extends StatelessWidget {
  const TriforceEmpresaCulturaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: PlanningCultureScreen(embeddedInTriforce: true),
    );
  }
}

/// Wrapper do Triforce Plataformas para Gerenciamento de Sites.
class TriforceSitesScreen extends StatelessWidget {
  const TriforceSitesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: TriforceSitesManagementScreen(),
    );
  }
}

/// Wrapper do Triforce Plataformas para o Mapa em Tempo Real do Sentinela GPS.
class TriforceSentinelaLiveMapScreen extends StatelessWidget {
  const TriforceSentinelaLiveMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: MapScreen(
        isGlobalMap: true,
        hideBackButton: true,
      ),
    );
  }
}

