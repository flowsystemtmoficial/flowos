import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../imobgrowth/data/imobgrowth_repository.dart';
import '../data/business.dart';
import 'triforce_imobgrowth_niche_common.dart' show ImobWorkspaceGate, watchImobGrowthInfra;
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';
import 'aln_page_widgets.dart';
import 'business_data_dialog.dart';
import 'business_infra_kpi_dialog.dart' show BizInfraMonthlyReportDialog;
import 'market_links_dialog.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kGreen = Color(0xFF34D399);
const _kBlue = Color(0xFF38BDF8);

String _brl(double v) {
  final digits = v.round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return 'R\$ ${v < 0 ? '-' : ''}$buf';
}

/// Negócio › INFRA IA › Relatórios
///
/// Central de relatórios das infraestruturas: Relatório Mensal, Dados do negócio
/// e Mercados vinculados de cada uma. Com [onlyImob], mostra só as "Imob…".
class BusinessReportsScreen extends ConsumerStatefulWidget {
  final bool onlyImob;
  const BusinessReportsScreen({super.key, this.onlyImob = false});

  @override
  ConsumerState<BusinessReportsScreen> createState() => _ReportsState();
}

class _ReportsState extends ConsumerState<BusinessReportsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final marketsData = ref.watch(businessMarketsProvider).valueOrNull;
    final links = marketsData == null ? const <CompanyRow>[] : companyRows(marketsData['links']);
    final cfg = InfraWorkspaceScope.of(context);
    final title = widget.onlyImob ? '${cfg.label} · Relatórios' : 'Relatórios';

    return AlnScaffold(
      navIndex: widget.onlyImob ? AlnBottomNav.infraIa : AlnBottomNav.business,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.assignment_outlined, color: _kGreen),
          const SizedBox(width: 10),
          Flexible(child: Text(title, style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () {
              ref.invalidate(businessProvider);
              ref.invalidate(businessMarketsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (data) {
          var infras = data.infrastructures.toList();
          if (widget.onlyImob) {
            final imob = watchImobGrowthInfra(ref, data);
            if (imob == null) return const ImobWorkspaceGate();
            infras = [imob];
          }
          final q = _query.trim().toLowerCase();
          final visible = infras
              .where((i) => q.isEmpty || i.name.toLowerCase().contains(q) || i.client.toLowerCase().contains(q))
              .toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

          // No ImobGrowth, a receita vem dos clientes (mensalidades), não do valor digitado na infra.
          // Só infras com app próprio têm clientes (tenants); o restaurante usa o valor da infra.
          final tenants = widget.onlyImob && cfg.hasImobApp ? ref.watch(imobAdminTenantsProvider).valueOrNull : null;
          // Growth Restaurante: a receita vem dos restaurantes GrillFlow com plano pago em dia.
          final grill = widget.onlyImob && cfg.hasGrillApp ? ref.watch(grillOperationProvider).valueOrNull : null;
          final paying = tenants?.where((t) => t.isPaying).toList();
          final payingCount = grill?.summary.paying ?? paying?.length ?? 0;
          final mrr = grill?.summary.mrr ?? paying?.fold<double>(0, (s, t) => s + t.monthlyFee);
          final revenue = mrr ?? infras.fold<double>(0, (s, i) => s + i.revenue);
          final margin = mrr == null
              ? infras.fold<double>(0, (s, i) => s + i.margin)
              : mrr - infras.fold<double>(0, (s, i) => s + i.monthlyCost);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Text(
                'Relatório mensal, dados do negócio e mercados vinculados de cada infraestrutura em um só lugar.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 10, children: [
                _Kpi(label: 'Infraestruturas', value: '${infras.length}'),
                _Kpi(
                  label: mrr == null ? 'Receita/mês' : 'MRR real ($payingCount clientes pagantes)',
                  value: _brl(revenue),
                  color: _kBlue,
                ),
                if (grill != null) ...[
                  _Kpi(
                    label: 'Atrasados',
                    value: '${grill.summary.late}',
                    color: const Color(0xFFF87171),
                  ),
                  _Kpi(
                    label: 'Vendas dos clientes (30 dias)',
                    value: _brl(grill.summary.clientsRevenue30d),
                    color: _kGreen,
                  ),
                  _Kpi(
                    label: 'Sem vender há 30 dias',
                    value: '${grill.summary.idle30d}',
                    color: grill.summary.idle30d == 0 ? Colors.white : const Color(0xFFF59E0B),
                  ),
                ],
                if (tenants != null) ...[
                  _Kpi(
                    label: 'Atrasados',
                    value: '${tenants.where((t) => t.isActive && t.paymentStatus == 'atrasado').length}',
                    color: const Color(0xFFF87171),
                  ),
                  _Kpi(
                    label: 'Leads dos clientes no mês',
                    value: '${tenants.fold<int>(0, (s, t) => s + t.leadsMonth)}',
                    color: _kGreen,
                  ),
                ],
                _Kpi(
                  label: 'Margem/mês',
                  value: _brl(margin),
                  color: margin >= 0 ? _kGreen : const Color(0xFFF87171),
                ),
              ]),
              const SizedBox(height: 14),
              SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: alnText(13),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Buscar infraestrutura ou cliente',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Text(
                    infras.isEmpty
                        ? (widget.onlyImob
                            ? 'Nenhuma infraestrutura encontrada para ${cfg.label}. Abra Mercado para criar o workspace.'
                            : 'Nenhuma infraestrutura cadastrada ainda.')
                        : 'Nenhuma infraestrutura encontrada.',
                    textAlign: TextAlign.center,
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                )
              else
                LayoutBuilder(builder: (context, c) {
                  final columns = c.maxWidth >= 900 ? 2 : 1;
                  final width = (c.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final infra in visible)
                      SizedBox(
                        width: width,
                        child: _InfraReportCard(
                          infra: infra,
                          data: data,
                          marketCount: links.where((l) => l['infrastructure_id'] == infra.id).length,
                          onMarketsChanged: () => ref.invalidate(businessMarketsProvider),
                        ),
                      ),
                  ]);
                }),
            ],
          );
        },
      ),
    );
  }
}

class _InfraReportCard extends StatelessWidget {
  final BizInfra infra;
  final BusinessData data;
  final int marketCount;
  final VoidCallback onMarketsChanged;
  const _InfraReportCard({
    required this.infra,
    required this.data,
    required this.marketCount,
    required this.onMarketsChanged,
  });

  @override
  Widget build(BuildContext context) {
    final pct = infra.marginPct;
    final marginColor = infra.margin >= 0 ? _kGreen : const Color(0xFFF87171);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(infra.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(15.5, weight: FontWeight.w800)),
        Text(infra.client.isEmpty ? 'Sem cliente' : infra.client,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 8, children: [
          _Value(label: 'Receita/mês', value: infra.revenue > 0 ? _brl(infra.revenue) : '—'),
          _Value(label: 'Custo/mês', value: infra.monthlyCost > 0 ? _brl(infra.monthlyCost) : '—'),
          _Value(
            label: 'Margem',
            value: pct == null ? '—' : '${_brl(infra.margin)} (${pct.toStringAsFixed(0)}%)',
            color: pct == null ? null : marginColor,
          ),
          _Value(label: 'KPI', value: infra.hasPrimaryKpi ? infra.kpiName : '—'),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: _kGreen.withValues(alpha: 0.15),
              foregroundColor: _kGreen,
            ),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => BizInfraMonthlyReportDialog(infra: infra, data: data),
            ),
            icon: const Icon(Icons.assignment_outlined, size: 16),
            label: const Text('Relatório Mensal'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: _kBlue),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => BusinessDataDialog(infrastructureId: infra.id, name: infra.name),
            ),
            icon: const Icon(Icons.storage_outlined, size: 16),
            label: const Text('Dados do negócio'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: _kBlue),
            onPressed: () async {
              await linkMarketsDialog(context, infra.id, infra.name);
              onMarketsChanged();
            },
            icon: const Icon(Icons.public, size: 16),
            label: Text('Mercados vinculados ($marketCount)'),
          ),
        ]),
      ]),
    );
  }
}

class _Value extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Value({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: alnText(11, color: kAlnTextSec)),
        Text(value, style: alnText(14, weight: FontWeight.w800, color: color ?? Colors.white)),
      ]);
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Kpi({required this.label, required this.value, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: alnText(19, weight: FontWeight.w800, color: color)),
          Text(label, style: alnText(11.5, color: kAlnTextSec)),
        ]),
      );
}
