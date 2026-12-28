import test from 'node:test';
import assert from 'node:assert/strict';
import { validateBusiness, STARTER_MODULES } from '../src/business/catalog.js';
import { infraReadiness } from '../src/business/readiness.js';
import { createBusinessService } from '../src/business/service.js';
import {BUSINESS_LAYERS,cleanInfrastructureLayers,infrastructureLayerSummary} from '../src/business/layers.js';
import {cleanArchitecture} from '../src/business/architecture.js';
import {cleanCommercial} from '../src/business/commercial.js';

test('oferta de crescimento valida preços e exige base mensurável para fee',()=>{
  assert.equal(cleanCommercial().setup,0);
  const proposal={setup:30000,monthly:3000,fee_percent:10,metric:'Receita incremental',baseline:'Média dos últimos 3 meses: R$ 100 mil',fee_basis:'Receita recebida adicional, excluindo estornos',measurement:'CRM e financeiro, validação mensal',settlement_period:'Mensal, após conferência'};
  assert.deepEqual(cleanCommercial(proposal),{version:1,...proposal,growth_goal:'',scope:'',pricing_model:''});
  for(const invalid of [{setup:-1},{monthly:NaN},{fee_percent:101},{setup:1.001},{fee_percent:10},{setup:'30000'},[],{unknown:true}])assert.throws(()=>cleanCommercial(invalid));
  assert.equal(validateBusiness('infrastructure',{name:'Teste',environment:'producao',status:'planejada',market:'Serviços',niche:'CT',pains:'Vendas',mechanism:'Infra',offer_definition:'Crescimento',commercial:proposal}).commercial.fee_percent,10);
});

test('arquitetura AI-first possui contrato versionado e rejeita configurações inválidas',()=>{
  const base=cleanArchitecture();assert.equal(base.pattern,'ai-first');assert.equal(base.version,1);assert.equal(base.outcome,'');
  assert.match(base.actions,/permissão/);assert.match(base.oversight,/Revisão humana/);
  assert.equal(cleanArchitecture({outcome:' Reduzir tempo de atendimento '}).outcome,'Reduzir tempo de atendimento');
  for(const invalid of [[],{version:2},{pattern:'outro'},{actions:{}},{unknown:'campo'},{context:'x'.repeat(4001)}])assert.throws(()=>cleanArchitecture(invalid));
});

test('toda infraestrutura recebe cinco camadas sem inventar implantação ou resultado',()=>{
  const layers=cleanInfrastructureLayers();
  assert.deepEqual(Object.keys(layers),['dados','inteligencia','orquestracao','interface','governanca']);
  assert.ok(Object.values(layers).every(layer=>layer.status==='pendente' && !layer.evidence));
  const result=infrastructureLayerSummary(layers,[{kind:'atendimento',status:'ativa'},{kind:'ia',status:'configurando'}]);
  assert.equal(result.layers.length,5);assert.equal(result.covered,2);assert.equal(result.validated,0);assert.deepEqual(result.missing,['dados','orquestracao','governanca']);
});
test('camadas validam estágio, limite de texto e exigem evidência e responsável para revisão',()=>{
  assert.throws(()=>cleanInfrastructureLayers({outra:{}}),/Camada/);
  assert.throws(()=>cleanInfrastructureLayers([]),/objeto/);
  assert.throws(()=>cleanInfrastructureLayers({governanca:{status:'validada',plan:'Logs e KPIs'}}),/responsável e evidência/);
  assert.throws(()=>cleanInfrastructureLayers({dados:{status:'implantada'}}),/plano/);
  const valid=cleanInfrastructureLayers({governanca:{status:'validada',plan:'Logs e orçamento por execução',owner:'Dono do CT',evidence:'Relatório diário conferido'}});
  assert.equal(valid.governanca.status,'validada');assert.equal(valid.dados.status,'pendente');
});
test('módulos têm camada inferida e permitem atribuição explícita sem alterar capacidades',()=>{
  for(const [kind,layer] of [['dados','dados'],['ia','inteligencia'],['automacao','orquestracao'],['atendimento','interface'],['observabilidade','governanca']])assert.equal(validateBusiness('module',{name:'Teste',kind}).layer,layer);
  assert.equal(validateBusiness('module',{name:'Canal com regras',kind:'atendimento',layer:'orquestracao'}).layer,'orquestracao');
  assert.throws(()=>validateBusiness('module',{name:'Teste',kind:'ia',layer:'outra'}),/inválido/);
  const seeded=new Set(STARTER_MODULES.map(module=>validateBusiness('module',module).layer));assert.equal(seeded.size,BUSINESS_LAYERS.length);
});

const ID_A = '11111111-1111-4111-8111-111111111111';
const ID_B = '22222222-2222-4222-8222-222222222222';

test('módulo aceita capacidades no formato dominio.capacidade e remove duplicadas', () => {
  const values = validateBusiness('module', {
    name: 'RAG', kind: 'dados', provides: ['Memoria.Busca', 'memoria.busca'], needs: [' cerebro.resposta '],
  });
  assert.deepEqual(values.provides, ['memoria.busca']);
  assert.deepEqual(values.needs, ['cerebro.resposta']);
});

test('módulo rejeita capacidade fora do formato e excesso de capacidades', () => {
  assert.throws(() => validateBusiness('module', { name: 'X', kind: 'ia', provides: ['semponto'] }), /dominio\.capacidade/);
  const many = Array.from({ length: 13 }, (_, i) => `canal.item${i}`);
  assert.throws(() => validateBusiness('module', { name: 'X', kind: 'ia', needs: many }), /até 12/);
});

test('conexão guarda só o nome do segredo, nunca a chave', () => {
  const base = { infrastructure_id: ID_A, module_id: ID_B, alias: 'principal', status: 'configurando' };
  assert.equal(validateBusiness('connection', { ...base, credential_ref: 'EVOLUTION_KEY_CLIENTE' }).credential_ref, 'EVOLUTION_KEY_CLIENTE');
  assert.equal(validateBusiness('connection', { ...base, credential_ref: '' }).credential_ref, '');
  assert.throws(() => validateBusiness('connection', { ...base, credential_ref: 'sk-abc123' }), /nunca a chave/);
  assert.throws(() => validateBusiness('connection', { ...base, credential_ref: 'AIzaSyExemplo' }), /nunca a chave/);
  assert.throws(() => validateBusiness('connection', { ...base, credential_ref: 'minha chave secreta' }), /nunca a chave/);
});

test('módulo sem portas assume listas vazias', () => {
  const values = validateBusiness('module', { name: 'Solto', kind: 'outro' });
  assert.deepEqual(values.provides, []);
  assert.deepEqual(values.needs, []);
});

test('módulos iniciais de WhatsApp e LLM se completam entre si', () => {
  const [whatsapp, llm] = STARTER_MODULES;
  assert.ok(whatsapp.needs.every((need) => llm.provides.includes(need)));
  assert.ok(llm.needs.every((need) => whatsapp.provides.includes(need)));
});

test('prontidão: vazia, incompleta, configurando e operante', () => {
  const [whatsapp, llm] = STARTER_MODULES;
  const wa = (status) => ({ status, ...whatsapp });
  const ai = (status) => ({ status, ...llm });
  assert.equal(infraReadiness([]).state, 'vazia');
  const incomplete = infraReadiness([wa('ativa')]);
  assert.equal(incomplete.state, 'incompleta');
  assert.deepEqual(incomplete.open_needs, ['cerebro.resposta']);
  assert.equal(infraReadiness([wa('ativa'), ai('configurando')]).state, 'configurando');
  const ready = infraReadiness([wa('ativa'), ai('ativa')]);
  assert.equal(ready.state, 'operante');
  assert.deepEqual(ready.provides, ['canal.mensagens', 'cerebro.resposta']);
});

test('prontidão ignora conexões pausadas', () => {
  const [whatsapp, llm] = STARTER_MODULES;
  const result = infraReadiness([{ status: 'ativa', ...whatsapp }, { status: 'pausada', ...llm }]);
  assert.equal(result.state, 'incompleta');
  assert.equal(infraReadiness([{ status: 'pausada', ...llm }]).state, 'vazia');
});

test('list calcula margem e prontidão por infraestrutura e agrega ferramentas dos módulos', async () => {
  const [whatsapp] = STARTER_MODULES;
  const responses = [
    [{ id: ID_A, revenue: 1500, monthly_cost: 400.5 }],
    [{ id: ID_B, name: 'Genjutsu' }],
    [{ id: '33333333-3333-4333-8333-333333333333', infrastructure_id: ID_A, status: 'ativa', ...whatsapp }],
    [{ id: '44444444-4444-4444-8444-444444444444', name: 'Claude', cost_monthly: 120, cost_unit: 0 }],
    [
      { module_id: ID_B, id: '44444444-4444-4444-8444-444444444444', name: 'Claude', cost_monthly: 120 },
      { module_id: ID_B, id: '55555555-5555-4555-8555-555555555555', name: 'Higgsfield', cost_monthly: 200 },
    ],
    [{ id: '66666666-6666-4666-8666-666666666666', name: 'Estratégia Clínicas' }],
    [{ id: '77777777-7777-4777-8777-777777777777', strategy_id: '66666666-6666-4666-8666-666666666666', name: 'Oferta SDR', price: 3000 }],
  ];
  const service = createBusinessService({ query: async () => ({ rows: responses.shift() }) });
  const { infrastructures, modules, tools, strategies, offers } = await service.list('dono@teste.com');
  assert.equal(infrastructures[0].margin, 1099.5);
  assert.equal(infrastructures[0].readiness.state, 'incompleta');
  assert.equal(modules[0].tools.length, 2);
  assert.equal(modules[0].total_tool_cost, 320);
  assert.equal(tools.length, 1);
  assert.equal(strategies.length, 1);
  assert.equal(strategies[0].offers.length, 1);
  assert.equal(offers.length, 1);
});

test('valida ferramenta com preços, modelo de precificação e rejeita valores negativos', () => {
  const tool = validateBusiness('tool', {
    name: 'Claude',
    provider: 'Anthropic',
    pricing_model: 'mensal',
    cost_monthly: '120.50',
    cost_unit: '0.0150',
    unit_name: '1k tokens',
  });
  assert.equal(tool.name, 'Claude');
  assert.equal(tool.cost_monthly, 120.5);
  assert.equal(tool.cost_unit, 0.015);
  assert.equal(tool.pricing_model, 'mensal');
  assert.throws(() => validateBusiness('tool', { name: 'X', cost_monthly: -10 }), /Valor mensal inválido/);
  assert.throws(() => validateBusiness('tool', { name: '' }), /Informe um nome/);
  assert.throws(() => validateBusiness('tool', { name: 'X', pricing_model: 'invalido' }), /Campo pricing_model inválido/);
});

test('clone exige nome e usa o dono autenticado', async () => {
  const calls = [];
  const service = createBusinessService({ query: async (sql, args) => { calls.push(args); return { rows: [{ id: ID_B }] }; } });
  await assert.rejects(() => service.clone('dono@teste.com', { id: ID_A, name: '  ' }), /Informe um nome/);
  await assert.rejects(() => service.clone('dono@teste.com', { id: 'x', name: 'Novo' }), /Identificador inválido/);
  const created = await service.clone('dono@teste.com', { id: ID_A, name: ' Cliente Novo ' });
  assert.equal(created.id, ID_B);
  assert.deepEqual(calls.at(-1), [ID_A, 'dono@teste.com', 'Cliente Novo']);
});

test('clone de stack inexistente retorna 404', async () => {
  const service = createBusinessService({ query: async () => ({ rows: [] }) });
  await assert.rejects(() => service.clone('dono@teste.com', { id: ID_A, name: 'Novo' }), (error) => error.statusCode === 404);
});

test('start inicializa ferramentas e módulos com vínculos', async () => {
  const executed = [];
  const service = createBusinessService({
    query: async (sql, args) => {
      executed.push({ sql, args });
      return { rows: [{ id: ID_A }] };
    },
  });
  await service.start('dono@teste.com');
  assert.ok(executed.some((e) => e.sql.includes('aln_business_tools')));
  assert.ok(executed.some((e) => e.sql.includes('aln_business_modules')));
});

test('valida mapa estratégico com nicho, ICP (gatilhos, objeções, crenças), canais e pontos de conversão', () => {
  const s = validateBusiness('strategy', {
    name: 'Escala Clínicas Odonto',
    niche: 'Odontologia Estética',
    icp_description: 'Donos de clínicas com mais de 3 cadeiras faturando acima de 50k',
    buying_triggers: ['Perda de leads no WhatsApp fora do horário comercial', 'Recepção sobrecarregada'],
    objections: ['Já tentei chatbot antes e os pacientes odiaram', 'Muito caro'],
    limiting_beliefs: ['Atendimento humanizado só pessoas podem fazer'],
    communication_channels: ['Instagram Direct', 'WhatsApp', 'Meta Ads'],
    conversion_points: ['Diagnóstico de Atendimento Gratuito', 'Demo ao Vivo'],
    status: 'ativa',
  });
  assert.equal(s.name, 'Escala Clínicas Odonto');
  assert.equal(s.niche, 'Odontologia Estética');
  assert.equal(s.buying_triggers.length, 2);
  assert.equal(s.objections.length, 2);
  assert.equal(s.limiting_beliefs.length, 1);
  assert.equal(s.communication_channels.length, 3);
  assert.equal(s.conversion_points.length, 2);
  assert.equal(s.status, 'ativa');
  assert.throws(() => validateBusiness('strategy', { name: '' }), /Informe um nome/);
});

test('valida oferta como entidade separada com headline, preço, entregáveis e garantia', () => {
  const o = validateBusiness('offer', {
    strategy_id: ID_A,
    name: 'Setup Agente SDR + Mensalidade',
    headline: 'Dobre seus agendamentos no WhatsApp em 14 dias ou receba seu dinheiro de volta',
    price: 3500.0,
    pricing_model: 'setup_mais_mensal',
    deliverables: ['Bot Evolution WhatsApp', 'Integração CRM', 'Suporte VIP'],
    guarantee: 'Garantia condicional de 30 dias',
    bonuses: ['Treinamento do time de vendas'],
    status: 'ativa',
  });
  assert.equal(o.strategy_id, ID_A);
  assert.equal(o.name, 'Setup Agente SDR + Mensalidade');
  assert.equal(o.price, 3500);
  assert.equal(o.pricing_model, 'setup_mais_mensal');
  assert.equal(o.deliverables.length, 3);
  assert.equal(o.bonuses.length, 1);
  assert.throws(() => validateBusiness('offer', { name: 'X', price: -100 }), /Valor da oferta inválido/);
});

test('valida planos em ferramentas e permite associar múltiplos níveis de preço', () => {
  const t = validateBusiness('tool', {
    name: 'Claude',
    provider: 'Anthropic',
    pricing_model: 'mensal',
    cost_monthly: 120.0,
    plans: [
      { name: 'Free', price: 0, billing_cycle: 'mensal', is_active: false },
      { name: 'Pro', price: 120.0, billing_cycle: 'mensal', features: ['5x mais limites', 'Opus e Sonnet'], is_active: true },
      { name: 'Team', price: 180.0, billing_cycle: 'mensal', is_active: false },
    ],
  });
  assert.equal(t.name, 'Claude');
  assert.equal(t.plans.length, 3);
  assert.equal(t.plans[0].name, 'Free');
  assert.equal(t.plans[0].price, 0);
  assert.equal(t.plans[1].name, 'Pro');
  assert.equal(t.plans[1].price, 120);
  assert.equal(t.plans[1].is_active, true);
  assert.equal(t.plans[1].features.length, 2);
  assert.equal(t.plans[2].name, 'Team');
  assert.equal(t.plans[2].price, 180);
});

test('valida agente de IA com funções, métricas de performance (CTR, CPL, ROAS) e contexto', () => {
  const a = validateBusiness('agent', {
    name: 'Agente Criativo',
    role_description: 'Responsável pela ideação, geração e refinamento contínuo de criativos e copys de alta conversão.',
    functions: [
      'Gerar Copies para anuncios e LP',
      'Criar novos criativos',
      'Sugere novos leads magneticos',
      'Variações para testes A/B',
    ],
    performance_metrics: [
      { name: 'CTR', target: '> 2.5%', unit: '%' },
      { name: 'CPL', target: '< R$ 15,00', unit: 'R$' },
      { name: 'ROAS', target: '> 4.0x', unit: 'x' },
    ],
    context_inputs: [
      'Histórico de campanhas Meta Ads com melhor CTR',
      'Público-alvo e dores do ICP mapeado',
      'Exemplos de criativos validados pelo time',
    ],
    status: 'ativo',
  });
  assert.equal(a.name, 'Agente Criativo');
  assert.equal(a.functions.length, 4);
  assert.equal(a.functions[0], 'Gerar Copies para anuncios e LP');
  assert.equal(a.performance_metrics.length, 3);
  assert.equal(a.performance_metrics[0].name, 'CTR');
  assert.equal(a.performance_metrics[1].name, 'CPL');
  assert.equal(a.performance_metrics[2].name, 'ROAS');
  assert.equal(a.context_inputs.length, 3);
  assert.equal(a.status, 'ativo');
});



test('sistema valida metas e caminhos de retorno sem impor distribuição de 100%', () => {
  const stages = [
    { id: 'quente', name: 'Quente', target: 5, basis: 'CRM', transitions: [{ to: 'followup', condition: 'Não comprou' }] },
    { id: 'followup', name: 'Follow-up', transitions: [{ to: 'quente', condition: 'Novo contato' }] },
  ];
  const value = validateBusiness('system', { name: 'Funil', status: 'rascunho', stages });
  assert.equal(value.stages[0].target, 5);
  assert.equal(value.stages[1].transitions[0].to, 'quente');
  for (const target of [-1, 101, 'abc']) {
    assert.throws(() => validateBusiness('system', { name: 'Funil', status: 'rascunho', stages: [{ ...stages[0], target }, stages[1]] }), /Meta/);
  }
  assert.throws(() => validateBusiness('system', { name: 'Funil', status: 'rascunho', stages: [stages[0]] }), /Transição/);
  assert.throws(() => validateBusiness('system', { name: 'Funil', status: 'rascunho', stages: [stages[0], stages[0]] }), /duplicado/);
});

test('sistema impede vincular agente de outro proprietário antes de gravar', async () => {
  const queries = [];
  const service = createBusinessService({ query: async (sql, args) => { queries.push({ sql, args }); return { rows: [] }; } });
  await assert.rejects(service.save('owner@example.com', {
    entity: 'system', name: 'Funil', status: 'rascunho',
    stages: [{ id: 'triagem', name: 'Triagem', agent_id: ID_A, transitions: [] }],
  }), /Agente indisponível/);
  assert.equal(queries.length, 1);
  assert.equal(queries[0].args[0], 'owner@example.com');
});

test('sistema serializa etapas e restringe atualização ao proprietário', async () => {
  const calls = [];
  const service = createBusinessService({ query: async (sql, args) => { calls.push({ sql, args }); return { rows: [{ id: ID_B }] }; } });
  await service.save('owner@example.com', { entity: 'system', id: ID_B, name: 'Funil', status: 'rascunho', stages: [{ id: 'inicio', name: 'Início', transitions: [] }] });
  assert.match(calls[0].sql, /UPDATE aln_business_systems/);
  assert.match(calls[0].sql, /owner_email/);
  assert.equal(JSON.parse(calls[0].args[3])[0].id, 'inicio');
  assert.equal(calls[0].args.at(-1), 'owner@example.com');
});

test('sistema preserva posição visual das etapas e rejeita coordenadas inválidas', () => {
  const input = { name: 'Funil', status: 'rascunho', stages: [{ id: 'inicio', name: 'Início', transitions: [], position: { x: 320.5, y: 460 } }] };
  assert.deepEqual(validateBusiness('system', input).stages[0].position, { x: 320.5, y: 460 });
  for (const position of [{ x: -10001, y: 0 }, { x: Infinity, y: 0 }, { x: 0, y: 10001 }, { x: '3', y: 0 }]) {
    assert.throws(() => validateBusiness('system', { ...input, stages: [{ ...input.stages[0], position }] }), /Posição/);
  }
});

test('sistema aceita etapas à esquerda e acima da origem do mapa', () => {
  const input = { name: 'Funil', status: 'rascunho', stages: [{ id: 'ads', name: 'Meta / Google Ads', transitions: [], position: { x: -320, y: -100 } }] };
  assert.deepEqual(validateBusiness('system', input).stages[0].position, { x: -320, y: -100 });
});

test('infraestrutura exige Mercado → Nicho → Dores → Mecanismo → Oferta', () => {
  const input = { name: 'Academia', environment: 'producao', status: 'planejada', market: 'Saúde', niche: 'Academias independentes', pains: 'Perda de leads', mechanism: 'Triagem e follow-up com IA', offer_definition: 'Pipeline e atendimento por R$ 1500/mês' };
  assert.equal(validateBusiness('infrastructure', input).mechanism, input.mechanism);
  for (const field of ['market', 'niche', 'pains', 'mechanism', 'offer_definition']) {
    assert.throws(() => validateBusiness('infrastructure', { ...input, [field]: '  ' }), /Complete Mercado/);
  }
});

test('valida persona com características, perfil e dores de texto longo sem truncar em 160 caracteres', () => {
  const longText = 'Características detalhadas do perfil: foco em alta performance, rotina agitada e decisão rápida. '.repeat(5).trim();
  assert.ok(longText.length > 250);
  const input = {
    infrastructure_id: ID_A,
    name: 'Gestor de Academia',
    profile: 'Dono de CT com mais de 300 alunos.',
    characteristics: longText,
    mindset_pains: 'Falta de tempo para responder mensagens e alta evasão de alunos.',
    central_problem: 'Processos manuais travando o crescimento.',
    inaction_cost: 'Perda mensal de novos contratos e sobrecarga.',
    desires: 'Liberdade operacional e receita previsível.',
    aspirations: 'Construir uma rede de unidades.',
    transformation: 'De operador afogado a gestor estratégico.',
    language_quotes: 'Não dou conta de responder o WhatsApp.',
    objections: 'Já tentei chatbot antes e os clientes reclamaram.',
    status: 'ativa',
    notes: 'Prioridade alta para piloto.',
  };
  const validated = validateBusiness('persona', input);
  assert.equal(validated.characteristics, longText);
  assert.equal(typeof validated.objections, 'string');
  assert.equal(validated.objections, input.objections);
});

test('salvar persona sem gatilhos, canais, cuidados e nicho não apaga o que já estava gravado', async () => {
  const stored = { triggers: 'Ver leads sem resposta', channels: 'Instagram', communication_care: 'Sem promessa', niche_id: 'niche_1' };
  let update;
  const pool = { query: async (sql, args) => {
    if (sql.startsWith('SELECT triggers,channels,communication_care')) return { rows: [stored] };
    if (sql.startsWith('UPDATE aln_business_personas')) update = args;
    return { rows: [{ id: ID_A }] };
  } };
  await createBusinessService(pool).save('owner@example.com', { entity: 'persona', id: ID_A, infrastructure_id: ID_A, name: 'Rafael', status: 'ativa' });
  for (const value of Object.values(stored)) assert.ok(update.includes(value), value);
});

test('salvar marca sem as palavras de serviço não apaga o que já estava gravado', async () => {
  let update;
  const pool = { query: async (sql, args) => {
    if (sql.startsWith('SELECT service_terms')) return { rows: [{ service_terms: 'visita marcada' }] };
    if (sql.startsWith('UPDATE aln_business_brands')) update = args;
    return { rows: [{ id: ID_A }] };
  } };
  await createBusinessService(pool).save('owner@example.com', { entity: 'brand', id: ID_A, infrastructure_id: ID_A, name: 'ImobGrowth', status: 'ativa' });
  assert.ok(update.includes('visita marcada'));
});

test('valida manuais da infra com textos longos', () => {
  const text = 'Uma regra de atendimento por linha.\n'.repeat(20).trim();
  const values = validateBusiness('manual', { infrastructure_id: ID_A, sales_script: text, support_manual: text });
  assert.equal(values.sales_script, text);
  assert.equal(values.support_manual, text);
  assert.equal(values.legal_checklist, '');
});

test('valida marca com diretrizes de tom e personalidade longas', () => {
  const longTone = 'Tom de voz firme, resolutivo, próximo e profissional. '.repeat(6).trim();
  assert.ok(longTone.length > 250);
  const input = {
    infrastructure_id: ID_A,
    name: 'FlowOS',
    voice_tone: longTone,
    personality: 'Inovador, confiável, transparente e ágil.',
    keywords: 'Autonomia, eficiência, inteligência.',
    avoid_terms: 'Gambiarra, burocracia.',
    master_message: 'Sua operação guiada por agentes de inteligência artificial.',
    commercial_message: 'Implementação rápida com resultados mensuráveis.',
    status: 'ativa',
    notes: 'Identidade visual consolidada.',
  };
  const validated = validateBusiness('brand', input);
  assert.equal(validated.voice_tone, longTone);
});

test('inventário da camada normaliza itens, gera id e converte atributos para texto',()=>{
  const layers=cleanInfrastructureLayers({dados:{items:[{type:' fonte ',name:' CRM Pipedrive ',description:' Leads ',attrs:{origem:'api',volume:1200,ativo:true}},{id:'fixo-1',type:'kpi',name:'CPL',status:'ativo',owner:'Gabriel'}]}});
  const [first,second]=layers.dados.items;
  assert.match(first.id,/^[0-9a-f-]{36}$/);
  assert.deepEqual({...first,id:undefined},{id:undefined,type:'fonte',name:'CRM Pipedrive',description:'Leads',owner:'',status:'planejado',attrs:{origem:'api',volume:'1200',ativo:'true'}});
  assert.deepEqual(second,{id:'fixo-1',type:'kpi',name:'CPL',description:'',owner:'Gabriel',status:'ativo',attrs:{}});
  assert.deepEqual(layers.inteligencia.items,[]);
});
test('inventário da camada rejeita limites, status e atributos inválidos com 400',()=>{
  const item={type:'agente',name:'SDR'};
  const invalid=[
    {items:{}},{items:['x']},{items:[{...item,type:''}]},{items:[{...item,type:'t'.repeat(41)}]},{items:[{...item,name:' '}]},
    {items:[{...item,name:'n'.repeat(161)}]},{items:[{...item,description:'d'.repeat(2001)}]},{items:[{...item,owner:'o'.repeat(161)}]},
    {items:[{...item,status:'feito'}]},{items:[{...item,attrs:[]}]},{items:[{...item,attrs:'x'}]},{items:[{...item,attrs:{a:{b:1}}}]},
    {items:[{...item,attrs:{['k'.repeat(41)]:'v'}}]},{items:[{...item,attrs:{k:'v'.repeat(1001)}}]},
    {items:[{...item,attrs:Object.fromEntries(Array.from({length:21},(_,i)=>[`k${i}`,'v']))}]},
    {items:Array.from({length:201},()=>({...item}))},{items:[{...item,id:'a'},{...item,id:'a'}]},
  ];
  for(const layer of invalid)assert.throws(()=>cleanInfrastructureLayers({inteligencia:layer}),error=>error.statusCode===400,JSON.stringify(layer).slice(0,80));
  assert.equal(cleanInfrastructureLayers({inteligencia:{items:Array.from({length:200},()=>({...item}))}}).inteligencia.items.length,200);
});
test('camada sem items continua válida, mantém regras atuais e o resumo preserva o guia fixo',()=>{
  const layers=cleanInfrastructureLayers({governanca:{status:'definida',plan:'Logs'}});
  assert.deepEqual(layers.governanca,{status:'definida',plan:'Logs',owner:'',evidence:'',items:[]});
  assert.throws(()=>cleanInfrastructureLayers({dados:{status:'implantada',items:[{type:'fonte',name:'CRM'}]}}),/plano/);
  const summary=infrastructureLayerSummary({dados:{items:[{type:'fonte',name:'CRM'}]}});
  const dados=summary.layers.find(layer=>layer.id==='dados');
  assert.deepEqual(dados.items,BUSINESS_LAYERS[0].items);
  assert.equal(dados.inventory[0].name,'CRM');
});
test('saveInfrastructureLayer mescla só a camada pedida e respeita o dono',async()=>{
  const stored={dados:{status:'definida',plan:'CRM',owner:'',evidence:'',items:[{id:'i1',type:'fonte',name:'CRM'}]},governanca:{status:'validada',plan:'Logs',owner:'Ana',evidence:'Relatório',items:[{id:'g1',type:'kpi',name:'CPL'}]}};
  const calls=[];
  const pool={query:async(sql,args)=>{calls.push({sql,args});
    if(sql.startsWith('SELECT layers'))return {rows:args[1]==='dono@teste.com'?[{layers:stored}]:[]};
    return {rows:[{id:args[1]}]};}};
  const service=createBusinessService(pool);
  const result=await service.saveInfrastructureLayer('dono@teste.com',{id:ID_A,layer:'dados',plan:{status:'implantada'},items:[{type:'fonte',name:'WhatsApp',attrs:{numero:5585}}]});
  assert.equal(result.layers.dados.status,'implantada');assert.equal(result.layers.dados.plan,'CRM');
  assert.deepEqual(result.layers.dados.items.map(item=>item.name),['WhatsApp']);
  assert.deepEqual(result.layers.governanca,cleanInfrastructureLayers(stored).governanca);
  assert.equal(result.layers.interface.status,'pendente');
  const update=calls.at(-1);
  assert.match(update.sql,/UPDATE aln_business_infrastructures SET layers=\$1, updated_at=now\(\) WHERE id=\$2 AND owner_email=\$3/);
  assert.deepEqual(JSON.parse(update.args[0]),result.layers);assert.deepEqual(update.args.slice(1),[ID_A,'dono@teste.com']);
  const onlyPlan=await service.saveInfrastructureLayer('dono@teste.com',{id:ID_A,layer:'dados',plan:{plan:'CRM novo'}});
  assert.deepEqual(onlyPlan.layers.dados.items,cleanInfrastructureLayers(stored).dados.items);
  calls.length=0;
  await assert.rejects(()=>service.saveInfrastructureLayer('outro@teste.com',{id:ID_A,layer:'dados',items:[]}),error=>error.statusCode===404);
  assert.ok(calls.every(call=>!call.sql.startsWith('UPDATE')));
  await assert.rejects(()=>service.saveInfrastructureLayer('dono@teste.com',{id:ID_A,layer:'outra'}),error=>error.statusCode===400);
  await assert.rejects(()=>service.saveInfrastructureLayer('dono@teste.com',{id:'x',layer:'dados'}),/Identificador inválido/);
  await assert.rejects(()=>service.saveInfrastructureLayer('dono@teste.com',{id:ID_A,layer:'dados',items:[{type:'',name:'x'}]}),error=>error.statusCode===400);
});
test('saveBusiness de infraestrutura sem items preserva o inventário gravado',async()=>{
  const calls=[];
  const pool={query:async(sql,args)=>{calls.push({sql,args});
    if(sql.startsWith('SELECT layers'))return {rows:[{layers:{dados:{status:'pendente',items:[{id:'i1',type:'fonte',name:'CRM'}]}}}]};
    return {rows:[{id:ID_A}]};}};
  const service=createBusinessService(pool);
  await service.save('dono@teste.com',{entity:'infrastructure',id:ID_A,name:'Infra',environment:'producao',status:'planejada',market:'Serviços',niche:'CT',pains:'Vendas',mechanism:'Infra',offer_definition:'Crescimento',
    architecture:{},commercial:{},primary_kpi:{},layers:{dados:{status:'definida',plan:'CRM'},interface:{status:'pendente'}}});
  const update=calls.find(call=>call.sql.startsWith('UPDATE'));
  const layers=JSON.parse(update.args.find(arg=>typeof arg==='string' && arg.includes('"dados"')));
  assert.deepEqual(layers.dados.items.map(item=>item.id),['i1']);assert.equal(layers.dados.plan,'CRM');
  assert.deepEqual(layers.interface.items,[]);
  calls.length=0;
  await service.save('dono@teste.com',{entity:'infrastructure',id:ID_A,name:'Infra',environment:'producao',status:'planejada',market:'Serviços',niche:'CT',pains:'Vendas',mechanism:'Infra',offer_definition:'Crescimento',
    architecture:{},commercial:{},primary_kpi:{},layers:{dados:{status:'pendente',items:[]}}});
  const explicit=JSON.parse(calls.find(call=>call.sql.startsWith('UPDATE')).args.find(arg=>typeof arg==='string' && arg.includes('"dados"')));
  assert.deepEqual(explicit.dados.items,[]);
});
