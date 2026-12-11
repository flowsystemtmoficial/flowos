class BizSystem {
  final String id, name, description, status;
  final List<Map<String, dynamic>> stages;
  BizSystem.fromJson(Map<String, dynamic> json)
    : id = (json['id'] ?? '').toString(),
      name = (json['name'] ?? '').toString(),
      description = (json['description'] ?? '').toString(),
      status = (json['status'] ?? 'rascunho').toString(),
      stages = [
        for (final stage in json['stages'] as List? ?? [])
          Map<String, dynamic>.from(stage as Map),
      ];
}

List<Map<String, dynamic>> leadSystemTemplate() {
  Map<String, dynamic> step(
    String id,
    String name,
    String instructions,
    List<(String, String)> edges, {
    double? target,
    String basis = '',
  }) => {
    'id': id,
    'name': name,
    'instructions': instructions,
    'target': target,
    'basis': basis,
    'agent_id': null,
    'material': '',
    'transitions': [
      for (final (to, condition) in edges) {'to': to, 'condition': condition},
    ],
  };
  return [
    step(
      'aquisicao',
      'Aquisição e qualificação de leads',
      'Rastrear cliques e LP Views com pixels, UTMs e eventos: GPI, agendamentos e ROI. Encaminhar conversões ao Forms ou WhatsApp.',
      [('triagem', 'Conversão no Forms ou WhatsApp')],
      target: 15,
      basis: 'Conversões / LP Views',
    ),
    step(
      'triagem',
      'Atendimento WhatsApp · Triagem',
      'Selecionar agente de IA para triagem e classificação. Perguntas estratégicas: qual sua necessidade, produto de interesse, prazo, orçamento e quem decide?',
      [('crm', 'Triagem concluída')],
    ),
    step(
      'crm',
      'CRM · Segmentação e SDR',
      'Preparar o pipeline de vendas do cliente; configurar automação, segmentação e alertas de vendas. Vincular agente SDR e documentação do produto para qualificar e filtrar.',
      [
        ('quente', 'Intenção e prontidão para compra'),
        ('morno', 'Interesse, mas sem prontidão'),
        ('frio', 'Sem interesse ou inativo'),
      ],
    ),
    step(
      'quente',
      'Lead quente',
      'Priorizar agendamento para fechamento direto.',
      [('agendamento', 'Lead qualificado')],
      target: 5,
      basis: 'Leads quentes / entradas no CRM',
    ),
    step(
      'agendamento',
      'Agendamento · Fechamento direto',
      'Agendar atendimento e oferecer fechamento direto. Encaminhar à call quando precisar apresentar a solução.',
      [('call', 'Call agendada'), ('fechamento', 'Pronto para compra direta')],
      target: 60,
      basis: 'Calls de vendas / leads em agendamento',
    ),
    step(
      'call',
      'Call de vendas · Scripts',
      'Usar script de diagnóstico, necessidades, solução, objeções e próximo passo.',
      [('proposta', 'Call realizada')],
    ),
    step(
      'proposta',
      'Proposta apresentada',
      'Apresentar entregáveis, investimento, condições e validade da proposta.',
      [('fechamento', 'Proposta apresentada')],
    ),
    step(
      'fechamento',
      'Fechamento imediato',
      'Solicitar decisão de compra e registrar resultado.',
      [('ganho', 'Comprou'), ('followup', 'Não comprou')],
    ),
    step(
      'followup',
      'Follow-ups inteligentes',
      'Retomar objeções e enviar conteúdo de apoio: NPS, vídeos e cases para confiança e prova social.',
      [
        ('fechamento', 'Novo contato com intenção de compra'),
        ('call', 'Novo contato precisa de diagnóstico'),
      ],
    ),
    step(
      'morno',
      'Lead morno',
      'Oferecer Lead Magnet relevante à necessidade do lead.',
      [('conteudo', 'Lead Magnet entregue')],
      target: 45,
      basis: 'Leads mornos / entradas no CRM',
    ),
    step(
      'conteudo',
      'Conteúdo + CTA',
      'Entregar conteúdo e chamada para ação. Promover para quente e agendar fechamento direto quando houver intenção.',
      [('agendamento', 'Promovido a quente')],
      target: 20,
      basis: 'Mornos promovidos a quente / leads mornos',
    ),
    step(
      'frio',
      'Lead frio',
      'Vincular agente de nutrição com copy pronta para a base inativa.',
      [('nutricao', 'Iniciar nutrição')],
      target: 20,
      basis: 'Leads frios / entradas no CRM',
    ),
    step(
      'nutricao',
      'Nutrição longa · E-mails + Remarketing',
      'Fluxo de e-mails e remarketing com copy pronta. Meta de reativação de 1 a 4% da base inativa.',
      [('morno', 'Reengajado por interações ou cliques em conteúdos')],
      target: 1,
      basis: 'Reengajados / base inativa · faixa desejada 1–4%',
    ),
    step(
      'ganho',
      'Venda concluída',
      'Registrar venda, receita e origem para apurar ROI.',
      [],
    ),
  ];
}
