import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../providers/grill_pdv_provider.dart';
import '../providers/grill_reports_provider.dart';
import '../providers/grill_menu_provider.dart';
import 'grill_caixa_carousel_card.dart';

class GrillPromoCarousel extends ConsumerWidget {
  const GrillPromoCarousel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final secondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : const Color(0xFFFFB300);
    final reportsAsync = ref.watch(grillReportsProvider);
    final pdvAsync = ref.watch(grillPdvProvider);
    final menuAsync = ref.watch(grillMenuProvider);
    final currency = NumberFormat.simpleCurrency(locale: 'pt_BR');
    const wideSlideIndexes = {0, 1};

    final occupiedTables = pdvAsync.maybeWhen(
      data: (state) => state.mesasOcupadas,
      orElse: () => 0,
    );
    final totalTables = pdvAsync.maybeWhen(
      data: (state) => state.mesas.length,
      orElse: () => 0,
    );

    final slides = [
      _operationsSlide(
        primary: primary,
        reportsAsync: reportsAsync,
        menuAsync: menuAsync,
        occupiedTables: occupiedTables,
        totalTables: totalTables,
        currency: currency,
      ),
      GrillCaixaCarouselCard(primary: primary, secondary: secondary),
    ];

    return SizedBox(
      height: 220,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: slides.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) => SizedBox(
          width: wideSlideIndexes.contains(index) ? 320 : 280,
          child: slides[index],
        ),
      ),
    );
  }

  Widget _operationsSlide({
    required Color primary,
    required AsyncValue<StrategicData> reportsAsync,
    required AsyncValue<List<Produto>> menuAsync,
    required int occupiedTables,
    required int totalTables,
    required NumberFormat currency,
  }) {
    final mesasLabel = totalTables > 0 ? '$occupiedTables / $totalTables' : '$occupiedTables / —';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: primary.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_outlined, color: primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Operação Hoje',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: reportsAsync.when(
                          loading: () => _metricColumn(label: 'Faturamento', value: '...'),
                          error: (_, __) => _metricColumn(
                            label: 'Faturamento',
                            value: '—',
                            subtitle: 'Indisponível',
                          ),
                          data: (data) => _metricColumn(
                            label: 'Faturamento',
                            value: currency.format(data.totalRevenue),
                            subtitle: '${data.customersServed} clientes',
                          ),
                        ),
                      ),
                      _metricDivider(),
                      Expanded(
                        child: _metricColumn(
                          label: 'Mesas Ocupadas',
                          value: mesasLabel,
                          subtitle: 'Salão em tempo real',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: reportsAsync.when(
                          loading: () => _metricColumn(label: 'Ticket Médio', value: '...'),
                          error: (_, __) => _metricColumn(label: 'Ticket Médio', value: '—'),
                          data: (data) => _metricColumn(
                            label: 'Ticket Médio',
                            value: currency.format(data.ticketMedio),
                          ),
                        ),
                      ),
                      _metricDivider(),
                      Expanded(
                        child: menuAsync.when(
                          loading: () => _metricColumn(label: 'Alertas Estoque', value: '...'),
                          error: (_, __) => _metricColumn(label: 'Alertas Estoque', value: '—'),
                          data: (produtos) {
                            final low = produtos
                                .where((p) => p.estoqueMinimo > 0 && p.estoqueAtual <= p.estoqueMinimo)
                                .length;
                            return _metricColumn(
                              label: 'Alertas Estoque',
                              value: low > 0 ? '$low item(ns)' : 'OK',
                              subtitle: low > 0 ? 'Abaixo do mínimo' : 'Níveis normais',
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: VerticalDivider(
        width: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.12),
      ),
    );
  }

  Widget _metricColumn({
    required String label,
    required String value,
    String? subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            height: 1.1,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ],
      ],
    );
  }
}
