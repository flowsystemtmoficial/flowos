import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../core/grill_access.dart';
import '../core/grill_switch_operator.dart';
import '../data/models/mesa_model.dart';
import 'grill_cashier_dashboard.dart';
import 'grill_theme.dart';
import 'providers/grill_pdv_provider.dart';
import 'widgets/grill_offline_banner.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_comanda_panel.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillMesaDetailsScreen extends ConsumerWidget {
  final int mesaId;

  const GrillMesaDetailsScreen({super.key, required this.mesaId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pdvAsync = ref.watch(grillPdvProvider);
    final garcomMode = ref.watch(grillGarcomModeProvider);
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final secondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : kGrillAmbarFallback;

    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.dark(
          primary: primary,
          secondary: secondary,
          surface: kGrillSurface,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.black,
          systemNavigationBarDividerColor: Colors.black,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarIconBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        ),
        child: GrillPageScaffold(
          appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withValues(alpha: 0.22),
                  Colors.transparent,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          title: pdvAsync.maybeWhen(
            data: (pdvState) {
              final mesa = pdvState.mesas.where((m) => m.id == mesaId).firstOrNull;
              final label = mesa != null ? 'Mesa ${mesa.numero}' : 'Mesa';
              return FlowAppBarTitle(
                title: label,
                icon: Icons.table_restaurant,
                gradientColors: [primary, secondary],
              );
            },
            orElse: () => FlowAppBarTitle(
              title: 'Mesa',
              icon: Icons.table_restaurant,
              gradientColors: [primary, secondary],
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: garcomMode
              ? [
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Colors.white70),
                    color: const Color(0xFF1A1D24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onSelected: (value) async {
                      if (value == 'profile') {
                        context.push('/settings/profile');
                      } else if (value == 'logout') {
                        await switchGrillOperator(ref);
                        if (context.mounted) context.go('/login');
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'profile',
                        child: Row(
                          children: [
                            Icon(Icons.person_outline, color: Colors.white70, size: 18),
                            SizedBox(width: 10),
                            Text('Meu perfil', style: TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'logout',
                        child: Row(
                          children: [
                            Icon(Icons.switch_account_outlined, color: Colors.white70, size: 18),
                            SizedBox(width: 10),
                            Text('Trocar garçom', style: TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ]
              : null,
        ),
        body: pdvAsync.when(
          loading: () => Center(child: CircularProgressIndicator(color: primary)),
          error: (err, stack) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.white70))),
          data: (pdvState) {
            final mesa = pdvState.mesas.where((m) => m.id == mesaId).firstOrNull;

            if (mesa == null) {
              return const Center(child: Text('Mesa não encontrada', style: TextStyle(color: Colors.white70)));
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const GrillOfflineBanner(compact: true),
                if (garcomMode && !caixaAberto)
                  const GrillCaixaClosedBanner(prominent: true, showOpenAction: false),
                Expanded(
                  child: GrillComandaPanel(
                    mesa: mesa,
                    fullWidth: true,
                    onFinalizar: garcomMode || mesa.status == StatusMesa.livre
                        ? null
                        : () => showPaymentDialog(context, ref, mesa),
                  ),
                ),
              ],
            );
          },
        ),
        ),
      ),
    );
  }
}
