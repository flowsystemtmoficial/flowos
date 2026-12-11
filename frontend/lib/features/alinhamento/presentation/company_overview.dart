import 'package:flutter/material.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'company_editor.dart';

class CompanyOverview extends StatelessWidget {
  final String infrastructureId;
  final CompanyRow data;
  const CompanyOverview({
    super.key,
    required this.infrastructureId,
    required this.data,
  });
  @override
  Widget build(BuildContext context) {
    final map = companyRow(data['map']),
        profile = companyRow(map['profile']),
        summary = companyRow(data['summary']);
    final problems =
        companyRows(data['processes'])
            .where(
              (row) =>
                  row['applicability'] == 'aplica' &&
                  '${companyRow(row['details'])['bottleneck'] ?? ''}'
                      .isNotEmpty,
            )
            .toList()
          ..sort(
            (a, b) => (a['priority'] == 'alta' ? 0 : 1).compareTo(
              b['priority'] == 'alta' ? 0 : 1,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Da estrutura da empresa à operação real',
          style: alnText(22, weight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          'Comece pela visão do negócio. Depois percorra cada área e descreva quem faz, como faz, o que entrega e como mede. O mapa ajuda a escolher onde melhorar e onde sua infraestrutura de IA pode gerar resultado.',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            BizPill(
              '${summary['mapped'] ?? 0}/${summary['total'] ?? 0} atividades mapeadas',
              kBizCyan,
            ),
            BizPill(
              '${summary['bottlenecks'] ?? 0} gargalos registrados',
              kAlnGold,
            ),
            BizPill(
              '${summary['not_applicable'] ?? 0} não se aplicam',
              kAlnTextSec,
            ),
          ],
        ),
        const SizedBox(height: 18),
        BizCard(
          color: kAlnPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Visão da empresa',
                      style: alnText(16, weight: FontWeight.w700),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => editCompanyMap(
                      context,
                      infrastructureId,
                      'profile',
                      map,
                      title: 'Visão da empresa',
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Preencher'),
                  ),
                ],
              ),
              if (profile.values.every((value) => '$value'.isEmpty))
                Text(
                  'Nenhuma informação registrada. Exemplos são sugestões de preenchimento, não dados da empresa.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              for (final entry in companyProfileLabels.entries.where(
                (entry) => '${profile[entry.key] ?? ''}'.isNotEmpty,
              ))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.value, style: alnText(11, color: kAlnTextSec)),
                      const SizedBox(height: 3),
                      SelectableText(
                        '${profile[entry.key]}',
                        style: alnText(13),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Gargalos para investigar',
          style: alnText(17, weight: FontWeight.w700),
        ),
        if (problems.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Registre as dificuldades dentro das atividades. Elas aparecerão aqui para orientar as próximas melhorias.',
              style: alnText(12, color: kAlnTextSec),
            ),
          ),
        for (final process in problems)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${process['name']}', style: alnText(13)),
            subtitle: Text(
              '${companyRow(process['details'])['bottleneck']}',
              style: alnText(12, color: kAlnTextSec),
            ),
            trailing: Text(
              process['priority'] == 'alta'
                  ? 'Alta'
                  : process['priority'] == 'baixa'
                  ? 'Baixa'
                  : 'Média',
              style: alnText(11, color: kAlnGold),
            ),
            onTap: () => editCompanyMap(
              context,
              infrastructureId,
              'process',
              process,
              title: '${process['name']}',
            ),
          ),
      ],
    );
  }
}
