import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/grillflow/data/grill_app_insights.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import '../alinhamento_theme.dart';
import '../pdv/pdv_sections.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

String appMoney(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

Color appPaymentColor(String payment) => switch (payment) {
  'em_dia' => kPdvGreen,
  'teste' => kPdvBlue,
  'atrasado' => kPdvAmber,
  _ => kPdvRed,
};

String appPaymentLabel(String payment) => switch (payment) {
  'em_dia' => 'Em dia',
  'teste' => 'Em teste',
  'atrasado' => 'Atrasado',
  _ => 'Expirado',
};

// ─── Receita e funil ─────────────────────────────────────────────────────────

class AppRevenueCard extends StatelessWidget {
  final AppRevenue revenue;
  const AppRevenueCard({super.key, required this.revenue});

  @override
  Widget build(BuildContext context) {
    final parts = <(String, int, Color)>[
      ('Em dia', revenue.paying, kPdvGreen),
      ('Em teste', revenue.trial, kPdvBlue),
      ('Atrasados', revenue.late, kPdvAmber),
      ('Expirados', revenue.expired, kPdvRed),
    ];
    final shown = parts.where((p) => p.$2 > 0).toList();
    return PdvCard(
      title: 'Receita e funil',
      subtitle: 'MRR = mensalidade dos restaurantes com plano pago em dia',
      icon: Icons.payments_rounded,
      child: revenue.total == 0
          ? const PdvEmpty(
              'Nenhum restaurante cadastrado no GrillFlow ainda.',
              icon: Icons.storefront_outlined,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 34,
                          sections: [
                            for (final p in shown)
                              PieChartSectionData(
                                value: p.$2.toDouble(),
                                color: p.$3,
                                radius: 30,
                                title: '${p.$2}',
                                titleStyle: alnText(
                                  12,
                                  weight: FontWeight.w800,
                                  color: Colors.black,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final p in parts)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: p.$3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      p.$1,
                                      style: alnText(
                                        12.5,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${p.$2}',
                                    style: alnText(12.5, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    _Fig('MRR', appMoney(revenue.mrr), color: kPdvGreen),
                    _Fig(
                      'MRR em risco',
                      appMoney(revenue.mrrAtRisk),
                      color: revenue.mrrAtRisk > 0 ? kPdvAmber : null,
                    ),
                    _Fig('Já pagaram', '${(revenue.paidShare * 100).round()}%'),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'MRR por plano',
                  style: alnText(
                    12,
                    weight: FontWeight.w700,
                    color: kAlnTextSec,
                  ),
                ),
                const SizedBox(height: 6),
                if (revenue.byPlan.isEmpty)
                  Text(
                    'Nenhum plano pago em dia.',
                    style: alnText(12, color: kAlnTextSec),
                  )
                else
                  for (final e
                      in (revenue.byPlan.entries.toList()
                        ..sort((a, b) => b.value.mrr.compareTo(a.value.mrr))))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: Text(
                              e.key == 'premium' ? 'Acesso total' : 'Só PDV',
                              style: alnText(12, weight: FontWeight.w600),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: revenue.mrr == 0
                                    ? 0
                                    : e.value.mrr / revenue.mrr,
                                minHeight: 6,
                                backgroundColor: kAlnBorder,
                                color: e.key == 'premium'
                                    ? kPdvViolet
                                    : kPdvBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${e.value.restaurants} · ${appMoney(e.value.mrr)}',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                if (revenue.trialsEnding.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in revenue.trialsEnding)
                        PdvChip(
                          'Teste de ${r.displayName} acaba em breve',
                          kPdvAmber,
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class _Fig extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Fig(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        value,
        style: alnText(
          18,
          weight: FontWeight.w800,
          color: color ?? Colors.white,
        ),
      ),
      Text(label, style: alnText(11, color: kAlnTextSec)),
    ],
  );
}

// ─── Uso por restaurante ─────────────────────────────────────────────────────

class AppSalesCard extends StatelessWidget {
  final List<GrillRestaurant> restaurants;
  const AppSalesCard({super.key, required this.restaurants});

  @override
  Widget build(BuildContext context) {
    final top = ([
      ...restaurants,
    ]..sort((a, b) => b.sales30d.compareTo(a.sales30d))).take(10).toList();
    final max = top.fold<int>(1, (m, r) => math.max(m, r.sales30d));
    final totalSales = restaurants.fold<int>(0, (s, r) => s + r.sales30d);
    final revenue = restaurants.fold<double>(0, (s, r) => s + r.revenue30d);
    final idle = restaurants.where((r) => r.isIdle).length;
    return PdvCard(
      title: 'Uso do app',
      subtitle: 'Vendas fechadas nos últimos 30 dias (top 10)',
      icon: Icons.bar_chart_rounded,
      child: restaurants.isEmpty
          ? const PdvEmpty(
              'Nenhum restaurante cadastrado.',
              icon: Icons.storefront_outlined,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    _Fig('Vendas 30d', '$totalSales'),
                    _Fig('Receita dos clientes', appMoney(revenue)),
                    _Fig(
                      'Sem vender',
                      '$idle',
                      color: idle > 0 ? kPdvAmber : null,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final r in top)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            r.displayName,
                            style: alnText(12, weight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: r.sales30d / max,
                              minHeight: 8,
                              backgroundColor: kAlnBorder,
                              color: appPaymentColor(r.payment),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 36,
                          child: Text(
                            '${r.sales30d}',
                            textAlign: TextAlign.right,
                            style: alnText(12, weight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  'Cor da barra = situação do pagamento',
                  style: alnText(10.5, color: kAlnTextSec),
                ),
              ],
            ),
    );
  }
}

enum AppRowSort {
  risk('Risco'),
  sales('Vendas 30d'),
  lastSale('Última venda');

  final String label;
  const AppRowSort(this.label);
}

class AppRestaurantsCard extends StatefulWidget {
  final List<GrillRestaurant> restaurants;
  const AppRestaurantsCard({super.key, required this.restaurants});

  @override
  State<AppRestaurantsCard> createState() => _AppRestaurantsCardState();
}

class _AppRestaurantsCardState extends State<AppRestaurantsCard> {
  AppRowSort _sort = AppRowSort.risk;

  @override
  Widget build(BuildContext context) {
    final risks = {for (final r in widget.restaurants) r.slug: appRisks(r)};
    final list = [...widget.restaurants];
    switch (_sort) {
      case AppRowSort.risk:
        list.sort((a, b) {
          final c = risks[b.slug]!.length.compareTo(risks[a.slug]!.length);
          return c != 0 ? c : a.displayName.compareTo(b.displayName);
        });
      case AppRowSort.sales:
        list.sort((a, b) => b.sales30d.compareTo(a.sales30d));
      case AppRowSort.lastSale:
        list.sort(
          (a, b) => (DateTime.tryParse(b.lastSaleAt ?? '') ?? DateTime(0))
              .compareTo(DateTime.tryParse(a.lastSaleAt ?? '') ?? DateTime(0)),
        );
    }
    return PdvCard(
      title: 'Adoção por restaurante',
      subtitle: 'Plano, uso e sinais de risco de churn',
      icon: Icons.storefront_rounded,
      trailing: Wrap(
        spacing: 6,
        children: [
          for (final s in AppRowSort.values)
            ChoiceChip(
              label: Text(s.label, style: alnText(11)),
              selected: _sort == s,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _sort = s),
            ),
        ],
      ),
      child: list.isEmpty
          ? const PdvEmpty(
              'Nenhum restaurante cadastrado no GrillFlow ainda.',
              icon: Icons.storefront_outlined,
            )
          : Column(
              children: [
                for (final r in list)
                  _RestaurantTile(restaurant: r, risks: risks[r.slug]!),
              ],
            ),
    );
  }
}

class _RestaurantTile extends StatelessWidget {
  final GrillRestaurant restaurant;
  final List<String> risks;
  const _RestaurantTile({required this.restaurant, required this.risks});

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.displayName,
                  style: alnText(13.5, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PdvChip(appPaymentLabel(r.payment), appPaymentColor(r.payment)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _Mini(
                'Plano',
                appPlanKey(r.plan) == 'premium' ? 'Acesso total' : 'Só PDV',
              ),
              _Mini('Mensalidade', appMoney(r.monthlyFee)),
              _Mini('Vendas 30d', '${r.sales30d}'),
              _Mini('Ticket médio', appMoney(r.averageTicket)),
              _Mini(
                'Última venda',
                pdvAgo(DateTime.tryParse(r.lastSaleAt ?? '')?.toLocal()),
              ),
              _Mini('Cardápio', '${r.activeMenuItems} itens'),
              _Mini('Clientes', '${r.activeCustomers}'),
              _Mini(
                'Fiado aberto',
                r.openCreditCount == 0
                    ? '—'
                    : '${r.openCreditCount} · ${appMoney(r.openCreditTotal)}',
              ),
            ],
          ),
          if (risks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [for (final k in risks) PdvChip(k, kPdvAmber)],
            ),
          ],
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  const _Mini(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(value, style: alnText(12.5, weight: FontWeight.w700)),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  );
}

// ─── Erros do app ────────────────────────────────────────────────────────────

class AppErrorsChartCard extends StatelessWidget {
  final List<AppErrorLog> logs;
  const AppErrorsChartCard({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    final days = appErrorsByDay(logs);
    final peak = days.fold<int>(0, (m, d) => math.max(m, d.count));
    final maxY = math.max(4, peak).toDouble() * 1.15;
    final interval = math.max(1, (maxY / 4).ceil()).toDouble();
    final occurrences = logs.fold<int>(0, (s, l) => s + l.occurrences);
    return PdvCard(
      title: 'Erros do app nos últimos 14 dias',
      subtitle:
          '${logs.length} erros abertos · $occurrences ocorrências. Barras = erros cuja última ocorrência foi no dia.',
      icon: Icons.bug_report_rounded,
      child: SizedBox(
        height: 180,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: kAlnBorder, strokeWidth: 1),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, _, rod, _) {
                  final d = days[group.x];
                  return BarTooltipItem(
                    '${d.day.day.toString().padLeft(2, '0')}/${d.day.month.toString().padLeft(2, '0')}\n${d.count} erros',
                    alnText(11.5, weight: FontWeight.w700),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: interval,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: alnText(10, color: kAlnTextSec),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= days.length || i.isOdd)
                      return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        days[i].day.day.toString().padLeft(2, '0'),
                        style: alnText(10, color: kAlnTextSec),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: days[i].count.toDouble(),
                      width: 11,
                      color: kPdvRed,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppErrorsListCard extends StatefulWidget {
  final List<AppErrorLog> logs;
  const AppErrorsListCard({super.key, required this.logs});

  @override
  State<AppErrorsListCard> createState() => _AppErrorsListCardState();
}

class _AppErrorsListCardState extends State<AppErrorsListCard> {
  int _shown = 15;

  @override
  Widget build(BuildContext context) {
    final logs = widget.logs;
    return PdvCard(
      title: 'Erros mais frequentes',
      subtitle:
          'Erros abertos reportados pelo app, ordenados por ocorrências. Toque para ver a pilha de chamadas.',
      icon: Icons.local_fire_department_rounded,
      child: logs.isEmpty
          ? const PdvEmpty(
              'Nenhum erro aberto do app GrillFlow.',
              icon: Icons.verified_rounded,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final l in logs.take(_shown)) _ErrorTile(log: l),
                if (logs.length > _shown)
                  TextButton(
                    onPressed: () => setState(() => _shown += 15),
                    child: Text('Mostrar mais (${logs.length - _shown})'),
                  ),
              ],
            ),
    );
  }
}

class _ErrorTile extends ConsumerWidget {
  final AppErrorLog log;
  const _ErrorTile({required this.log});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = [
      if (log.organization != null && log.organization!.isNotEmpty)
        log.organization!,
      if (log.route != null && log.route!.isNotEmpty) log.route!,
      if (log.appVersion != null && log.appVersion!.isNotEmpty)
        'v${log.appVersion}',
      if (log.platform != null && log.platform!.isNotEmpty) log.platform!,
      pdvAgo(log.lastSeenAt),
    ].join(' · ');
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 10),
        dense: true,
        leading: PdvChip('${log.occurrences}×', kPdvRed),
        title: Text(
          log.message,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: alnText(12.5, weight: FontWeight.w600),
        ),
        subtitle: Text(
          meta,
          style: alnText(11, color: kAlnTextSec),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          Consumer(
            builder: (context, ref, _) {
              final stack = ref.watch(grillAppErrorStackProvider(log.id));
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kAlnBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: kAlnBorder),
                ),
                child: stack.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(6),
                    child: LinearProgressIndicator(),
                  ),
                  error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(grillAppErrorStackProvider(log.id)), compact: true),
                  data: (s) => SelectableText(
                    [
                      log.message,
                      s ?? 'Sem pilha de chamadas registrada.',
                    ].join('\n\n'),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: Colors.white70,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─── Versões e white label ───────────────────────────────────────────────────

class AppBrandCard extends StatelessWidget {
  final List<AppOrg> orgs;
  const AppBrandCard({super.key, required this.orgs});

  @override
  Widget build(BuildContext context) {
    final sorted = [...orgs]
      ..sort(
        (a, b) => a.brandScore.compareTo(b.brandScore) != 0
            ? a.brandScore.compareTo(b.brandScore)
            : a.name.compareTo(b.name),
      );
    final complete = orgs.where((o) => o.brandScore == 4).length;
    return PdvCard(
      title: 'Versões e white label',
      subtitle:
          '$complete de ${orgs.length} restaurantes com a marca completa (nome, logo, cores e vídeo de login)',
      icon: Icons.palette_rounded,
      child: orgs.isEmpty
          ? const PdvEmpty(
              'Nenhuma organização cadastrada.',
              icon: Icons.palette_outlined,
            )
          : Column(
              children: [
                for (final o in sorted)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kAlnSurfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _Swatch(o.primaryColor),
                            const SizedBox(width: 4),
                            _Swatch(o.secondaryColor),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                o.hasCustomName ? o.appName : o.name,
                                style: alnText(13.5, weight: FontWeight.w800),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            PdvChip(
                              'Marca ${o.brandScore}/4',
                              o.brandScore == 4
                                  ? kPdvGreen
                                  : (o.brandScore >= 2 ? kPdvAmber : kPdvGray),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 20,
                          runSpacing: 8,
                          children: [
                            _Mini(
                              'Versão do app',
                              'v${o.versionName} (${o.versionCode})',
                            ),
                            _Mini(
                              'Pacote',
                              o.packageId.isEmpty ? '—' : o.packageId,
                            ),
                            _Mini(
                              'Nome próprio',
                              o.hasCustomName ? 'sim' : 'não',
                            ),
                            _Mini('Logo', o.hasLogo ? 'sim' : 'não'),
                            _Mini(
                              'Cores',
                              o.hasCustomColors ? 'sim' : 'padrão',
                            ),
                            _Mini(
                              'Vídeo de login',
                              o.hasLoginVideo ? 'sim' : 'não',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _SiteLinkRow('https://${o.slug}.fgaos.com.br'),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'O endereço web de cada restaurante é <slug>.fgaos.com.br. Instalações por aparelho ainda não são medidas para o GrillFlow; a versão mostrada é a configurada na marca de cada restaurante.',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Endereço web do restaurante (`<slug>.fgaos.com.br`) com copiar e abrir.
class _SiteLinkRow extends StatelessWidget {
  final String url;
  const _SiteLinkRow(this.url);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.language_rounded, size: 15, color: kAlnTextSec),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          url,
          style: alnText(12, color: kPdvBlue),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      IconButton(
        tooltip: 'Copiar link',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.copy_rounded, size: 16, color: kAlnTextSec),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: url));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Link copiado')),
            );
          }
        },
      ),
      IconButton(
        tooltip: 'Abrir',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
        onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      ),
    ],
  );
}

class _Swatch extends StatelessWidget {
  final String hex;
  const _Swatch(this.hex);

  @override
  Widget build(BuildContext context) {
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: v == null || hex.length < 7 ? kAlnBorder : Color(0xFF000000 | v),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: kAlnBorder),
      ),
    );
  }
}

// ─── Ferramentas (as 4 telas que saíram do menu) ─────────────────────────────

class AppToolLink {
  final String label;
  final String hint;
  final IconData icon;
  final String route;
  const AppToolLink(this.label, this.hint, this.icon, this.route);
}

class AppToolsCard extends StatelessWidget {
  final List<AppToolLink> tools;
  final void Function(String route) onOpen;
  const AppToolsCard({super.key, required this.tools, required this.onOpen});

  @override
  Widget build(BuildContext context) => PdvCard(
    title: 'Ferramentas',
    subtitle: 'Preço, simulação, testes e marca do GrillFlow',
    icon: Icons.build_rounded,
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final t in tools)
          SizedBox(
            width: 250,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kAlnBorder),
                padding: const EdgeInsets.all(12),
                alignment: Alignment.centerLeft,
              ),
              onPressed: () => onOpen(t.route),
              child: Row(
                children: [
                  Icon(t.icon, color: kPdvAccent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          t.label,
                          style: alnText(12.5, weight: FontWeight.w700),
                        ),
                        Text(
                          t.hint,
                          style: alnText(10.5, color: kAlnTextSec),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
