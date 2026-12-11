import 'package:flutter/material.dart';
import '../data/company_map.dart';
import '../data/opportunity.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';

class OpportunityBoard extends StatelessWidget {
  final List<CompanyRow> opportunities;
  final ValueChanged<CompanyRow> onOpen;
  const OpportunityBoard({
    super.key,
    required this.opportunities,
    required this.onOpen,
  });
  Widget item(CompanyRow row) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text('${row['title']}', style: alnText(13, weight: FontWeight.w700)),
    subtitle: Text(
      '${opportunityStateLabels[row['state']] ?? 'Em avaliação'} · ${row['rated_criteria'] ?? 0}/5 critérios${row['total_score'] != null ? ' · ${row['total_score']}/25 pontos' : ''}${row['source_changed'] == true ? '\nOrigem atualizada: revisar' : ''}',
      style: alnText(11, color: kAlnTextSec),
    ),
    trailing: const Icon(Icons.chevron_right, size: 18),
    onTap: () => onOpen(row),
  );
  Widget quadrant(String id) {
    final rows = opportunities.where((row) => row['quadrant'] == id).toList();
    final color = {
      'q1': kBizGreen,
      'q2': kBizCyan,
      'q3': kAlnTextSec,
      'q4': kAlnGold,
    }[id]!;
    final descriptions = {
      'q1': 'Alto impacto · Alta proximidade da receita',
      'q2': 'Alto impacto · Baixa proximidade da receita',
      'q3': 'Baixo impacto · Baixa proximidade da receita',
      'q4': 'Baixo impacto · Alta proximidade da receita',
    };
    return BizCard(
      color: color,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 140),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${opportunityQuadrantLabels[id]} (${rows.length})',
              style: alnText(16, weight: FontWeight.w700, color: color),
            ),
            const SizedBox(height: 6),
            Text(descriptions[id]!, style: alnText(11, color: kAlnTextSec)),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Text(
                'Nenhuma oportunidade neste quadrante.',
                style: alnText(12, color: kAlnTextSec),
              ),
            for (final row in rows) item(row),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720,
          pending = opportunities
              .where((row) => row['quadrant'] == null)
              .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Eixo vertical: impacto financeiro · Eixo horizontal: proximidade com a receita',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          if (wide) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: quadrant('q2')),
                const SizedBox(width: 12),
                Expanded(child: quadrant('q1')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: quadrant('q3')),
                const SizedBox(width: 12),
                Expanded(child: quadrant('q4')),
              ],
            ),
          ] else
            for (final id in ['q1', 'q4', 'q2', 'q3'])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: quadrant(id),
              ),
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'A posicionar (${pending.length})',
              style: alnText(16, weight: FontWeight.w700),
            ),
            Text(
              'Preencha as notas de impacto e proximidade da receita.',
              style: alnText(12, color: kAlnTextSec),
            ),
            for (final row in pending) item(row),
          ],
        ],
      );
    },
  );
}
