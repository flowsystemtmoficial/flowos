import test from 'node:test';
process.env.MENTOR_SITE_FETCH = 'off'; // sem rede nos testes
import assert from 'node:assert/strict';
import { buildInfraSnapshot, buildInfraLayers, infraTaskPatterns } from '../src/mentor/infra-context.js';
import { createInfraActions } from '../src/mentor/infra-actions.js';
import { splitHeldActions } from '../src/mentor/action-guard.js';

const OWNER = 'dono@teste.com';
const INFRA = '11111111-1111-4111-8111-111111111111';
const MARKET = '33333333-3333-4333-8333-333333333333';

const fakePool = routes => ({
  calls: [],
  query: async function (sql, params) {
    this.calls.push({ sql: sql.replace(/\s+/g, ' '), params });
    const s = sql.replace(/\s+/g, ' ');
    for (const [needle, rows] of routes) if (s.includes(needle)) return { rows: typeof rows === 'function' ? rows(s, params) : rows };
    return { rows: [] };
  },
});

const alinhamento = () => fakePool([
  ['FROM aln_business_infrastructures i WHERE owner_email=$1 AND system_key', (_s, p) => p[1] === 'growth-restaurante' ? [{ raw: { id: INFRA, name: 'Growth Restaurante' } }] : []],
  ['FROM aln_business_markets m WHERE owner_email=$1 AND system_key', (_s, p) => p[1] === 'growth-restaurante' ? [{ raw: { id: MARKET, name: 'Alimentação e agronegócio', details: { niches_json: '[{"name":"Pizzarias"}]' } } }] : []],
]);

test('growth-restaurante traz a operação do GrillFlow (sem tabelas ig_*) e usa a chave da infra', async () => {
  const snap = await buildInfraSnapshot({ alinhamento: alinhamento(), guardian: fakePool([]) }, OWNER, 'growth-restaurante');
  assert.equal(snap.infraestrutura.name, 'Growth Restaurante');
  assert.equal(snap.infraestrutura.rotaTriforce, '/alinhamento/operacao/infra-ia/growth-restaurante');
  assert.deepEqual(snap.mercado.details.niches_json, [{ name: 'Pizzarias' }]);
  assert.equal(snap.operacaoProduto.resumo.restaurantesTotal, 0);
  assert.equal(snap.operacaoProduto.clientesWhiteLabel, undefined);
  // KPIs, metas e DRE da BU entram no dossiê do Jarvis
  assert.equal(snap.metricasBU.key, 'growth-restaurante');
  assert.equal(snap.metricasBU.kpis.mrr, 0);
  assert.deepEqual(snap.metricasBU.metas, []);
  assert.equal(snap.metricasBU.dre.length, 6);
});

test('chave desconhecida não gera snapshot', async () => {
  assert.equal(await buildInfraSnapshot({ alinhamento: alinhamento() }, OWNER, 'outra-infra'), null);
  assert.deepEqual(await buildInfraLayers({ alinhamento: alinhamento() }, OWNER, 'outra-infra'), []);
});

test('camada do dossiê é limitada à infra pedida', async () => {
  const layers = await buildInfraLayers({ alinhamento: alinhamento(), guardian: fakePool([]) }, OWNER, 'growth-restaurante');
  assert.deepEqual(layers.map(l => l.source), ['triforce:infra_ia_growth_restaurante']);
});

test('tarefas da infra casam por nome, chave e tag', () => {
  assert.deepEqual(infraTaskPatterns('growth-restaurante'), ['%chefgrowth%', '%growth restaurante%', '%growth-restaurante%', '%#growthrestaurante%']);
  assert.ok(infraTaskPatterns('imobgrowth').includes('%corretorlink%'));
});

test('ações da infra: nicho novo entra no mercado da própria infra', async () => {
  const market = { id: MARKET, name: 'Alimentação e agronegócio', status: 'ativo', revision: 0, details: { niches_json: '[{"id":"n1","name":"Pizzarias"}]', pains: '' } };
  const saved = [];
  const pool = {
    query: async (sql, params) => {
      const s = sql.replace(/\s+/g, ' ');
      if (s.includes('SELECT * FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2')) return { rows: params[1] === 'growth-restaurante' ? [market] : [] };
      return { rows: [] };
    },
    connect: async () => ({
      query: async (sql, params) => {
        const s = sql.replace(/\s+/g, ' ');
        if (s.includes('FOR UPDATE')) return { rows: [market] };
        if (s.startsWith('UPDATE aln_business_markets')) { saved.push(JSON.parse(params[1])); return { rows: [{ ...market }] }; }
        return { rows: [] };
      },
      release() {},
    }),
  };
  const actions = createInfraActions(pool);
  const done = await actions.run(OWNER, 'growth-restaurante', 'infra_salvar_nicho', { nome: 'Hamburguerias', descricao: 'Delivery próprio' });
  assert.equal(done.type, 'infra_salvar_nicho');
  assert.equal(done.route, '/alinhamento/operacao/infra-ia/growth-restaurante/nichos');
  const niches = JSON.parse(saved[0].niches_json);
  assert.deepEqual(niches.map(n => n.name), ['Pizzarias', 'Hamburguerias']);
  assert.equal(saved[0].niches, 'Pizzarias, Hamburguerias');
  // chave inválida ou ação desconhecida: nada é executado
  assert.equal(await actions.run(OWNER, 'outra-infra', 'infra_salvar_nicho', { nome: 'X' }), null);
  assert.equal(await actions.run(OWNER, 'growth-restaurante', 'infra_apagar_tudo', {}), null);
  assert.equal(saved.length, 1);
});

const infraPool = () => ({
  query: async (sql, params) => {
    const s = sql.replace(/\s+/g, ' ');
    if (s.includes('FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2')) return { rows: params[1] === 'growth-restaurante' ? [{ id: INFRA, name: 'Growth Restaurante' }] : [] };
    if (s.includes('FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2')) return { rows: [{ id: MARKET, details: {} }] };
    return { rows: [] };
  },
});
const fakeBusiness = data => {
  const saved = [], layers = [];
  return { saved, layers, list: async () => data, save: async (_o, args) => { saved.push(args); return {}; }, saveInfrastructureLayer: async (_o, args) => { layers.push(args); return {}; } };
};

test('persona existente é completada sem apagar os outros campos', async () => {
  const business = fakeBusiness({ personas: [{ id: 'p1', infrastructure_id: INFRA, name: 'Dono de pizzaria', profile: 'perfil antigo', status: 'ativa' }, { id: 'p2', infrastructure_id: 'outra', name: 'Dono de pizzaria' }] });
  const done = await createInfraActions(infraPool(), { business }).run(OWNER, 'growth-restaurante', 'infra_salvar_persona', { nome: 'dono de pizzaria', dores: 'Pedido some no WhatsApp' });
  assert.match(done.label, /atualizada/);
  assert.equal(business.saved[0].id, 'p1');
  assert.equal(business.saved[0].profile, 'perfil antigo');
  assert.equal(business.saved[0].mindset_pains, 'Pedido some no WhatsApp');
  assert.equal(business.saved[0].infrastructure_id, INFRA);
});

test('oferta: atualiza a única da infra, não manda planos e rejeita modelo de preço inválido', async () => {
  const business = fakeBusiness({ offers: [{ id: 'o1', infrastructure_id: INFRA, name: 'Oferta', plans: [{ x: 1 }], status: 'ativa' }] });
  await createInfraActions(infraPool(), { business }).run(OWNER, 'growth-restaurante', 'infra_salvar_oferta', { preco: 297, modeloPreco: 'inventado', headline: 'Mais pedidos' });
  const sent = business.saved[0];
  assert.equal(sent.id, 'o1');
  assert.equal(sent.price, 297);
  assert.equal(sent.headline, 'Mais pedidos');
  assert.equal(sent.pricing_model, undefined);
  assert.equal('plans' in sent, false);
});

test('camada: valida camada e status; sem campos válidos não grava', async () => {
  const business = fakeBusiness({});
  const actions = createInfraActions(infraPool(), { business });
  assert.equal(await actions.run(OWNER, 'growth-restaurante', 'infra_salvar_camada', { camada: 'inexistente', status: 'definida' }), null);
  assert.equal(await actions.run(OWNER, 'growth-restaurante', 'infra_salvar_camada', { camada: 'dados', status: 'qualquer' }), null);
  await actions.run(OWNER, 'growth-restaurante', 'infra_salvar_camada', { camada: 'dados', status: 'definida', plano: 'CRM + WhatsApp' });
  assert.deepEqual(business.layers[0], { id: INFRA, layer: 'dados', plan: { status: 'definida', plan: 'CRM + WhatsApp' } });
});

test('módulo: só conecta módulo do banco da própria infra e não duplica', async () => {
  const business = fakeBusiness({
    modules: [{ id: 'm1', name: 'Atendimento · WhatsApp', product: 'growth-restaurante', layer: 'interface' }, { id: 'm2', name: 'CRM', product: 'imobgrowth' }],
    connections: [],
  });
  const actions = createInfraActions(infraPool(), { business });
  assert.match((await actions.run(OWNER, 'growth-restaurante', 'infra_conectar_modulo', { modulo: 'CRM' })).label, /não existe/);
  assert.equal(business.saved.length, 0);
  await actions.run(OWNER, 'growth-restaurante', 'infra_conectar_modulo', { modulo: 'atendimento · whatsapp', custoMensal: 50 });
  assert.equal(business.saved[0].entity, 'connection');
  assert.equal(business.saved[0].module_id, 'm1');
  assert.equal(business.saved[0].monthly_cost, 50);
  business.list = async () => ({ modules: [{ id: 'm1', name: 'X', product: 'growth-restaurante' }], connections: [{ infrastructure_id: INFRA, module_id: 'm1' }] });
  assert.match((await actions.run(OWNER, 'growth-restaurante', 'infra_conectar_modulo', { modulo: 'X' })).label, /já conectado/);
  assert.equal(business.saved.length, 1);
});

const fakeCosts = (current = []) => {
  const created = [];
  return { created, list: async () => current, create: async (_req, args) => { created.push(args); return {}; } };
};

test('custo cadastrado: cria na infra atual, filtra o rateio e não duplica', async () => {
  const costs = fakeCosts([{ nome: 'VPS' }]);
  const actions = createInfraActions(infraPool(), { costs });
  const done = await actions.run(OWNER, 'growth-restaurante', 'infra_adicionar_custo', { nome: 'Gemini', valor: '97,90', categoria: 'ia / apis', saas: ['imobgrowth', 'inventado'] });
  assert.match(done.label, /adicionado/);
  assert.deepEqual(costs.created[0], {
    platform: 'growth-restaurante', platforms: ['growth-restaurante', 'imobgrowth'], nome: 'Gemini', valor: 97.9,
    recorrencia: 'mensal', categoria: 'IA / APIs', observacoes: null,
  });
  assert.match((await actions.run(OWNER, 'growth-restaurante', 'infra_adicionar_custo', { nome: 'vps', valor: 10 })).label, /Já existe/);
  await assert.rejects(actions.run(OWNER, 'growth-restaurante', 'infra_adicionar_custo', { nome: 'X', valor: 0 }), /maior que zero/);
  assert.equal(costs.created.length, 1);
});

test('custo por cliente: vai para o nicho em foco e mantém os itens que já existem', async () => {
  const market = { id: MARKET, name: 'Mercado', status: 'ativo', revision: 0, details: { niches_json: JSON.stringify([{ id: 'n1', name: 'Autônomos' }, { id: 'n2', name: 'Corretores', status: 'foco', costs: [{ id: 'c1', name: 'Suporte', amount: 10 }] }]) } };
  const saved = [];
  const pool = {
    query: async sql => ({ rows: sql.replace(/\s+/g, ' ').includes('SELECT * FROM aln_business_markets') ? [market] : [] }),
    connect: async () => ({
      query: async (sql, params) => {
        const s = sql.replace(/\s+/g, ' ');
        if (s.includes('FOR UPDATE')) return { rows: [market] };
        if (s.startsWith('UPDATE aln_business_markets')) { saved.push(JSON.parse(params[1])); return { rows: [{ ...market }] }; }
        return { rows: [] };
      },
      release() {},
    }),
  };
  const done = await createInfraActions(pool).run(OWNER, 'growth-restaurante', 'infra_adicionar_custo_cliente', { nome: 'Hospedagem', valor: 8 });
  assert.match(done.label, /Corretores/);
  const corretores = JSON.parse(saved[0].niches_json).find(n => n.name === 'Corretores');
  assert.deepEqual(corretores.costs.map(c => c.name), ['Suporte', 'Hospedagem']);
  assert.equal(corretores.costs[1].recurrence, 'mensal');
});

test('custos só executam com "sim" ou o botão de confirmação', () => {
  const action = { type: 'infra_adicionar_custo' };
  assert.equal(splitHeldActions('cadastre um custo de R$ 20', [action]).held.length, 1);
  assert.equal(splitHeldActions('Confirmo. Execute agora as ações que você deixou pendentes: infra_adicionar_custo.', [action]).held.length, 0);
  assert.equal(splitHeldActions('sim', [action]).held.length, 0);
});
