import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/business_forms.dart';

Map<String, dynamic> _json() => {
  'infrastructures': [
    {
      'id': 'i1',
      'name': 'Atendente IA',
      'client': 'Fenix',
      'environment': 'producao',
      'status': 'ativa',
      'revenue': 1500,
      'monthly_cost': 400.5,
      'margin': 1099.5,
      'readiness': {
        'state': 'incompleta',
        'provides': ['canal.mensagens'],
        'open_needs': ['cerebro.resposta'],
        'active_count': 1,
        'total_count': 1,
      },
    },
  ],
  'modules': [
    {'id': 'm1', 'name': 'WhatsApp', 'kind': 'atendimento', 'provides': ['canal.mensagens'], 'needs': ['cerebro.resposta'], 'usage_count': 1},
    {
      'id': 'm2',
      'name': 'Avatares · Genjutsu',
      'kind': 'ia',
      'provides': ['avatar.video', 'cerebro.resposta'],
      'needs': [],
      'usage_count': 0,
      'tools': [
        {'id': 't1', 'name': 'Claude', 'provider': 'Anthropic', 'pricing_model': 'mensal', 'cost_monthly': 120.0},
        {'id': 't2', 'name': 'Higgsfield', 'provider': 'Higgsfield AI', 'pricing_model': 'mensal', 'cost_monthly': 200.0},
      ],
      'total_tool_cost': 320.0,
    },
  ],
  'connections': [
    {'id': 'c1', 'infrastructure_id': 'i1', 'module_id': 'm1', 'alias': 'Canal', 'status': 'ativa', 'kind': 'atendimento', 'monthly_cost': 50},
  ],
  'tools': [
    {
      'id': 't1',
      'name': 'Claude',
      'provider': 'Anthropic',
      'pricing_model': 'mensal',
      'cost_monthly': 120.0,
      'module_count': 1,
      'plans': [
        {'id': 'p1', 'name': 'Free', 'price': 0.0, 'billing_cycle': 'mensal', 'is_active': false},
        {'id': 'p2', 'name': 'Pro', 'price': 120.0, 'billing_cycle': 'mensal', 'is_active': true, 'features': ['Sonnet', 'Opus']},
        {'id': 'p3', 'name': 'Team', 'price': 180.0, 'billing_cycle': 'mensal', 'is_active': false},
      ],
    },
    {'id': 't2', 'name': 'Higgsfield', 'provider': 'Higgsfield AI', 'pricing_model': 'mensal', 'cost_monthly': 200.0, 'module_count': 1},
  ],
  'strategies': [
    {
      'id': 's1',
      'name': 'Operação IA Clínicas',
      'niche': 'Clínicas Médicas e Odontológicas',
      'icp_description': 'Donos de clínicas com faturamento acima de 80k que perdem leads fora do horário comercial',
      'buying_triggers': ['Perda de pacientes à noite', 'Demora no agendamento'],
      'objections': ['A IA vai parecer um robô mecânico', 'Custo alto de implantação'],
      'limiting_beliefs': ['Meu nicho precisa de atendimento 100% humanizado'],
      'communication_channels': ['WhatsApp', 'Instagram Direct'],
      'conversion_points': ['Demonstração ao vivo com gravação de áudio', 'Diagnóstico gratuito de vazamento de leads'],
      'status': 'ativo',
      'offers': [
        {
          'id': 'o1',
          'strategy_id': 's1',
          'name': 'Setup Secretária IA 24/7',
          'headline': 'Atenda e agende pacientes 24h sem contratar mais recepcionistas',
          'price': 2500.0,
          'pricing_model': 'setup_mais_mensal',
          'deliverables': ['Agente WhatsApp', 'Integração Google Calendar', 'Dashboard de conversão'],
          'guarantee': 'Garantia condicional de 30 dias ou reembolso total',
          'bonuses': ['Treinamento da equipe de recepção', 'Suporte VIP por 3 meses'],
          'status': 'ativo',
        },
      ],
    },
  ],
  'offers': [
    {
      'id': 'o1',
      'strategy_id': 's1',
      'name': 'Setup Secretária IA 24/7',
      'headline': 'Atenda e agende pacientes 24h sem contratar mais recepcionistas',
      'price': 2500.0,
      'pricing_model': 'setup_mais_mensal',
      'deliverables': ['Agente WhatsApp', 'Integração Google Calendar', 'Dashboard de conversão'],
      'guarantee': 'Garantia condicional de 30 dias ou reembolso total',
      'bonuses': ['Treinamento da equipe de recepção', 'Suporte VIP por 3 meses'],
      'status': 'ativo',
    },
    {
      'id': 'o2',
      'strategy_id': null,
      'name': 'Consultoria Avulsa de IA',
      'headline': 'Diagnóstico de infraestrutura em 1 dia',
      'price': 997.0,
      'pricing_model': 'unico',
      'deliverables': ['Mapeamento de gargalos', 'Desenho de arquitetura'],
      'guarantee': 'Satisfação total na entrega',
      'bonuses': ['Gravação da sessão'],
      'status': 'ativo',
    },
  ],
  'agents': [
    {
      'id': 'a1',
      'name': 'Agente Criativo',
      'role_description': 'Copywriting e geração de criativos para campanhas de aquisição',
      'functions': [
        'Gerar Copies para anúncios e LP',
        'Criar novos criativos',
        'Sugerir novos leads magnéticos',
        'Variações para testes A/B',
      ],
      'performance_metrics': [
        {'name': 'CTR', 'target': '2.5%', 'unit': '%', 'current_value': '3.1%'},
        {'name': 'CPL', 'target': 'R\$ 15,00', 'unit': 'BRL', 'current_value': 'R\$ 12,40'},
        {'name': 'ROAS', 'target': '4.5x', 'unit': 'x', 'current_value': '5.2x'},
      ],
      'context_inputs': [
        'Briefing do produto e nicho',
        'Histórico dos top 10 anúncios do Meta Ads',
        'Mapeamento de dores e objeções do ICP',
        'Guia de tom de voz da marca',
      ],
      'strategy_id': 's1',
      'strategy_name': 'Operação IA Clínicas',
      'module_id': 'm2',
      'module_name': 'Avatares · Genjutsu',
      'status': 'ativo',
    },
  ],
};

BusinessData _parse() {
  final r = _json();
  return BusinessData(
    [for (final e in r['infrastructures'] as List) BizInfra.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in r['modules'] as List) BizModule.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in r['connections'] as List) BizConnection.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in r['tools'] as List) BizTool.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in (r['strategies'] as List? ?? [])) BizStrategy.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in (r['offers'] as List? ?? [])) BizOffer.fromJson(Map<String, dynamic>.from(e as Map))],
    [for (final e in (r['agents'] as List? ?? [])) BizAgent.fromJson(Map<String, dynamic>.from(e as Map))],
  );
}

void main() {
  test('interpreta infraestrutura, prontidão e margem vindas do servidor', () {
    final infra = _parse().infrastructures.single;
    expect(infra.readiness.state, ProntidaoBusiness.incompleta);
    expect(infra.readiness.openNeeds, ['cerebro.resposta']);
    expect(infra.revenue, 1500);
    expect(infra.marginPct, closeTo(73.3, 0.1));
  });

  test('margem percentual é nula sem receita', () {
    final infra = BizInfra.fromJson({'id': 'x', 'revenue': 0, 'monthly_cost': 10, 'margin': -10});
    expect(infra.marginPct, isNull);
    expect(infra.readiness.state, ProntidaoBusiness.vazia);
  });

  test('conexões são agrupadas por infraestrutura e módulos sugeridos vêm do banco', () {
    final data = _parse();
    expect(data.connectionsOf('i1').single.alias, 'Canal');
    expect(data.connectionsOf('outra'), isEmpty);
    expect(data.providersOf('cerebro.resposta').map((m) => m.name), ['Avatares · Genjutsu']);
    expect(data.module('m1')?.usageCount, 1);
  });

  test('totais consideram apenas stacks ativas', () {
    final data = _parse();
    expect(data.receitaTotal, 1500);
    expect(data.custoTotal, 400.5);
  });

  test('parseValor aceita formatos brasileiros e rejeita inválidos', () {
    expect(parseValor(''), 0);
    expect(parseValor('1500'), 1500);
    expect(parseValor('1.500,50'), 1500.5);
    expect(parseValor('R\$ 99,9'), 99.9);
    expect(parseValor('abc'), isNull);
    expect(parseValor('-5'), isNull);
  });

  test('parsePortas separa por vírgula/espaço e normaliza', () {
    expect(parsePortas('Canal.Mensagens, memoria.contexto  cerebro.resposta'), ['canal.mensagens', 'memoria.contexto', 'cerebro.resposta']);
    expect(parsePortas('  '), isEmpty);
  });

  test('interpreta ferramentas, preços e agrega custos no módulo', () {
    final data = _parse();
    final genjutsu = data.module('m2')!;
    expect(genjutsu.tools.length, 2);
    expect(genjutsu.tools.map((t) => t.name), ['Claude', 'Higgsfield']);
    expect(genjutsu.tools[0].costMonthly, 120.0);
    expect(genjutsu.tools[1].costMonthly, 200.0);
    expect(genjutsu.totalToolCost, 320.0);
    expect(data.tools.length, 2);
    expect(data.tools[0].name, 'Claude');
    expect(data.tools[0].moduleCount, 1);
  });

  test('interpreta mapa estratégico, nicho, icp, gatilhos, objeções, crenças, canais e pontos de conversão', () {
    final data = _parse();
    expect(data.strategies.length, 1);
    final s = data.strategies.first;
    expect(s.name, 'Operação IA Clínicas');
    expect(s.niche, 'Clínicas Médicas e Odontológicas');
    expect(s.buyingTriggers, contains('Perda de pacientes à noite'));
    expect(s.objections, contains('A IA vai parecer um robô mecânico'));
    expect(s.limitingBeliefs, contains('Meu nicho precisa de atendimento 100% humanizado'));
    expect(s.communicationChannels, ['WhatsApp', 'Instagram Direct']);
    expect(s.conversionPoints, contains('Demonstração ao vivo com gravação de áudio'));
    expect(s.offers.length, 1);
    expect(s.offers.first.name, 'Setup Secretária IA 24/7');
  });

  test('interpreta ofertas como entidade separada com preço, headline, entregáveis, garantia e bônus', () {
    final data = _parse();
    expect(data.offers.length, 2);
    final o1 = data.offers[0];
    expect(o1.name, 'Setup Secretária IA 24/7');
    expect(o1.strategyId, 's1');
    expect(o1.headline, 'Atenda e agende pacientes 24h sem contratar mais recepcionistas');
    expect(o1.price, 2500.0);
    expect(o1.pricingModel, 'setup_mais_mensal');
    expect(o1.deliverables.length, 3);
    expect(o1.guarantee, 'Garantia condicional de 30 dias ou reembolso total');
    expect(o1.bonuses, contains('Treinamento da equipe de recepção'));

    final o2 = data.offers[1];
    expect(o2.name, 'Consultoria Avulsa de IA');
    expect(o2.strategyId, isNull);
    expect(o2.price, 997.0);
    expect(o2.pricingModel, 'unico');
  });

  test('interpreta múltiplos planos na ferramenta e detecta o plano ativo', () {
    final data = _parse();
    final claude = data.tools.firstWhere((t) => t.name == 'Claude');
    expect(claude.plans.length, 3);
    expect(claude.plans.map((p) => p.name), ['Free', 'Pro', 'Team']);
    expect(claude.plans[1].price, 120.0);
    expect(claude.plans[1].features, ['Sonnet', 'Opus']);
    expect(claude.activePlan?.name, 'Pro');
    expect(claude.activePlan?.price, 120.0);
  });

  test('interpreta agente de IA com funções, métricas de performance e inputs de contexto', () {
    final data = _parse();
    expect(data.agents.length, 1);
    final a = data.agents.first;
    expect(a.name, 'Agente Criativo');
    expect(a.functions.length, 4);
    expect(a.functions, contains('Gerar Copies para anúncios e LP'));
    expect(a.functions, contains('Variações para testes A/B'));
    expect(a.performanceMetrics.length, 3);
    expect(a.performanceMetrics.map((m) => m.name), ['CTR', 'CPL', 'ROAS']);
    expect(a.performanceMetrics.first.target, '2.5%');
    expect(a.contextInputs.length, 4);
    expect(a.contextInputs, contains('Briefing do produto e nicho'));
    expect(a.strategyId, 's1');
    expect(a.strategyName, 'Operação IA Clínicas');
    expect(a.moduleId, 'm2');
    expect(a.moduleName, 'Avatares · Genjutsu');
  });
}
