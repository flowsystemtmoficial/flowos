import 'package:flutter/material.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'company_editor.dart';
import 'company_examples.dart';

class CompanyValueFlow extends StatelessWidget {
  final String infrastructureId;
  final CompanyRow data;
  final bool gymExamples;
  const CompanyValueFlow({
    super.key,
    required this.infrastructureId,
    required this.data,
    required this.gymExamples,
  });
  @override
  Widget build(BuildContext context) {
    final map = companyRow(data['map']), flow = companyRow(map['value_flow']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Do mercado ao crescimento sustentável',
          style: alnText(20, weight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          'Mercado → Marketing → Vendas → Produto / serviço → Cliente → Crescimento',
          style: alnText(13, color: kBizCyan),
        ),
        const SizedBox(height: 8),
        Text(
          'Mapeie como uma etapa entrega para a próxima. Os processos do back office sustentam todo o fluxo.',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 18),
        for (final stage in companyRows(data['value_stages']))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BizCard(
              color: kBizCyan,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${stage['name']} · ${stage['purpose']}',
                          style: alnText(15, weight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Mapear etapa',
                        onPressed: () => editCompanyMap(
                          context,
                          infrastructureId,
                          'stage',
                          map,
                          stageId: '${stage['id']}',
                          title: '${stage['name']}',
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                    ],
                  ),
                  if (gymExamples)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Exemplo para academia: ${companyGymStages[stage['id']] ?? ''}',
                        style: alnText(12, color: kBizCyan),
                      ),
                    ),
                  if (companyRow(
                    flow[stage['id']],
                  ).values.every((value) => '$value'.isEmpty))
                    Text(
                      'Etapa ainda não mapeada.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  for (final entry in companyStageLabels.entries.where(
                    (entry) =>
                        '${companyRow(flow[stage['id']])[entry.key] ?? ''}'
                            .isNotEmpty,
                  ))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(
                        '${entry.value}\n${companyRow(flow[stage['id']])[entry.key]}',
                        style: alnText(12),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
