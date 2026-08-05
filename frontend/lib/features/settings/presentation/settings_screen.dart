import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/auth/auth_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/flow_header.dart';
import '../../../../core/widgets/admin_avatar_button.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final settingsAsync = ref.watch(settingsProvider);
    final profileDataAsync = ref.watch(profileDataProvider);

    final isTracker = appConfig.flavor == Flavor.tracker;

    final profileData = profileDataAsync.value ?? {
      'name': appConfig.isGrill ? "Admin Grill" : (isTracker ? "Usuário Guardian" : "Admin Barber"),
      'email': appConfig.isGrill ? "admin@grillflow.com" : (isTracker ? "cliente@guardiantracker.com" : "admin@barberflow.com"),
      'imagePath': null,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: "Configurações",
        icon: Icons.settings,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Cabeçalho de Perfil
            Center(
              child: GestureDetector(
                onTap: () => context.push('/settings/profile'),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: primaryColor.withOpacity(0.2),
                        image: profileData['imagePath'] != null && (kIsWeb || File(profileData['imagePath']!).existsSync())
                            ? DecorationImage(
                                image: kIsWeb
                                    ? NetworkImage(profileData['imagePath']!) as ImageProvider
                                    : FileImage(File(profileData['imagePath']!)),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: profileData['imagePath'] == null || (!kIsWeb && !File(profileData['imagePath']!).existsSync())
                          ? Icon(Icons.person, size: 40, color: primaryColor)
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      profileData['name'] ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profileData['email'] ?? '',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: primaryColor.withOpacity(0.3)),
                      ),
                      child: Text(
                        "Editar Perfil",
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Seção: Negócio / Dispositivos
            _buildSectionTitle(isTracker ? "MONITORAMENTO" : "NEGÓCIO"),
            _buildSettingsBlock([
              _buildSettingsTile(
                icon: isTracker ? Icons.directions_car : Icons.store,
                title: isTracker ? "Meus Veículos" : (appConfig.flavor == Flavor.grillflow ? "Dados do Restaurante" : "Dados da Barbearia"),
                onTap: () {
                  if (isTracker) {
                    context.push('/map');
                  } else {
                    _showSnack(context, 'Editar perfil do negócio');
                  }
                },
              ),
              if (!isTracker) ...[
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.schedule,
                  title: "Horário de Funcionamento",
                  onTap: () {
                    context.push('/settings/business_hours');
                  },
                ),
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.groups,
                  title: "Equipe",
                  onTap: () => context.push('/members'),
                ),
              ],
              if (isTracker) ...[
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.settings_remote,
                  title: "Configurar Comandos",
                  onTap: () => context.push('/commands'),
                ),
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.history,
                  title: "Alertas e Histórico",
                  onTap: () => context.push('/history'),
                ),
              ],
              if (appConfig.flavor == Flavor.grillflow) ...[
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.table_restaurant,
                  title: "Quantidade de Mesas",
                  trailing: settingsAsync.when(
                    data: (settings) => Text(
                      "${settings.tableCount}",
                      style: const TextStyle(color: Colors.grey),
                    ),
                    loading: () => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (_, __) => const Icon(Icons.error, color: Colors.red),
                  ),
                  onTap: () {
                    if (settingsAsync.value != null) {
                      _showTableCountDialog(context, ref, settingsAsync.value!.tableCount, primaryColor);
                    }
                  },
                ),
                _buildDivider(),
                _buildSettingsTile(
                  icon: Icons.receipt_long,
                  title: "Taxa de Serviço (10%)",
                  trailing: settingsAsync.when(
                    data: (settings) => Switch(
                      value: settings.enableServiceFee,
                      onChanged: (val) {
                        ref.read(settingsProvider.notifier).setServiceFeeEnabled(val);
                      },
                      activeColor: primaryColor,
                    ),
                    loading: () => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (_, __) => const Icon(Icons.error, color: Colors.red),
                  ),
                  onTap: () {},
                ),
              ],
            ]),

            const SizedBox(height: 24),

            // Seção: App & Preferências
            _buildSectionTitle("PREFERÊNCIAS"),
            _buildSettingsBlock([
              _buildSettingsTile(
                icon: Icons.notifications,
                title: "Notificações",
                trailing: Switch(
                  value: true,
                  onChanged: (val) {
                    _showSnack(context, 'Notificações $val');
                  },
                  activeColor: primaryColor,
                ),
                onTap: () {},
              ),
              _buildDivider(),
              _buildSettingsTile(
                icon: Icons.dark_mode,
                title: "Modo Escuro",
                trailing: const Text(
                  "Sempre ativo",
                  style: TextStyle(color: Colors.grey),
                ),
                onTap: () {},
              ),
            ]),

            const SizedBox(height: 24),

            // Seção: Suporte e Assinatura
            _buildSectionTitle("CONTA & ASSINATURA"),
            _buildSettingsBlock([
              _buildSettingsTile(
                icon: Icons.star,
                title: "Plano Atual",
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    "PRO",
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                onTap: () {
                  if (isTracker) {
                    context.push('/billing');
                  } else {
                    _showSnack(context, 'Gerenciar assinatura');
                  }
                },
              ),
              _buildDivider(),
              _buildSettingsTile(
                icon: Icons.help_outline,
                title: "Suporte",
                onTap: () {
                  _showSnack(context, 'Abrir chat de suporte');
                },
              ),
            ]),

            const SizedBox(height: 40),

            // Botão de Sair (Logout)
            ElevatedButton(
              onPressed: () {
                ref.read(authStateProvider.notifier).logout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.withOpacity(0.1),
                foregroundColor: Colors.redAccent,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Colors.redAccent),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout),
                  SizedBox(width: 8),
                  Text(
                    "Sair da Conta",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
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

  Widget _buildSettingsBlock(List<Widget> children) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withOpacity(0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        leading: Icon(icon, color: Colors.white),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
          ),
        ),
        trailing: trailing ?? const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 56),
      child: Divider(
        color: Colors.white.withOpacity(0.05),
        height: 1,
      ),
    );
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showTableCountDialog(BuildContext context, WidgetRef ref, int currentCount, Color primaryColor) {
    final TextEditingController controller = TextEditingController(text: currentCount.toString());

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          title: const Text('Quantidade de Mesas', style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Total de mesas',
              labelStyle: TextStyle(color: Colors.grey),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
              onPressed: () {
                final int? count = int.tryParse(controller.text);
                if (count != null && count > 0) {
                  ref.read(settingsProvider.notifier).setTableCount(count);
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('Salvar', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
