import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import 'company_map.dart';

const opportunityCriteriaLabels = {
  'impact': 'Impacto financeiro',
  'revenue_proximity': 'Proximidade com a receita',
  'frequency': 'Frequência',
  'ai_leverage': 'Alavancagem com IA',
  'measurability': 'Facilidade de mensuração',
};
const opportunityStateLabels = {
  'rascunho': 'Em avaliação',
  'avaliada': 'Avaliada',
  'planejada': 'Planejada',
  'em_teste': 'Em teste',
  'em_execucao': 'Em execução',
  'concluida': 'Concluída',
  'adiada': 'Adiada',
};
const opportunityDetailLabels = {
  'title': 'Nome da oportunidade',
  'problem': 'Problema ou gargalo',
  'proposal': 'Oportunidade de uso de IA',
  'rationale': 'Por que você atribuiu essas notas?',
  'evidence': 'Dados, fontes ou evidências',
  'financial_hypothesis': 'Hipótese de impacto financeiro e período',
  'action_plan': 'Plano de ação / primeiro experimento',
  'responsible': 'Responsável',
  'metric': 'Indicador para acompanhar',
  'baseline': 'Situação atual e período',
  'target': 'Meta e prazo',
  'effort': 'Esforço, custo e dependências estimados',
  'notes': 'Observações',
};
String? opportunityQuadrant(Map<String, dynamic> scores) {
  final x = scores['revenue_proximity'], y = scores['impact'];
  if (x is! num || y is! num) return null;
  return y >= 4 ? (x >= 4 ? 'q1' : 'q2') : (x >= 4 ? 'q4' : 'q3');
}

const opportunityQuadrantLabels = {
  'q1': 'Q1 · Atacar primeiro',
  'q2': 'Q2 · Otimizar',
  'q3': 'Q3 · Ignorar por agora',
  'q4': 'Q4 · Experimentar',
};
final opportunityRepositoryProvider = Provider(
  (ref) => OpportunityRepository(ref.watch(convexClientProvider)),
);
final opportunityMatrixProvider = FutureProvider.autoDispose
    .family<CompanyRow, String>(
      (ref, id) => ref.watch(opportunityRepositoryProvider).get(id),
    );

class OpportunityRepository {
  final ConvexClient client;
  OpportunityRepository(this.client);
  Future<CompanyRow> get(String id) async => companyRow(
    await client.query('alinhamento:getOpportunityMatrix', {
      'infrastructure_id': id,
    }),
  );
  Future<CompanyRow> importProcesses(String id) async => companyRow(
    await client.mutation('alinhamento:importCompanyOpportunities', {
      'infrastructure_id': id,
    }),
  );
  Future<void> save(String id, CompanyRow values) async => client.mutation(
    'alinhamento:saveOpportunity',
    {...values, 'infrastructure_id': id},
  );
}
