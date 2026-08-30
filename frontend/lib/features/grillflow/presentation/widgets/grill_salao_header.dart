import 'dart:ui';
import 'package:flutter/material.dart';
import '../grill_theme.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

const _kTextSec = Color(0xFFC5C6C7);
const _kSurface = Color(0xFF1F2833);
const _kSurfaceHigh = Color(0xFF2A3644);

final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Barra de status no topo do painel esquerdo (Mapa do Salão)
class GrillSalaoHeader extends StatelessWidget {
  final double faturamentoDia;
  final int mesasOcupadas;
  final int mesasFechando;
  final int totalMesas;
  final String nomeEstabelecimento;

  const GrillSalaoHeader({
    super.key,
    required this.faturamentoDia,
    required this.mesasOcupadas,
    required this.mesasFechando,
    required this.totalMesas,
    required this.nomeEstabelecimento,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        border: const Border(
          bottom: BorderSide(color: Colors.white10, width: 1),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 16,
        children: [
          // Logo + Nome
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white70),
                onPressed: () => context.go('/grillflow/command-center'),
                tooltip: 'Voltar ao Command Center',
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [grillPrimary(context), Color(0xFFFF6B35)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: grillPrimary(context).withValues(alpha: 0.4),
                      blurRadius: 10,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.local_fire_department,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nomeEstabelecimento,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Text(
                    'Mapa do Salão — PDV',
                    style: TextStyle(
                      color: _kTextSec,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // KPIs rápidos
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _QuickKpi(
                  label: 'Faturamento do Dia',
                  value: _currencyFormat.format(faturamentoDia),
                  valueColor: grillPrimary(context),
                  icon: Icons.trending_up,
                ),
                const SizedBox(width: 16),
                _QuickKpi(
                  label: 'Mesas Ativas',
                  value: '$mesasOcupadas / $totalMesas',
                  valueColor: grillSecondary(context),
                  icon: Icons.people_alt_outlined,
                ),
                const SizedBox(width: 16),
                _QuickKpi(
                  label: 'Aguard. Pagamento',
                  value: mesasFechando.toString(),
                  valueColor:
                      mesasFechando > 0 ? grillPrimary(context) : Colors.green.shade400,
                  icon: Icons.receipt_long_outlined,
                ),
                const SizedBox(width: 16),
                // Relógio ao vivo
                _LiveClock(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;

  const _QuickKpi({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: RadialGradient(
                  center: Alignment.topLeft,
                  radius: 1.5,
                  colors: [
                    valueColor.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF09090B).withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF1F2937), width: 1),
                ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 11, color: valueColor.withValues(alpha: 0.8)),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: _kTextSec,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveClock extends StatefulWidget {
  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late String _time;
  late String _date;

  @override
  void initState() {
    super.initState();
    _update();
    // Atualiza a cada segundo via didChangeDependencies / ticker
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      setState(_update);
      return true;
    });
  }

  void _update() {
    final now = DateTime.now();
    _time = DateFormat('HH:mm').format(now);
    _date = DateFormat('EEE, dd MMM', 'pt_BR').format(now);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _time,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          Text(
            _date,
            style: const TextStyle(
              color: _kTextSec,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
