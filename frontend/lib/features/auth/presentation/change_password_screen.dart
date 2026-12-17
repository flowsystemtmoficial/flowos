import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/barberflow/core/config/client_config.dart' as barber_config;
import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_logo.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../fitflow/core/config/client_config.dart' as fitflow_config;
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _resolveAppName(AppConfig config) {
    if (config.flavor == Flavor.fitflow && fitflow_config.ClientConfig.appName.isNotEmpty) {
      return fitflow_config.ClientConfig.appName;
    }
    if (config.flavor == Flavor.grillflow && grill_config.ClientConfig.isCustomClient) {
      return grill_config.ClientConfig.appName;
    }
    if (config.flavor == Flavor.barber && barber_config.ClientConfig.isCustomClient) {
      return barber_config.ClientConfig.appName;
    }
    if (config.flavor == Flavor.tracker) return 'Sentinela GPS';
    if (config.flavor == Flavor.grillflow) return 'GrillFlow';
    if (config.flavor == Flavor.flowos) return 'FGA OS';
    return config.appName;
  }

  Color _onPrimaryColor(AppConfig config) {
    if (config.flavor == Flavor.grillflow) return Colors.white;
    return config.primaryColor.computeLuminance() > 0.55 ? Colors.black : Colors.white;
  }

  Widget _buildLogo(AppConfig config, {double size = 80}) {
    final logoUrl = config.flavor == Flavor.fitflow
        ? fitflow_config.ClientConfig.logoUrl
        : (config.flavor == Flavor.grillflow
            ? grill_config.ClientConfig.logoUrl
            : (config.flavor == Flavor.barber ? barber_config.ClientConfig.logoUrl : ''));
    if (logoUrl.isNotEmpty) {
      return Image.network(
        logoUrl,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => FlowLogo(size: size, forceEcosystem: true),
      );
    }
    return FlowLogo(size: size, forceEcosystem: true);
  }

  InputDecoration _inputDecoration(String label, Color primaryColor) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      filled: true,
      fillColor: Colors.black.withValues(alpha: 0.3),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primaryColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Future<void> _changePassword(Color primaryColor) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      await convex.action('adminAuth:changeEmployeePassword', {
        'newPassword': _newPasswordController.text,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Senha alterada com sucesso!'),
          backgroundColor: primaryColor.withValues(alpha: 0.9),
        ),
      );

      await ref.read(authStateProvider.notifier).completePasswordChange();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao alterar senha: ${e.toString().replaceAll('Exception:', '').trim()}',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildSecurityIcon(Color primaryColor) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primaryColor.withValues(alpha: 0.35),
            primaryColor.withValues(alpha: 0.12),
          ],
        ),
        border: Border.all(color: primaryColor.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(Icons.lock_reset_rounded, color: primaryColor, size: 34),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final primaryColor = config.primaryColor;
    final onPrimary = _onPrimaryColor(config);
    final appName = _resolveAppName(config);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLogo(config, size: config.flavor == Flavor.flowos ? 72 : 48),
                    const SizedBox(height: 20),
                    Text(
                      appName.toUpperCase(),
                      style: TextStyle(
                        color: primaryColor.withValues(alpha: 0.95),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    GlassContainer(
                      borderRadius: BorderRadius.circular(24),
                      blurSigma: 16,
                      mobileWebBgColor: const Color(0xFF0E0F14),
                      nativeBgColor: const Color(0xFF0E0F14).withValues(alpha: 0.72),
                      padding: const EdgeInsets.all(28),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.18)),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.12),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                      ],
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(child: _buildSecurityIcon(primaryColor)),
                            const SizedBox(height: 20),
                            const Text(
                              'Primeiro Acesso',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Por segurança, defina uma nova senha antes de continuar no $appName.',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white60,
                                height: 1.45,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: primaryColor.withValues(alpha: 0.2)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.shield_outlined, color: primaryColor, size: 18),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Use no mínimo 8 caracteres.',
                                      style: TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            TextFormField(
                              controller: _newPasswordController,
                              obscureText: _obscureNew,
                              style: const TextStyle(color: Colors.white),
                              decoration: _inputDecoration('Nova senha', primaryColor).copyWith(
                                prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureNew ? Icons.visibility_off : Icons.visibility,
                                    color: Colors.white54,
                                  ),
                                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.length < 8) {
                                  return 'A senha deve ter no mínimo 8 caracteres';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirm,
                              style: const TextStyle(color: Colors.white),
                              decoration: _inputDecoration('Confirmar nova senha', primaryColor).copyWith(
                                prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirm ? Icons.visibility_off : Icons.visibility,
                                    color: Colors.white54,
                                  ),
                                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                ),
                              ),
                              validator: (value) {
                                if (value != _newPasswordController.text) {
                                  return 'As senhas não coincidem';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 28),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: primaryColor.withValues(alpha: 0.35),
                                    blurRadius: 20,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : () => _changePassword(primaryColor),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: onPrimary,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isLoading
                                    ? SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          color: onPrimary,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            'Definir Nova Senha',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Icon(Icons.arrow_forward_rounded, size: 20),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : () => ref.read(authStateProvider.notifier).logout(),
                              child: const Text(
                                'Sair e usar outra conta',
                                style: TextStyle(color: Colors.white54),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
