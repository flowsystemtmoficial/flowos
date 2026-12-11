part of 'business_growth_project.dart';

extension _GrowthresultsView on BizGrowthProject {
  Widget resultsView(BuildContext context, WidgetRef ref) {
    final results = growthRows(
      data.growth,
      'results',
      infra.id,
    ).where((row) => row['period'].toString().startsWith(period)).toList();
    return section('Resultados · $period', [
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: () => editGrowthResult(context, data, infra),
          child: const Text('Registrar medição'),
        ),
      ),
      if (results.isEmpty)
        Text(
          'Sem medição neste período. Nenhum crescimento ou fee é presumido.',
          style: alnText(12, color: kAlnTextSec),
        ),
      for (final result in results)
        ExpansionTile(
          key: PageStorageKey('growth-result-${result['id']}'),
          tilePadding: EdgeInsets.zero,
          title: Text(
            '${result['metric']} · ${result['observed']} ${result['unit']}',
            style: alnText(13),
          ),
          subtitle: Text(
            '${result['status'] == 'validado' ? 'Validado' : 'A conferir'} · Referência ${result['baseline']} · Meta ${result['target'] ?? 'a definir'}',
            style: alnText(12, color: kAlnTextSec),
          ),
          children: [
            Text(
              'Variação: ${growthNumber(result['delta']).toStringAsFixed(2)} ${result['unit']} · ${result['change_percent'] == null ? 'sem variação percentual: referência zero' : '${growthNumber(result['change_percent']).toStringAsFixed(2)}%'}\n${result['evidence']}\nValidação: ${result['reviewer']}',
              style: alnText(13, color: kAlnTextSec),
            ),
            if (result['fee_estimate'] != null)
              Text(
                'Fee apurado para conferência: ${brl(growthNumber(result['fee_estimate']))}\nAtribuição: ${result['attribution']}',
                style: alnText(13, color: kBizGreen),
              ),
            TextButton(
              onPressed: () => editGrowthResult(context, data, infra, result),
              child: const Text('Revisar medição'),
            ),
          ],
        ),
    ]);
  }
}
