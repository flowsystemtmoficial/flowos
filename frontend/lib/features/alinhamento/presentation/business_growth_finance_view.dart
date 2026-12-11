part of 'business_growth_project.dart';

extension _GrowthfinanceView on BizGrowthProject {
  Widget financeView(BuildContext context, WidgetRef ref) {
    final finance = growthRows(
      data.growth,
      'finance',
      infra.id,
    ).where((row) => row['occurred_on'].toString().startsWith(period)).toList();
    final cash = growthCash(finance);
    double received(String category)=>finance.where((row)=>row['kind']=='entrada'&&row['status']=='realizado'&&row['category']==category).fold<int>(0,(total,row)=>total+(growthNumber(row['amount'])*100).round())/100;
    return section('Financeiro · $period', [
      Text(
        'Recebido: ${brl(cash['income']!)} · Custos realizados: ${brl(cash['expenses']!)}\nSaldo de caixa registrado: ${brl(cash['balance']!)}\nPrevisto: ${brl(cash['planned_income']!)} de entradas e ${brl(cash['planned_expenses']!)} de saídas',
        style: alnText(13),
      ),
      Text(
        'Custo mensal estimado das conexões: ${brl(infra.monthlyCost)}. Não é somado novamente ao caixa. O saldo depende de todos os lançamentos terem sido registrados.',
        style: alnText(12, color: kAlnTextSec),
      ),
      Text('Recebimentos por categoria: setup ${brl(received('setup'))} · recorrência ${brl(received('recorrencia'))} · fee ${brl(received('fee'))}',style:alnText(12,color:kAlnTextSec)),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton(
            onPressed: () => editGrowthFinance(context, infra),
            child: const Text('Adicionar entrada'),
          ),
          TextButton(
            onPressed: () => editGrowthFinance(context, infra, expense: true),
            child: const Text('Adicionar custo'),
          ),
        ],
      ),
      for (final entry in finance)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '${entry['kind'] == 'entrada' ? '+' : '−'} ${brl(growthNumber(entry['amount']))} · ${entry['category']}',
            style: alnText(13),
          ),
          subtitle: Text(
            '${entry['occurred_on']} · ${entry['status']} · ${entry['description']}',
            style: alnText(12, color: kAlnTextSec),
          ),
          trailing: IconButton(
            tooltip: 'Revisar lançamento',
            onPressed: () => editGrowthFinance(context, infra, row: entry),
            icon: const Icon(Icons.edit_outlined),
          ),
        ),
    ]);
  }
}
