import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';
import '../providers/grill_caixa_provider.dart';
import '../providers/grill_pdv_provider.dart';
import '../providers/grill_reports_provider.dart';
import '../providers/grill_menu_provider.dart';

class GrillPromoCarousel extends ConsumerWidget {
  const GrillPromoCarousel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final reportsAsync = ref.watch(grillReportsProvider);
    final pdvAsync = ref.watch(grillPdvProvider);
    final caixaAsync = ref.watch(grillCaixaProvider);
    final menuAsync = ref.watch(grillMenuProvider);
    final currency = NumberFormat.simpleCurrency(locale: 'pt_BR');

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
        occupiedTables: occupiedTables,
        totalTables: totalTables,
        currency: currency,
      ),
      reportsAsync.when(
        loading: () => _slideShell(primary, 'Ticket Médio', '...', Icons.receipt_long_outlined),
        error: (_, __) => _slideShell(primary, 'Ticket Médio', '—', Icons.receipt_long_outlined),
        data: (data) => _slideShell(
          primary,
          'Ticket Médio',
          currency.format(data.ticketMedio),
          Icons.receipt_long_outlined,
        ),
      ),
      caixaAsync.when(
        loading: () => _slideShell(primary, 'Status do Caixa', '...', Icons.point_of_sale_outlined),
        error: (_, __) => _slideShell(primary, 'Status do Caixa', 'Fechado', Icons.point_of_sale_outlined),
        data: (caixa) => _slideShell(
          primary,
          'Status do Caixa',
          caixa != null && caixa.status == 'aberto' ? 'Aberto' : 'Fechado',
          Icons.point_of_sale_outlined,
          subtitle: caixa != null && caixa.status == 'aberto'
              ? currency.format(caixa.currentBalance)
              : 'Toque em Caixa para abrir',
        ),
      ),
      reportsAsync.when(
        loading: () => _slideShell(primary, 'Mix de Vendas', '...', Icons.local_fire_department_outlined),
        error: (_, __) => _slideShell(primary, 'Mix de Vendas', '—', Icons.local_fire_department_outlined),
        data: (data) {
          final total = data.categoryCarnes + data.categoryBebidas + data.categoryExtras;
          final carnesPct = total > 0 ? (data.categoryCarnes / total * 100).round() : 0;
          return _slideShell(
            primary,
            'Mix de Vendas',
            '$carnesPct% carnes',
            Icons.local_fire_department_outlined,
            subtitle: 'Bebidas ${total > 0 ? (100 - carnesPct) : 0}%',
          );
        },
      ),
      menuAsync.when(
        loading: () => _slideShell(primary, 'Estoque', '...', Icons.inventory_2_outlined),
        error: (_, __) => _slideShell(primary, 'Estoque', '—', Icons.inventory_2_outlined),
        data: (produtos) {
          final low = produtos.where((p) => p.estoqueMinimo > 0 && p.estoqueAtual <= p.estoqueMinimo).length;
          return _slideShell(
            primary,
            'Alertas Estoque',
            low > 0 ? '$low item(ns)' : 'OK',
            Icons.inventory_2_outlined,
            subtitle: low > 0 ? 'Estoque abaixo do mínimo' : 'Níveis normais',
          );
        },
      ),
    ];

    return SizedBox(
      height: 200,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: slides.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) => SizedBox(
          width: index == 0 ? 320 : 280,
          child: slides[index],
        ),
      ),
    );
  }

  Widget _operationsSlide({
    required Color primary,
    required AsyncValue<StrategicData> reportsAsync,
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
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: reportsAsync.when(
                  loading: () => _metricColumn(
                    label: 'Faturamento',
                    value: '...',
                    subtitle: null,
                  ),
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
              Container(
                width: 1,
                height: 52,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: Colors.white.withValues(alpha: 0.12),
              ),
              Expanded(
                child: _metricColumn(
                  label: 'Mesas Ocupadas',
                  value: mesasLabel,
                  subtitle: 'Salão em tempo real',
                ),
              ),
            ],
          ),
        ],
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
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            height: 1.1,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
          ),
        ],
      ],
    );
  }

  Widget _slideShell(
    Color primary,
    String title,
    String value,
    IconData icon, {
    String? subtitle,
  }) {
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
              Icon(icon, color: primary, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}
