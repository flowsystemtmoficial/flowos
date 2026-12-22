import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/grillflow/data/grill_app_insights.dart';
import 'package:flow_os/features/grillflow/data/grill_pdv_telemetry.dart' show PdvHealth;
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'app_perfil_card.dart';
import 'triforce_corretorlink_versions_screen.dart';
import 'aln_page_widgets.dart';
import 'app/app_sections.dart';
import 'infra_workspace_config.dart';
import 'pdv/pdv_sections.dart';

const _kGrillTools = '/alinhamento/operacao/plataformas/grillflow';

/// Growth Restaurante App: tela estratégica, em página única, do app GrillFlow (Flutter).
/// Saúde e receita, uso e adoção por restaurante, erros reportados pelo app, versões e white label,
/// e atalhos para as ferramentas que antes ficavam soltas no menu (preço, simulador, ambiente de teste, marca).
/// Cada fonte de dados falha isolada: um card "indisponível" não derruba o resto da página.
class InfraGrillAppScreen extends ConsumerWidget {
  const InfraGrillAppScreen({super.key});

  void _refresh(WidgetRef ref) {
    ref.invalidate(grillOperationProvider);
    ref.invalidate(grillAppErrorsProvider);
    ref.invalidate(grillAppOrgsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = InfraWorkspaceScope.of(context);
    final ops = ref.watch(grillOperationProvider);
    final errors = ref.watch(grillAppErrorsProvider);
    final orgs = ref.watch(grillAppOrgsProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Icon(Icons.smartphone_rounded, color: cfg.accent),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                '${cfg.label} App',
                style: alnText(18, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => _refresh(ref),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: ops.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Não foi possível carregar os restaurantes.\n$e',
              style: alnText(13, color: Colors.redAccent),
            ),
          ),
        ),
        data: (op) => RefreshIndicator(
          onRefresh: () async => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: _sections(context, ref, cfg, op, errors, orgs),
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    WidgetRef ref,
    InfraWorkspaceConfig cfg,
    GrillOperation op,
    AsyncValue<List<AppErrorLog>> errors,
    AsyncValue<List<AppOrg>> orgs,
  ) {
    final restaurants = op.restaurants;
    final revenue = computeAppRevenue(restaurants);
    final errorLogs = errors.valueOrNull ?? const <AppErrorLog>[];
    final health = switch (appHealth(
      revenue: revenue,
      openErrors: errorLogs.length,
    )) {
      AppHealth.good => PdvHealth.good,
      AppHealth.attention => PdvHealth.attention,
      AppHealth.critical => PdvHealth.critical,
    };
    final sales30d = restaurants.fold<int>(0, (s, r) => s + r.sales30d);

    Widget unavailable(String what, Object e) => PdvCard(
      title: '$what indisponível',
      icon: Icons.cloud_off_rounded,
      child: Text(
        '${'$e'.replaceFirst('Exception: ', '')}. As demais seções seguem funcionando.',
        style: alnText(12.5, color: kPdvAmber),
      ),
    );
    const gap = SizedBox(height: 14);

    return [
      AppPerfilCard(infra: cfg.key, app: 'app'),
      gap,
      PdvHealthStrip(
        health: health,
        kpis: [
          PdvKpi('Restaurantes', '${revenue.total}'),
          PdvKpi(
            'Pagantes',
            '${revenue.paying}',
            color: kPdvGreen,
            hint: 'Plano pago e acesso em dia',
          ),
          PdvKpi('MRR', appMoney(revenue.mrr), color: kPdvGreen),
          PdvKpi('Em teste', '${revenue.trial}', color: kPdvBlue),
          PdvKpi(
            'Atrasados',
            '${revenue.late}',
            color: revenue.late > 0 ? kPdvAmber : Colors.white,
          ),
          PdvKpi(
            'Expirados',
            '${revenue.expired}',
            color: revenue.expired > 0 ? kPdvRed : Colors.white,
          ),
          PdvKpi(
            'Vendas 30d',
            '$sales30d',
            hint: 'Vendas fechadas pelos restaurantes no app',
          ),
          PdvKpi(
            'Erros abertos',
            errors.hasValue ? '${errorLogs.length}' : '—',
            color: errorLogs.isEmpty ? kPdvGreen : kPdvRed,
            hint: 'Reportados pelo app GrillFlow',
          ),
        ],
      ),
      gap,
      PdvResponsiveRow(
        children: [
          AppRevenueCard(revenue: revenue),
          AppSalesCard(restaurants: restaurants),
        ],
      ),
      gap,
      AppRestaurantsCard(restaurants: restaurants),
      gap,
      errors.when(
        loading: () => const PdvCard(
          title: 'Erros do app',
          icon: Icons.bug_report_rounded,
          child: LinearProgressIndicator(),
        ),
        error: (e, _) => unavailable('Erros do app', e),
        data: (logs) => Column(
          children: [
            AppErrorsChartCard(logs: logs),
            gap,
            AppErrorsListCard(logs: logs),
          ],
        ),
      ),
      gap,
      PdvCard(
        title: 'Versões & Distribuição',
        subtitle:
            'Gere o APK na nuvem. Os celulares instalados atualizam sozinhos (obrigatório).',
        icon: Icons.system_update_rounded,
        child: TriforceCorretorLinkVersionsScreen(
          slug: 'grillflow',
          title: 'GrillFlow',
          pwaUrl: 'https://grillflow.fgaos.com.br',
          flavorMatch: 'grillflow',
          embedded: true,
          defaultForce: true,
          tenantsLoader: () async => [
            for (final o in await ref.read(grillAppOrgsProvider.future))
              (slug: o.slug, name: o.name),
          ],
        ),
      ),
      gap,
      orgs.when(
        loading: () => const PdvCard(
          title: 'Versões e white label',
          icon: Icons.palette_rounded,
          child: LinearProgressIndicator(),
        ),
        error: (e, _) => unavailable('Versões e white label', e),
        data: (list) => AppBrandCard(orgs: list),
      ),
      gap,
      AppToolsCard(
        onOpen: (route) => context.go(route),
        tools: [
          const AppToolLink(
            'Preço, Margem e Finanças',
            'Planos, custos e margem do GrillFlow',
            Icons.attach_money_rounded,
            '$_kGrillTools/financas',
          ),
          const AppToolLink(
            'Simulador de Contrato',
            'Simule preço e contrato por restaurante',
            Icons.calculate_rounded,
            '$_kGrillTools/simulador-contrato',
          ),
          const AppToolLink(
            'Ambiente de Teste',
            'Teste o app sem afetar clientes',
            Icons.science_rounded,
            '$_kGrillTools/ambiente-teste',
          ),
          const AppToolLink(
            'Branding White Label',
            'Marca, logo e cores de cada restaurante',
            Icons.palette_rounded,
            '$_kGrillTools/whitelabel',
          ),
          AppToolLink(
            'Financeiro da infra',
            'Custos e receita do Growth Restaurante',
            Icons.account_balance_wallet_outlined,
            cfg.screenPath(InfraScreen.financeiro),
          ),
          AppToolLink(
            'Tarefas',
            'Evolução do app e do produto',
            Icons.task_alt_rounded,
            cfg.screenPath(InfraScreen.tarefas),
          ),
        ],
      ),
    ];
  }
}
