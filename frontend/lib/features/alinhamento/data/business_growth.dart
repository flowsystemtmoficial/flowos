const bizJourneyStages = {
  'diagnostico': 'Diagnóstico',
  'proposta': 'Proposta',
  'contratacao': 'Contratação',
  'implantacao': 'Implantação',
  'operacao': 'Operação',
  'resultado': 'Resultado',
  'expansao': 'Expansão',
  'pausada': 'Pausada',
};
const bizExecutionModes = {
  'planejamento': 'Em planejamento',
  'regras': 'Regras em operação',
  'ia': 'IA em operação',
  'hibrido': 'Regras e IA em operação',
};
double growthNumber(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
String growthAuditLabel(Map<String,dynamic> event) {
  final entity=const {'clients':'Cliente','journeys':'Jornada','proposals':'Proposta','results':'Resultado','finance':'Financeiro','system_links':'Sistema vinculado'}[event['entity'].toString().replaceFirst('aln_business_', '')]??'Registro';
  final action=const {'INSERT':'criado','UPDATE':'atualizado','DELETE':'removido','LINK':'vinculado','UNLINK':'desvinculado'}[event['operation']]??'alterado';
  return '$entity · $action';
}
List<Map<String, dynamic>> growthRows(
  Map<String, List<Map<String, dynamic>>> data,
  String key, [
  String? infra,
]) => [
  for (final row in data[key] ?? <Map<String, dynamic>>[])
    if (infra == null || row['infrastructure_id'] == infra) row,
];
Map<String, dynamic>? growthJourney(
  Map<String, List<Map<String, dynamic>>> data,
  String infra,
) {
  for (final row in growthRows(data, 'journeys', infra)) {
    return row;
  }
  return null;
}

Map<String, double> growthCash(Iterable<Map<String, dynamic>> entries) {
  int income = 0, expenses = 0, plannedIncome = 0, plannedExpenses = 0;
  for (final entry in entries) {
    if (entry['status'] == 'cancelado') continue;
    final value = (growthNumber(entry['amount']) * 100).round();
    if (entry['status'] == 'realizado') {
      if (entry['kind'] == 'entrada') {
        income += value;
      } else {
        expenses += value;
      }
    } else {
      if (entry['kind'] == 'entrada') {
        plannedIncome += value;
      } else {
        plannedExpenses += value;
      }
    }
  }
  return {
    'income': income / 100,
    'expenses': expenses / 100,
    'balance': (income - expenses) / 100,
    'planned_income': plannedIncome / 100,
    'planned_expenses': plannedExpenses / 100,
  };
}
