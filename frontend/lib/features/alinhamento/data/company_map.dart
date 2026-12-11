import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

typedef CompanyRow = Map<String, dynamic>;
CompanyRow companyRow(dynamic value) =>
    Map<String, dynamic>.from(value as Map? ?? {});
List<CompanyRow> companyRows(dynamic value) =>
    (value as List? ?? []).map(companyRow).toList();
final companyRepositoryProvider = Provider(
  (ref) => CompanyRepository(ref.watch(convexClientProvider)),
);
final companyMapProvider = FutureProvider.autoDispose
    .family<CompanyRow, String>(
      (ref, id) => ref.watch(companyRepositoryProvider).get(id),
    );

class CompanyRepository {
  final ConvexClient client;
  CompanyRepository(this.client);
  Future<CompanyRow> get(String id) async => companyRow(
    await client.query('alinhamento:getCompanyMap', {
      'lead_id': id,
      'market_id': id,
      'infrastructure_id': id,
      'id': id,
    }),
  );
  Future<void> save(
    String kind,
    String id,
    CompanyRow values,
  ) async => client.mutation(
    'alinhamento:${kind == 'profile' ? 'saveCompanyProfile' : 'saveCompanyProcess'}',
    {
      'lead_id': id,
      'market_id': id,
      'infrastructure_id': id,
      'id': id,
      ...values,
    },
  );
}

const companyProfileLabels = {
  'segment': 'Segmento da empresa',
  'customer': 'Quem é o cliente ideal?',
  'offer': 'Quais produtos e serviços são vendidos?',
  'value_proposition': 'Qual valor a empresa entrega?',
  'channels': 'Por quais canais a empresa chega ao cliente?',
  'internal_decisions': 'Quais decisões estratégicas ficam com a empresa?',
  'growth_goal': 'Qual é o objetivo de crescimento?',
};
const companyProcessLabels = {
  'responsible': 'Responsável pelo processo',
  'flow': 'Como é feito hoje? Descreva o passo a passo',
  'inputs': 'O que inicia o processo? Quais são as entradas?',
  'outputs': 'O que deve ser entregue ao final?',
  'tools': 'Ferramentas e sistemas utilizados',
  'frequency': 'Quando e com que frequência acontece?',
  'indicator': 'Qual indicador mostra se está funcionando?',
  'baseline': 'Situação atual do indicador e período',
  'target': 'Meta e prazo',
  'bottleneck': 'Onde trava, se perde tempo ou dinheiro?',
  'improvement': 'Como deveria funcionar?',
  'ai_opportunity': 'Onde a IA ou automação poderia ajudar?',
  'human_review': 'Que decisão exige revisão de uma pessoa?',
  'evidence': 'Fonte, exemplo ou evidência da operação',
  'not_applicable_reason': 'Por que esta atividade não se aplica?',
};
const companyStageLabels = {
  'description': 'Como esta etapa acontece hoje?',
  'handoff': 'O que passa para a próxima etapa? Quem recebe?',
  'indicator': 'Como medir esta etapa?',
  'bottleneck': 'Onde o fluxo perde força?',
};
