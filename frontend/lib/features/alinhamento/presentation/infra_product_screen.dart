import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/infra_products.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
import 'infra_workspace_config.dart';

/// Produto criado no mapa mental da infra que ainda não tem tela própria.
class InfraProductScreen extends ConsumerWidget {
  final InfraWorkspaceConfig config;
  final String nodeId;

  const InfraProductScreen({super.key, required this.config, required this.nodeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(infraProductsProvider);
    var name = '';
    var category = '';
    for (final c in products.valueOrNull?[config.key] ?? const <InfraProductCategory>[]) {
      if (c.id == nodeId) name = c.name;
      for (final p in c.products) {
        if (p.id == nodeId) {
          name = p.name;
          category = c.name;
        }
      }
    }

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      body: Center(
        child: products.isLoading && name.isEmpty
            ? const CircularProgressIndicator()
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.construction_rounded, size: 56, color: config.accent),
                  const SizedBox(height: 16),
                  Text(
                    name.isEmpty ? 'Produto' : name,
                    textAlign: TextAlign.center,
                    style: alnText(22, weight: FontWeight.w800),
                  ),
                  if (category.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(category, style: alnText(13, color: kAlnTextSec)),
                  ],
                  const SizedBox(height: 16),
                  Chip(
                    label: const Text('Produto em desenvolvimento'),
                    side: BorderSide(color: config.accent),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: config.accent),
                    onPressed: () => context.go('${config.basePath}/mapa-mental'),
                    icon: const Icon(Icons.account_tree_rounded, size: 18),
                    label: const Text('Abrir mapa mental'),
                  ),
                ]),
              ),
      ),
    );
  }
}
