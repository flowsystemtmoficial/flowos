import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/providers/settings_provider.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/core/theme/flow_background.dart';
import '../../../core/auth/auth_service.dart';
import '../../grillflow/core/grill_access.dart';
import '../../grillflow/core/grill_receipt_formatters.dart';
import '../../grillflow/presentation/providers/grill_pdv_config_provider.dart';
import '../../grillflow/presentation/widgets/grill_receipt_preview_dialog.dart';

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final settingsAsync = ref.watch(settingsProvider);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Preferências",
          icon: Icons.tune,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildSectionTitle("GERAL"),
            _buildSettingsCard(
              context: context,
              icon: Icons.notifications,
              title: "Notificações",
              description: "Receba alertas sobre agendamentos, atualizações e comunicados importantes.",
              primaryColor: primaryColor,
              trailing: Switch(
                value: true,
                onChanged: (val) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Notificações $val')));
                },
                activeThumbColor: primaryColor,
              ),
            ),
            
            if (appConfig.flavor == Flavor.grillflow) ...[
              const SizedBox(height: 24),
              _buildSectionTitle("RESTAURANTE / BAR"),
              _buildSettingsCard(
                context: context,
                icon: Icons.receipt_long,
                title: "Taxa de Serviço",
                description: "Vale para toda a casa. Só o dono pode mudar.",
                primaryColor: primaryColor,
                trailing: _ServiceFeeSwitch(color: primaryColor),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle("CUPOM"),
              _buildSettingsCard(
                context: context,
                icon: Icons.receipt,
                title: "Prévia — Fechamento de mesa",
                description: "Veja como o cupom de consumo sai hoje ao finalizar a mesa (formato impressora).",
                primaryColor: primaryColor,
                onTap: () {
                  final store = appConfig.appName.trim().isEmpty ? 'GrillFlow' : appConfig.appName;
                  showGrillReceiptPreview(
                    context,
                    title: 'Fechamento de mesa',
                    lines: GrillReceiptFormatters.sampleConsumption(storeName: store),
                  );
                },
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                context: context,
                icon: Icons.soup_kitchen_outlined,
                title: "Prévia — Cozinha",
                description: "Veja como o ticket de cozinha sai hoje ao lançar itens na mesa.",
                primaryColor: primaryColor,
                onTap: () {
                  showGrillReceiptPreview(
                    context,
                    title: 'Ticket de cozinha',
                    lines: GrillReceiptFormatters.sampleKitchen(),
                  );
                },
              ),
            ],

            if (appConfig.flavor == Flavor.tracker) ...[
              const SizedBox(height: 24),
              _buildSectionTitle("RASTREAMENTO"),
              _buildSettingsCard(
                context: context,
                icon: Icons.power_settings_new_rounded,
                title: "Notificação de Ignição",
                description: "Receba alertas no aplicativo sempre que a moto for ligada ou desligada.",
                primaryColor: primaryColor,
                trailing: settingsAsync.when(
                  data: (settings) => Switch(
                    value: settings.enableIgnitionNotifications,
                    onChanged: (val) {
                      ref.read(settingsProvider.notifier).setIgnitionNotificationsEnabled(val);
                    },
                    activeThumbColor: primaryColor,
                  ),
                  loading: () => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  error: (_, _) => const Icon(Icons.error, color: Colors.red),
                ),
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                context: context,
                icon: Icons.map_rounded,
                title: "Abrir Mapa no Login",
                description: "Ir direto para a tela de mapas ao abrir o aplicativo ou realizar o login.",
                primaryColor: primaryColor,
                trailing: settingsAsync.when(
                  data: (settings) => Switch(
                    value: settings.openMapOnLogin,
                    onChanged: (val) {
                      ref.read(settingsProvider.notifier).setOpenMapOnLoginEnabled(val);
                    },
                    activeThumbColor: primaryColor,
                  ),
                  loading: () => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  error: (_, _) => const Icon(Icons.error, color: Colors.red),
                ),
              ),
              const SizedBox(height: 12),
              _buildSettingsCard(
                context: context,
                icon: Icons.assignment_rounded,
                title: "Contrato de Rastreamento",
                description: "Consulte os termos de adesão e as informações da sua assinatura digital.",
                primaryColor: primaryColor,
                onTap: () {
                  context.push('/contract-agreement?view=true');
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          color: Colors.grey[500],
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSettingsCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required Color primaryColor,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final cardContent = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF09090B),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: primaryColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 16),
            trailing,
          ] else if (onTap != null) ...[
            const SizedBox(width: 16),
            Icon(Icons.chevron_right, color: Colors.grey[600]),
          ],
        ],
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: cardContent,
        ),
      );
    }
    return cardContent;
  }
}

/// Taxa de serviço da casa, gravada no servidor.
class _ServiceFeeSwitch extends ConsumerWidget {
  const _ServiceFeeSwitch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(grillPdvConfigNotifierProvider).valueOrNull;
    if (config == null) {
      return const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2));
    }
    final isOwner = isGrillAdminRole(ref.watch(currentUserProvider)?.role);
    return Switch(
      value: config.serviceFeeEnabled,
      activeThumbColor: color,
      onChanged: !isOwner
          ? null
          : (val) async {
              try {
                // O percentual vai junto: sem ele o servidor volta para 10%.
                await ref.read(grillPdvConfigNotifierProvider.notifier).updateConfig(
                      serviceFeePercent: config.serviceFeePercent,
                      serviceFeeEnabled: val,
                    );
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e')));
                }
              }
            },
    );
  }
}
