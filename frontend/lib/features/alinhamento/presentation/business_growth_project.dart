import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import '../data/business_growth.dart';
import '../data/business_commercial.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'business_cards.dart';
import 'business_growth_actions.dart';
import 'business_growth_form.dart';
import 'business_commercial.dart';
import 'business_data_dialog.dart';
import 'market_links_dialog.dart';

part 'business_growth_systems_view.dart';
part 'business_growth_proposals_view.dart';
part 'business_growth_results_view.dart';
part 'business_growth_finance_view.dart';

class BizGrowthProject extends ConsumerWidget {
  final BusinessData data;
  final BizInfra infra;
  final String period;
  const BizGrowthProject({
    super.key,
    required this.data,
    required this.infra,
    required this.period,
  });
  Future<void> unlink(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> link,
  ) async {
    if (!await confirmarBiz(
      context,
      'Desvincular este sistema da infraestrutura? O mapa permanece no banco.',
    )) {
      return;
    }
    try {
      await ref
          .read(businessRepositoryProvider)
          .growthAction('linkBusinessSystem', {
            'infrastructure_id': infra.id,
            'system_id': link['system_id'],
            'unlink': true,
          });
      ref.invalidate(businessProvider);
    } catch (error) {
      if (context.mounted) avisoBiz(context, error);
    }
  }

  Widget section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = growthJourney(data.growth, infra.id) ?? {};
    final strategy = data.strategies
        .where((s) => s.id == journey['strategy_id'])
        .firstOrNull;
    final offer = data.offers
        .where((o) => o.id == journey['offer_id'])
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: BizCard(
        color: kBizCyan,
        child: ExpansionTile(
          key: PageStorageKey('growth-project-${infra.id}'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: Text(infra.name, style: alnText(16, weight: FontWeight.w800)),
          subtitle: Text(
            '${bizJourneyStages[journey['stage']] ?? 'Diagnóstico'} · ${bizExecutionModes[journey['execution_mode']] ?? 'Em planejamento'}',
            style: alnText(12, color: kAlnTextSec),
          ),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final entry in bizJourneyStages.entries.where(
                  (e) => e.key != 'pausada',
                ))
                  BizPill(
                    entry.value,
                    journey['stage'] == entry.key ? kBizCyan : kAlnTextSec,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Gargalo: ${(journey['bottleneck'] ?? '').toString().isEmpty ? 'A definir' : journey['bottleneck']}\nMeta: ${(journey['goal'] ?? '').toString().isEmpty ? 'A definir' : journey['goal']}',
              style: alnText(13),
            ),
            Text(
              'Estratégia: ${strategy?.name ?? 'A vincular'} · Oferta modelo: ${offer?.name ?? 'A vincular'}',
              style: alnText(12, color: kAlnTextSec),
            ),
            if ((journey['delivery_plan'] ?? '').toString().isNotEmpty)
              Text(
                'Implantação: ${journey['delivery_plan']}',
                style: alnText(13, color: kAlnTextSec),
              ),
            if ((journey['delivery_evidence'] ?? '').toString().isNotEmpty)
              Text(
                'Evidência: ${journey['delivery_evidence']}',
                style: alnText(13, color: kAlnTextSec),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => editGrowthJourney(context, data, infra),
                  icon: const Icon(Icons.route_outlined),
                  label: const Text('Editar jornada'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => Dialog(
                      backgroundColor: kAlnSurfaceAlt,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Fechar'),
                                ),
                              ),
                              BizStackCard(infra: infra, data: data),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.hub_outlined),
                  label: const Text('Abrir infraestrutura'),
                ),
              ],
            ),
            systemsView(context, ref),
            OutlinedButton.icon(onPressed:()=>linkMarketsDialog(context,infra.id,infra.name),icon:const Icon(Icons.public),label:const Text('Mercados da infraestrutura')),
            OutlinedButton.icon(onPressed:()=>showDialog(context:context,builder:(_)=>BusinessDataDialog(infrastructureId:infra.id,name:infra.name)),icon:const Icon(Icons.storage_outlined),label:const Text('Dados do negócio · FitFlow')),
            proposalsView(context, ref),
            resultsView(context, ref),
            financeView(context, ref),
          ],
        ),
      ),
    );
  }
}
