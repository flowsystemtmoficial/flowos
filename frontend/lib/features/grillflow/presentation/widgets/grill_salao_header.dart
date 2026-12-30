import 'dart:ui';
import 'package:flutter/material.dart';
import '../grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/auth/auth_provider.dart';
import '../../../../core/auth/auth_service.dart';
import '../../core/grill_access.dart';
import '../../../../core/utils/url_helper.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;

const _kTextSec = Color(0xFFC5C6C7);
const _kSurface = Color(0xFF1F2833);

final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

String _resolveEstablishmentName(AppConfig config, Map<String, dynamic>? userContext) {
  if (grill_config.ClientConfig.isCustomClient &&
      grill_config.ClientConfig.appName.isNotEmpty) {
    return grill_config.ClientConfig.appName;
  }
  final org = userContext?['organization'] as Map<String, dynamic>?;
  final orgName = org?['name'] as String?;
  if (orgName != null && orgName.isNotEmpty) return orgName;
  if (config.appName.isNotEmpty) return config.appName;
  return 'GrillFlow';
}

/// Barra de status no topo do painel esquerdo (Mapa do Salão)
class GrillSalaoHeader extends ConsumerWidget {
  final double faturamentoDia;
  final int mesasOcupadas;
  final int mesasFechando;
  final int totalMesas;

  const GrillSalaoHeader({
    super.key,
    required this.faturamentoDia,
    required this.mesasOcupadas,
    required this.mesasFechando,
    required this.totalMesas,
  });

  Widget _brandIcon(BuildContext context, AppConfig config) {
    final primary = config.primaryColor;
    final secondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : const Color(0xFFFF6B35);
    final logoUrl = grill_config.ClientConfig.logoUrl;

    if (grill_config.ClientConfig.isCustomClient && logoUrl.isNotEmpty) {
      return Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary.withValues(alpha: 0.35)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Image.network(
              normalizeUrl(logoUrl),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _defaultBrandIcon(primary, secondary),
            ),
          ),
        ),
      );
    }

    return _defaultBrandIcon(primary, secondary);
  }

  Widget _defaultBrandIcon(Color primary, Color secondary) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.4),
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
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final userRole = ref.watch(currentUserProvider)?.role;
    final isGarcom = ref.watch(grillGarcomModeProvider);
    final waiterName = isGarcom ? grillWaiterDisplayName(ref) : null;
    final userContext = ref.watch(userContextProvider).valueOrNull;
    final establishmentName = _resolveEstablishmentName(config, userContext);
    final subtitle = isGarcom
        ? 'Garçom · $waiterName'
        : (config.isWhiteLabel ? 'Mapa do Salão' : 'Mapa do Salão — PDV');
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final horizontalPadding = isMobile ? 16.0 : 24.0;

    if (isGarcom && isMobile) {
      return ColoredBox(
        color: Colors.black.withValues(alpha: 0.35),
        child: SafeArea(
          bottom: false,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 16),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white10, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _brandIcon(context, config),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            establishmentName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: _kTextSec,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: grillPrimary(context).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: grillPrimary(context).withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              'MODO GARÇOM',
                              style: TextStyle(
                                color: grillPrimary(context),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _GarcomMenuButton(waiterName: waiterName ?? 'Garçom'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _QuickKpi(
                        label: 'Mesas Ativas',
                        value: '$mesasOcupadas / $totalMesas',
                        valueColor: grillSecondary(context),
                        icon: Icons.people_alt_outlined,
                        fullWidth: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickKpi(
                        label: 'Aguard. Pagamento',
                        value: mesasFechando.toString(),
                        valueColor:
                            mesasFechando > 0 ? grillPrimary(context) : Colors.green.shade400,
                        icon: Icons.receipt_long_outlined,
                        fullWidth: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.2),
      child: SafeArea(
      bottom: false,
      child: Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 16),
      decoration: const BoxDecoration(
        border: Border(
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
              if (!isGarcom)
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white70),
                  onPressed: () => grillPopOrHome(context, homeRoute: grillHomeRouteForRole(userRole)),
                  tooltip: 'Voltar ao Command Center',
                ),
              _brandIcon(context, config),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    establishmentName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: _kTextSec,
                      fontSize: 11,
                    ),
                  ),
                  if (isGarcom) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: grillPrimary(context).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: grillPrimary(context).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        'MODO GARÇOM',
                        style: TextStyle(
                          color: grillPrimary(context),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (isGarcom) ...[
                const SizedBox(width: 8),
                _GarcomMenuButton(waiterName: waiterName ?? 'Garçom'),
              ],
            ],
          ),

          // KPIs rápidos
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (!isGarcom) ...[
                  _QuickKpi(
                    label: 'Faturamento do Dia',
                    value: _currencyFormat.format(faturamentoDia),
                    valueColor: grillPrimary(context),
                    icon: Icons.trending_up,
                  ),
                  const SizedBox(width: 16),
                ],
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
                if (!isGarcom) const SizedBox(width: 16),
                if (!isGarcom) _LiveClock(),
              ],
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

class _QuickKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;
  final bool fullWidth;

  const _QuickKpi({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
    this.fullWidth = false,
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
                width: fullWidth ? double.infinity : null,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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

class _GarcomMenuButton extends ConsumerWidget {
  const _GarcomMenuButton({required this.waiterName});

  final String waiterName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Conta de $waiterName',
      icon: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: const Icon(Icons.person_outline, color: Colors.white70, size: 20),
      ),
      color: const Color(0xFF1A1D24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (value) async {
        if (value == 'profile') {
          context.push('/settings/profile');
        } else if (value == 'logout') {
          await ref.read(authStateProvider.notifier).logout();
          if (context.mounted) context.go('/login');
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            waiterName,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem(
          value: 'profile',
          child: Row(
            children: [
              Icon(Icons.person_outline, color: Colors.white70, size: 18),
              SizedBox(width: 10),
              Text('Meu perfil', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
              SizedBox(width: 10),
              Text('Sair', style: TextStyle(color: Colors.redAccent)),
            ],
          ),
        ),
      ],
    );
  }
}
