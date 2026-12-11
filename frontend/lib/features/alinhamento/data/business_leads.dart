import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

typedef LeadRow = Map<String, dynamic>;

LeadRow leadRow(dynamic value) =>
    Map<String, dynamic>.from(value as Map? ?? {});

List<LeadRow> leadRows(dynamic value) =>
    (value as List? ?? []).map(leadRow).toList();

final businessLeadRepositoryProvider = Provider(
  (ref) => BusinessLeadRepository(ref.watch(convexClientProvider)),
);

final businessLeadsProvider = FutureProvider.autoDispose
    .family<LeadRow, ({String? status, String? marketId})>(
  (ref, filter) => ref
      .watch(businessLeadRepositoryProvider)
      .list(status: filter.status, marketId: filter.marketId),
);

final businessLeadDetailProvider = FutureProvider.autoDispose
    .family<LeadRow, String>(
  (ref, id) => ref.watch(businessLeadRepositoryProvider).get(id),
);

class BusinessLeadRepository {
  final ConvexClient client;
  BusinessLeadRepository(this.client);

  Future<LeadRow> list({String? status, String? marketId}) async => leadRow(
        await client.query('alinhamento:listBusinessLeads', {
          if (status != null && status.isNotEmpty) 'status': status,
          if (marketId != null && marketId.isNotEmpty) 'market_id': marketId,
        }),
      );

  Future<LeadRow> get(String id) async => leadRow(
        await client.query('alinhamento:getBusinessLead', {'id': id}),
      );

  Future<LeadRow> save(LeadRow values) async => leadRow(
        await client.mutation('alinhamento:saveBusinessLead', values),
      );

  Future<void> remove(String id) async => client.mutation(
        'alinhamento:removeBusinessLead',
        {'id': id},
      );
}

class LeadDiagnosis {
  static const secoes = [
    (
      id: 'receita',
      numero: '01',
      titulo: 'RECEITA',
      subtitulo: 'Origem, volume de contatos, conversão e ticket da operação',
      perguntas: [
        (
          key: 'acquisition_channels',
          label: 'Como chegam clientes novos, contatos e conversão?',
          hint: 'Canais de entrada, volume mensal de contatos e taxa de conversão...',
        ),
        (
          key: 'ticket_text',
          label: 'Qual o ticket médio?',
          hint: r'Ex.: Plano de R$ 180/mês ou R$ 1.500 à vista...',
        ),
        (
          key: 'cac',
          label: 'Quanto custa adquirir um cliente (CAC)?',
          hint: r'Ex.: R$ 45 em anúncios por cliente ou não calcula...',
        ),
        (
          key: 'sales_cycle',
          label: 'Quanto tempo leva para fechar?',
          hint: 'Ex.: No mesmo dia, ou demora até 5 dias de troca de mensagens...',
        ),
      ],
    ),
    (
      id: 'comercial',
      numero: '02',
      titulo: 'COMERCIAL',
      subtitulo: 'Velocidade de atendimento, consistência e perdas no funil',
      perguntas: [
        (
          key: 'first_response_who',
          label: 'Quem atende os contatos?',
          hint: 'Ex.: A recepcionista quando não está ocupada, ou o próprio dono...',
        ),
        (
          key: 'response_time',
          label: 'Em quanto tempo respondem o primeiro contato?',
          hint: 'Ex.: Entre 15 minutos e 2 horas; à noite e fim de semana ninguém...',
        ),
        (
          key: 'has_written_followup',
          label: 'Existe follow-up escrito e padronizado?',
          hint: 'Ex.: Não, cada um responde de um jeito sem roteiro...',
        ),
        (
          key: 'attempts_before_giveup',
          label: 'Quantas tentativas antes de desistir do lead?',
          hint: 'Ex.: Manda 1 mensagem; se não responder, nunca mais fala...',
        ),
        (
          key: 'lost_without_contact',
          label: 'Quantos morrem sem ninguém falar com eles?',
          hint: 'Ex.: Cerca de 30% nos picos de movimento e nos finais de semana...',
        ),
      ],
    ),
    (
      id: 'operacao',
      numero: '03',
      titulo: 'OPERAÇÃO',
      subtitulo: 'Tarefas repetitivas, gargalos de processo e retrabalho',
      perguntas: [
        (
          key: 'weekly_repetitive_tasks',
          label: 'Que tarefa se repete toda semana?',
          hint: 'Ex.: Enviar cobrança manual, confirmar agendamentos, checar planilhas...',
        ),
        (
          key: 'copy_paste_systems',
          label: 'Onde alguém copia de um sistema e cola em outro?',
          hint: 'Ex.: Copia dados do WhatsApp e cola na planilha ou no sistema de catraca...',
        ),
        (
          key: 'bottlenecks_queues',
          label: 'Onde forma fila no atendimento ou no processo?',
          hint: 'Ex.: Fila na recepção nos horários de pico; demora para emitir contrato...',
        ),
        (
          key: 'rework_areas',
          label: 'Onde existe retrabalho?',
          hint: 'Ex.: Reenviar contratos com dados errados, reagendar faltas manualmente...',
        ),
      ],
    ),
    (
      id: 'pessoas',
      numero: '04',
      titulo: 'PESSOAS',
      subtitulo: 'Uso do tempo, custo operacional e foco no que gera caixa',
      perguntas: [
        (
          key: 'expensive_simple_tasks',
          label: 'Quem é caro e está fazendo tarefa simples?',
          hint: 'Ex.: O dono ou gerente perde horas respondendo dúvidas básicas de horário...',
        ),
        (
          key: 'non_revenue_hours',
          label: 'Quantas horas o time gasta com o que não gera receita?',
          hint: 'Ex.: Mais de 3 horas por dia preenchendo relatórios ou caçando mensagens...',
        ),
      ],
    ),
    (
      id: 'dados',
      numero: '05',
      titulo: 'DADOS',
      subtitulo: 'Centralização de informações e visibilidade para decisão',
      perguntas: [
        (
          key: 'where_data_lives',
          label: 'Onde a informação mora hoje?',
          hint: 'Ex.: CRM, WhatsApp, planilha, sistema de gestão, caderno, caixa de e-mail...',
        ),
        (
          key: 'autonomous_reports',
          label: 'Alguém tira um relatório gerencial sem pedir ajuda?',
          hint: 'Ex.: Não, o dono depende de pedir para a secretária somar manualmente...',
        ),
      ],
    ),
  ];
}
