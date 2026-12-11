import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_cards.dart' show BizOfferCard;
import 'business_forms.dart' show BizInfraDialog;
import 'business_infra_blueprint.dart' show BizUniqueMechanism;
import 'triforce_imobgrowth_niche_common.dart';

const _kMechColor = Color(0xFFA78BFA);
const _kOfferColor = Color(0xFF34D399);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Mecanismo / Oferta
///
/// Mecanismo Único da infraestrutura "Imob…" e as ofertas vinculadas a ela
/// (editadas no mesmo editor de oferta de Negócio).
class TriforceImobGrowthOfferScreen extends ConsumerWidget {
  const TriforceImobGrowthOfferScreen({super.key});

  Future<void> _newOffer(BuildContext context, WidgetRef ref, BizInfra infra) async {
    await context.push(
      '/alinhamento/business/oferta/editar',
      extra: BizOffer.fromJson({'id': '', 'infrastructure_id': infra.id}),
    );
    ref.invalidate(businessProvider);
  }

  Future<void> _editMechanism(BuildContext context, WidgetRef ref, BizInfra infra, BusinessData data) async {
    await showDialog<void>(context: context, builder: (_) => BizInfraDialog(infra: infra, modules: data.modules));
    ref.invalidate(businessProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.diamond_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Mecanismo / Oferta', style: alnText(18, weight: FontWeight.w800))),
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
                onPressed: () => _newOffer(context, ref, infra),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova oferta'),
              ),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar: $e', style: alnText(13, color: Colors.redAccent))),
        data: (data) {
          if (infra == null) return const ImobWorkspaceGate();

          final offers = data.offers.where((o) => o.infrastructureId == infra.id).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Text(
                'O Mecanismo Único é o "como" proprietário da infraestrutura; a oferta empacota a promessa, '
                'o valor, a monetização e os planos para vender.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              _MechanismCard(
                infra: infra,
                onEdit: () => _editMechanism(context, ref, infra, data),
              ),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: Text('OFERTAS (${offers.length})',
                      style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
                ),
                TextButton.icon(
                  onPressed: () => _newOffer(context, ref, infra),
                  icon: const Icon(Icons.add_rounded, size: 16, color: _kOfferColor),
                  label: Text('Nova oferta', style: alnText(12, weight: FontWeight.w700, color: _kOfferColor)),
                ),
              ]),
              const SizedBox(height: 8),
              if (offers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Text(
                    'Nenhuma oferta vinculada à infraestrutura "${infra.name}" ainda. '
                    'Crie a primeira: promessa central, equação de valor, monetização, ROI, metas e planos.',
                    textAlign: TextAlign.center,
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                )
              else
                LayoutBuilder(builder: (context, c) {
                  final columns = c.maxWidth >= 900 ? 2 : 1;
                  final width = (c.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final o in offers) SizedBox(width: width, child: BizOfferCard(offer: o)),
                  ]);
                }),
            ],
          );
        },
      ),
    );
  }
}

class _MechanismCard extends StatelessWidget {
  final BizInfra infra;
  final VoidCallback onEdit;
  const _MechanismCard({required this.infra, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final m = BizUniqueMechanism.fromJson(infra.uniqueMechanismData);
    final name = [m.chosenName, m.chosenSuffix].where((s) => s.trim().isNotEmpty).join(' ').trim();
    final hasOneLiner = m.oneLinerWhat.isNotEmpty || m.oneLinerInput.isNotEmpty || m.oneLinerOutput.isNotEmpty;
    final mechName = m.oneLinerMechanism.isNotEmpty ? m.oneLinerMechanism : (name.isEmpty ? '[mecanismo]' : name);
    String part(String v, String placeholder) => v.trim().isEmpty ? placeholder : v.trim();
    final sentence = 'O $mechName utiliza ${part(m.oneLinerWhat, '[o quê]')} para transformar '
        '${part(m.oneLinerInput, '[input]')} em ${part(m.oneLinerOutput, '[resultado]')}, '
        'sem depender de ${part(m.oneLinerOldWay, '[método antigo]')}.';
    final why = [
      ('O que existe de novo nessa abordagem?', m.whyDifferentNewApproach),
      ('Por que é difícil de comparar?', m.whyDifferentHardToCompare),
      ('Por que não é só automação?', m.whyDifferentNotJustAutomation),
    ].where((e) => e.$2.trim().isNotEmpty).toList();
    final empty = name.isEmpty && !hasOneLiner && why.isEmpty;

    return ImobSection(
      title: 'Mecanismo Único',
      subtitle: 'Infraestrutura: ${infra.name}',
      icon: Icons.auto_awesome_rounded,
      color: _kMechColor,
      onEdit: onEdit,
      child: empty
          ? const ImobEmptyHint(
              'Mecanismo ainda não definido. Em "Editar", use a etapa Mecanismo Único da infraestrutura '
              '(nome comercial com sufixo ENGINE/PROTOCOL/OS…, a frase de uma linha e por que é diferente).',
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (name.isNotEmpty) Text(name, style: alnText(20, weight: FontWeight.w800, color: _kMechColor)),
              if (hasOneLiner) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kMechColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kMechColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(sentence, style: alnText(13.5, weight: FontWeight.w700)),
                ),
              ],
              if (why.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final w in why) ImobQa(w.$1, w.$2),
              ],
            ]),
    );
  }
}
