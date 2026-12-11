import 'package:flutter/material.dart';
import '../data/business.dart';
import '../data/business_growth.dart';
import '../data/business_commercial.dart';
import 'business_growth_form.dart';

Future<Map<String, dynamic>?> editGrowthClient(
  BuildContext context, [
  Map<String, dynamic>? row,
]) => showDialog<Map<String, dynamic>>(
  context: context,
  builder: (_) => BizGrowthForm(
    title: row == null ? 'Novo cliente' : 'Editar cliente',
    action: 'saveBusinessClient',
    initial: row ?? {'status': 'prospect'},
    fields: const [
      GrowthField('name', 'Nome do cliente', required: true),
      GrowthField('contact', 'Contato', lines: 2),
      GrowthField('notes', 'Contexto e observações', lines: 3),
      GrowthField(
        'status',
        'Relacionamento',
        choices: {
          'prospect': 'Prospect',
          'ativo': 'Cliente ativo',
          'inativo': 'Inativo',
        },
      ),
    ],
  ),
);
Future<void> editGrowthJourney(
  BuildContext context,
  BusinessData data,
  BizInfra infra,
) => showDialog<void>(
  context: context,
  builder: (_) => BizGrowthForm(
    title: 'Jornada · ${infra.name}',
    action: 'saveBusinessJourney',
    description:
        'Avance conforme os registros reais. Operação exige aceite, responsável e evidência de implantação; resultado e expansão exigem uma medição validada. O cadastro não ativa processos.',
    initial: {
      'infrastructure_id': infra.id,
      'stage': 'diagnostico',
      'execution_mode': 'planejamento',
      ...?growthJourney(data.growth, infra.id),
    },
    fields: [
      GrowthField(
        'client_id',
        'Cliente',
        choices: {
          '': 'Vincular depois',
          for (final c in growthRows(data.growth, 'clients'))
            c['id'].toString(): c['name'].toString(),
        },
      ),
      GrowthField(
        'strategy_id',
        'Mapa estratégico',
        choices: {
          '': 'A definir',
          for (final s in data.strategies) s.id: s.name,
        },
      ),
      GrowthField(
        'offer_id',
        'Oferta modelo',
        choices: {'': 'A definir', for (final o in data.offers) o.id: o.name},
      ),
      const GrowthField('stage', 'Etapa da jornada', choices: bizJourneyStages),
      const GrowthField('bottleneck', 'Gargalo prioritário', lines: 3),
      const GrowthField('goal', 'Meta e critério de sucesso', lines: 3),
      const GrowthField('responsible', 'Responsável pela entrega'),
      const GrowthField(
        'delivery_plan',
        'Plano e marcos de implantação',
        lines: 3,
      ),
      const GrowthField(
        'execution_mode',
        'Modo de execução verificado',
        choices: bizExecutionModes,
      ),
      const GrowthField(
        'delivery_evidence',
        'Evidência da implantação e próximo passo',
        lines: 3,
      ),
    ],
  ),
);
Future<void> createGrowthProposal(
  BuildContext context,
  BizInfra infra, {
  Map<String, dynamic>? template,
}) {
  final terms =
      template ??
      {
        'setup': infra.commercial.setup,
        'monthly': infra.commercial.monthly,
        'fee_percent': infra.commercial.feePercent,
        ...infra.commercial.growth,
      };
  return showDialog<void>(
    context: context,
    builder: (_) => BizGrowthForm(
      title: 'Nova versão de proposta',
      action: 'createBusinessProposal',
      initial: {
        'infrastructure_id': infra.id,
        'title': 'Crescimento · ${infra.name}',
        ...terms,
      },
      description:
          'Os termos desta versão ficam preservados. Revise o escopo e os valores negociados antes de registrar o aceite.',
      fields: [
        const GrowthField('title', 'Título', required: true),
        const GrowthField(
          'setup',
          'Setup (R\$)',
          required: true,
          decimal: true,
        ),
        const GrowthField(
          'monthly',
          'Recorrência mensal (R\$)',
          required: true,
          decimal: true,
        ),
        const GrowthField(
          'fee_percent',
          'Fee (%)',
          required: true,
          decimal: true,
        ),
        for (final entry in bizGrowthFields.entries)
          GrowthField(
            entry.key,
            entry.value,
            required: ['growth_goal', 'scope'].contains(entry.key),
            lines: 3,
          ),
      ],
      transform: (values) => {
        'infrastructure_id': infra.id,
        'title': values['title'],
        'terms': {
          'version': 1,
          for (final key in [
            'setup',
            'monthly',
            'fee_percent',
            ...bizGrowthFields.keys,
          ])
            key: values[key],
        },
      },
    ),
  );
}

Future<void> acceptGrowthProposal(
  BuildContext context,
  Map<String, dynamic> proposal,
) => showDialog<void>(
  context: context,
  builder: (_) => BizGrowthForm(
    title: 'Registrar aceite · versão ${proposal['revision']}',
    action: 'acceptBusinessProposal',
    initial: {'id': proposal['id']},
    description:
        'Registre a referência do aceite recebido, como contrato, e-mail ou documento. Isso não assina um contrato pelo cliente.',
    fields: const [
      GrowthField(
        'evidence',
        'Referência e evidência do aceite',
        required: true,
        lines: 3,
      ),
    ],
  ),
);
Future<void> editGrowthResult(
  BuildContext context,
  BusinessData data,
  BizInfra infra, [
  Map<String, dynamic>? row,
]) => showDialog<void>(
  context: context,
  builder: (_) => BizGrowthForm(
    title: row == null ? 'Registrar resultado' : 'Revisar resultado',
    action: 'saveBusinessResult',
    initial: {
      'infrastructure_id': infra.id,
      'period': '${DateTime.now().toIso8601String().substring(0, 7)}-01',
      'direction': 'aumentar',
      'status': 'registrado',
      ...?row,
    },
    description:
        'Compare a referência inicial com o observado no período. O resultado elegível para fee só pode ser definido após validação e atribuição documentada.',
    fields: [
      const GrowthField(
        'period',
        'Mês de apuração · AAAA-MM-01',
        required: true,
        date: true,
      ),
      const GrowthField('metric', 'Métrica', required: true),
      const GrowthField('unit', 'Unidade · R\$, %, alunos, horas'),
      const GrowthField(
        'baseline',
        'Referência inicial',
        required: true,
        number: true,
      ),
      const GrowthField(
        'observed',
        'Resultado observado',
        required: true,
        number: true,
      ),
      const GrowthField('target', 'Meta numérica', number: true),
      const GrowthField(
        'direction',
        'Melhora quando',
        choices: {'aumentar': 'Aumenta', 'reduzir': 'Diminui'},
      ),
      const GrowthField(
        'evidence',
        'Fontes e evidências do período',
        required: true,
        lines: 3,
      ),
      const GrowthField(
        'status',
        'Conferência',
        choices: {
          'registrado': 'Registrado, ainda sem validação',
          'validado': 'Validado pelo responsável',
        },
      ),
      const GrowthField('reviewer', 'Quem validou'),
      GrowthField(
        'proposal_id',
        'Proposta aceita para fee',
        choices: {
          '': 'Sem apuração de fee',
          for (final p in growthRows(
            data.growth,
            'proposals',
            infra.id,
          ).where((p) => p['status'] == 'aceita'))
            p['id'].toString(): 'v${p['revision']} · ${p['title']}',
        },
      ),
      const GrowthField(
        'eligible_result',
        'Resultado elegível para fee (R\$)',
        decimal: true,
      ),
      const GrowthField(
        'attribution',
        'Atribuição, exclusões e ajustes do fee',
        lines: 3,
      ),
    ],
  ),
);
Future<void> editGrowthFinance(
  BuildContext context,
  BizInfra infra, {
  Map<String, dynamic>? row,
  bool expense = false,
}) {
  final isExpense = row == null ? expense : row['kind'] == 'saida';
  return showDialog<void>(
    context: context,
    builder: (_) => BizGrowthForm(
      title: isExpense ? 'Registrar custo' : 'Registrar recebimento',
      action: 'saveBusinessFinance',
      initial: {
        'infrastructure_id': infra.id,
        'kind': isExpense ? 'saida' : 'entrada',
        'occurred_on': DateTime.now().toIso8601String().substring(0, 10),
        'status': 'previsto',
        ...?row,
      },
      description:
          'Previsto e realizado ficam separados. Registre custos de ferramentas e compartilhados apenas uma vez, com o rateio deste cliente. Use uma referência única para evitar duplicidade.',
      fields: [
        const GrowthField(
          'occurred_on',
          'Data · AAAA-MM-DD',
          required: true,
          date: true,
        ),
        GrowthField(
          'category',
          'Categoria',
          choices: isExpense
              ? const {
                  'implantacao': 'Implantação',
                  'trabalho': 'Trabalho humano',
                  'consumo': 'Consumo de APIs',
                  'compartilhado': 'Rateio de despesas',
                  'ferramentas': 'Ferramentas e conexões',
                  'outros': 'Outros custos',
                }
              : const {
                  'setup': 'Setup',
                  'recorrencia': 'Recorrência',
                  'fee': 'Fee',
                  'outros': 'Outras entradas',
                },
        ),
        const GrowthField(
          'amount',
          'Valor (R\$)',
          required: true,
          decimal: true,
        ),
        const GrowthField(
          'status',
          'Situação',
          choices: {'previsto': 'Previsto', 'realizado': 'Realizado','cancelado':'Cancelado, preservando histórico'},
        ),
        const GrowthField(
          'description',
          'Descrição e evidência',
          required: true,
          lines: 3,
        ),
        const GrowthField(
          'reference',
          'Referência única · documento ou transação',
        ),
      ],
    ),
  );
}
