import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _businessNameController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _businessNameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    super.dispose();
  }

  String _generateSlug(String name) {
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .replaceAll(RegExp(r'\s+'), '-');
  }

  Future<void> _createWorkspace() async {
    final businessName = _businessNameController.text.trim();
    if (businessName.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final slug = _generateSlug(businessName);
      
      // Chamada REAl para o Banco de Dados Convex via HTTP REST
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:createOrganization', <String, dynamic>{
        'name': businessName,
        'slug': slug,
      });
      
      // Assim que criado, atualizamos a máquina de estados local.
      // O GoRouter escuta isso e jogará o usuário para a Dashboard.
      ref.read(hasWorkspaceProvider.notifier).state = true;

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro de conexão ao criar workspace: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final isButtonEnabled = _businessNameController.text.trim().isNotEmpty && !_isLoading;

    IconData getHeaderIcon() {
      switch (config.flavor) {
        case Flavor.barber:
          return Icons.content_cut_rounded;
        case Flavor.grillflow:
          return Icons.restaurant_rounded;
        case Flavor.tracker:
          return Icons.local_shipping_rounded;
        case Flavor.flowos:
          return Icons.admin_panel_settings;
        case Flavor.fitflow:
          return Icons.fitness_center_rounded;
      }
    }

    String getHintText() {
      switch (config.flavor) {
        case Flavor.barber:
          return 'Ex: Barbearia do João';
        case Flavor.grillflow:
          return 'Ex: Restaurante Bom Gosto';
        case Flavor.tracker:
          return 'Ex: Transportadora Rápida';
        case Flavor.flowos:
          return 'Ex: Nome da sua Empresa';
        case Flavor.fitflow:
          return 'Ex: Academia FitFlow';
      }
    }

    String getBusinessLabel() {
      switch (config.flavor) {
        case Flavor.barber:
          return 'sua barbearia';
        case Flavor.grillflow:
          return 'seu restaurante';
        case Flavor.tracker:
          return 'sua frota';
        case Flavor.flowos:
          return 'sua empresa';
        case Flavor.fitflow:
          return 'sua academia';
      }
    }

    return Scaffold(
      backgroundColor: FlowTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                getHeaderIcon(),
                size: 80,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(height: 32),
              
              Text(
                'Bem-vindo ao ${config.appName}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(height: 12),
              
              Text(
                'Identificamos que você ainda não possui um ambiente (Workspace) configurado. Como devemos chamar ${getBusinessLabel()}?',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 48),
              
              // Formulário de Criação (Apenas 1 campo obrigatório)
              Container(
                decoration: BoxDecoration(
                  color: FlowTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: TextField(
                  controller: _businessNameController,
                  autofocus: true,
                  style: const TextStyle(
                    color: FlowTheme.textPrimary, 
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                  cursorColor: Theme.of(context).primaryColor,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: getHintText(),
                    hintStyle: TextStyle(
                      color: FlowTheme.textSecondary.withValues(alpha: 0.5),
                      fontWeight: FontWeight.normal,
                    ),
                    border: InputBorder.none,
                    icon: Icon(Icons.storefront_rounded, color: Theme.of(context).primaryColor),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              
              ElevatedButton.icon(
                onPressed: isButtonEnabled ? _createWorkspace : null,
                icon: _isLoading 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: FlowTheme.background, strokeWidth: 2))
                    : const Icon(Icons.rocket_launch_rounded),
                label: Text(_isLoading ? 'Configurando Nuvem...' : 'Criar Workspace'),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => ref.read(authStateProvider.notifier).logout(),
                icon: const Icon(Icons.logout, color: FlowTheme.textSecondary),
                label: const Text(
                  'Sair da conta',
                  style: TextStyle(color: FlowTheme.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
