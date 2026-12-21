import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../widgets/autoflow_scaffold.dart';
import '../widgets/common.dart';

/// Resumo: saudação, contadores e atalhos.
class AutoflowHomeScreen extends ConsumerWidget {
  const AutoflowHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(autoflowProfileProvider);
    final profile = profileAsync.valueOrNull;
    final summary = ref.watch(autoflowSummaryProvider);
    final isAdmin = ref.watch(isAutoflowAdminProvider);
    final userName = (profile?['user'] as Map?)?['name'] as String?;
    final agency = profile?['agency'] as Map?;
    final banner = agency?['bannerImageUrl'] as String?;
    final firstName = userName?.split(' ').first;

    // Primeiro acesso do administrador.
    if (!profileAsync.isLoading && profile?['showOnboarding'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/autoflow/boas-vindas');
      });
    }

    return AutoflowScaffold(
      title: 'Resumo',
      section: AutoflowSection.home,
      body: RefreshIndicator(
        onRefresh: () async => ref.read(autoflowApiProvider).refresh(),
        child: PageList(
          children: [
            Container(
              height: 140,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              alignment: Alignment.bottomLeft,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Theme.of(context).colorScheme.primaryContainer,
                image: banner == null
                    ? null
                    : DecorationImage(
                        image: NetworkImage(banner),
                        fit: BoxFit.cover,
                        colorFilter: const ColorFilter.mode(Colors.black45, BlendMode.darken),
                      ),
              ),
              child: DefaultTextStyle(
                style: TextStyle(
                  color: banner == null ? Theme.of(context).colorScheme.onPrimaryContainer : Colors.white,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstName == null ? 'Olá!' : 'Olá, $firstName!',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    Text(agency?['name'] as String? ?? ''),
                  ],
                ),
              ),
            ),
            AsyncView(
              summary,
              builder: (data) => StatGrid([
                (label: 'Veículos', value: '${data['total']}', hint: null),
                (label: 'Em estoque', value: '${data['stock']}', hint: null),
                (label: 'Vendidos', value: '${data['sold']}', hint: null),
                (label: 'Clientes', value: '${data['clients']}', hint: null),
              ]),
            ),
            const SizedBox(height: 12),
            if (isAdmin)
              for (final shortcut in const [
                (AutoflowSection.vehicles, 'Estoque, custos e vendas'),
                (AutoflowSection.clients, 'Cadastro e contratos'),
                (AutoflowSection.finance, 'Lucro, parcelas e fluxo de caixa'),
              ])
                Card(
                  child: ListTile(
                    leading: Icon(shortcut.$1.icon),
                    title: Text(shortcut.$1.label),
                    subtitle: Text(shortcut.$2),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(shortcut.$1.path),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
