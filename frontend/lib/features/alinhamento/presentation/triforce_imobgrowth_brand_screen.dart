import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_brands.dart' show BrandCard, BrandDialog;
import 'triforce_imobgrowth_niche_common.dart';

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Marca
///
/// Diretrizes de marca (logo, tom de voz, palavras, mensagens) da infraestrutura ImobGrowth.
class TriforceImobGrowthBrandScreen extends ConsumerWidget {
  const TriforceImobGrowthBrandScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    Future<void> open([BizBrand? brand]) async {
      if (infra == null) return;
      await showDialog<void>(context: context, builder: (_) => BrandDialog(brand: brand, infrastructures: [infra]));
      ref.invalidate(businessProvider);
    }

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.palette_outlined, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Marca', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
          if (infra != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kImobAccent),
                onPressed: () => open(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova marca'),
              ),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (data) {
          if (infra == null) return const ImobWorkspaceGate();
          final brands = data.brands.where((b) => b.infrastructureId == infra.id).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Text(
                'Como o ImobGrowth se apresenta: identidade visual, logo, tom de voz, palavras que usa e evita, '
                'e a mensagem que o corretor leva consigo. Vale para o site, o comercial, o WhatsApp e o Playbook.',
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 4),
              Text('Infraestrutura: ${infra.name}', style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 16),
              if (brands.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(children: [
                    const Icon(Icons.auto_awesome_motion_rounded, color: kImobAccent, size: 42),
                    const SizedBox(height: 12),
                    Text('A marca do ImobGrowth ainda não tem diretrizes.', style: alnText(15, weight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kImobAccent),
                      onPressed: () => open(),
                      icon: const Icon(Icons.palette_outlined, size: 17),
                      label: const Text('Definir marca'),
                    ),
                  ]),
                )
              else
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900 ? 2 : 1;
                  final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
                  return Wrap(spacing: 14, runSpacing: 14, children: [
                    for (final brand in brands)
                      SizedBox(width: width, child: BrandCard(brand: brand, infrastructures: [infra])),
                  ]);
                }),
            ],
          );
        },
      ),
    );
  }
}
