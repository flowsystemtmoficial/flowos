part of 'business_growth_project.dart';

extension _GrowthproposalsView on BizGrowthProject {
  Widget proposalsView(BuildContext context, WidgetRef ref) {
    final proposals = growthRows(data.growth, 'proposals', infra.id);
    return section('Propostas e contratação', [
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonal(
          onPressed: () => createGrowthProposal(context, infra),
          child: const Text('Criar proposta negociada'),
        ),
      ),
      if (proposals.isEmpty)
        Text(
          'Nenhuma proposta registrada. A oferta modelo e os preços da infraestrutura permanecem como referência.',
          style: alnText(12, color: kAlnTextSec),
        ),
      for (final proposal in proposals)
        ExpansionTile(
          key: PageStorageKey('growth-proposal-${proposal['id']}'),
          tilePadding: EdgeInsets.zero,
          title: Text(
            'v${proposal['revision']} · ${proposal['title']}',
            style: alnText(13),
          ),
          subtitle: Text(
            proposal['status'] == 'aceita'
                ? 'Aceite registrado · ${proposal['accepted_at']}'
                : 'Proposta registrada',
            style: alnText(12, color: kAlnTextSec),
          ),
          children: [
            BizCommercialSection(
              value: BizCommercial.fromJson(proposal['terms'] as Map?),
            ),
            if (proposal['status'] == 'aceita')
              Text(
                'Aceite: ${proposal['acceptance_evidence']}',
                style: alnText(12, color: kAlnTextSec),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (proposal['status'] != 'aceita')
                  TextButton(
                    onPressed: () => acceptGrowthProposal(context, proposal),
                    child: const Text('Registrar aceite'),
                  ),
                TextButton(
                  onPressed: () => createGrowthProposal(
                    context,
                    infra,
                    template: Map<String, dynamic>.from(
                      proposal['terms'] as Map,
                    ),
                  ),
                  child: const Text('Criar revisão'),
                ),
              ],
            ),
          ],
        ),
    ]);
  }
}
