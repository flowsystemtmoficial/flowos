import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../widgets/common.dart';
import 'vehicle_form_screen.dart';

/// Primeiro acesso do administrador: boas-vindas e primeiro veículo.
class AutoflowOnboardingScreen extends ConsumerStatefulWidget {
  const AutoflowOnboardingScreen({super.key});

  @override
  ConsumerState<AutoflowOnboardingScreen> createState() => _AutoflowOnboardingScreenState();
}

class _AutoflowOnboardingScreenState extends ConsumerState<AutoflowOnboardingScreen> {
  bool _welcome = true;

  Future<void> _finish() async {
    final ok = await guard(context, () => ref.read(autoflowApiProvider).run('autoflow:completeOnboarding'));
    if (ok && mounted) context.go('/autoflow/inicio');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_welcome ? 'Boas-vindas' : 'Primeiro veículo'),
        actions: [TextButton(onPressed: _finish, child: const Text('Pular'))],
      ),
      body: _welcome
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.directions_car, size: 64),
                    const SizedBox(height: 16),
                    Text('Bem-vindo ao AutoFlow', style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                      'Aqui você faz o cadastro de veículos, lança custos e acompanha o lucro. '
                      'Vamos começar pelo primeiro veículo.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(onPressed: () => setState(() => _welcome = false), child: const Text('Começar')),
                  ],
                ),
              ),
            )
          : VehicleForm(onSaved: _finish),
    );
  }
}
