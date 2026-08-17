import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/visibility_provider.dart';

class AdminPreferencesPage extends ConsumerWidget {
  const AdminPreferencesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hideValues = ref.watch(hideValuesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF09090B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF09090B),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Preferências',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          const Text(
            'PRIVACIDADE',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
            child: SwitchListTile(
              title: const Text(
                'Ocultar valores financeiros',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'Esconde os saldos e valores na tela inicial e no financeiro.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
              value: hideValues,
              onChanged: (value) {
                ref.read(visibilityProvider.notifier).toggleVisibility();
              },
              activeThumbColor: const Color(0xFF00F0FF),
              secondary: Icon(
                hideValues ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: const Color(0xFF00F0FF),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
