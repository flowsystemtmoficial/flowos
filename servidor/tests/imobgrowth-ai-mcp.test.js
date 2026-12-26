import test from 'node:test';
import assert from 'node:assert/strict';

import { assistantInPlan, greetingText, parsedProperty, propertyLink } from '../src/imobgrowth/ai.js';
import { createImobMcp } from '../src/imobgrowth/mcp.js';
import { normalizeEvent } from '../src/communications/policies.js';
import { sendingDecision } from '../src/communications/sending-policy.js';

test('cadastro por IA descarta campo inválido e nunca aceita status, destaque ou fotos', () => {
  const fields = parsedProperty({
    title: ' Casa no centro ', purpose: 'venda', propertyType: 'house', price: '350000', bedrooms: 3.4,
    iptu: 'não informado', zipCode: '123', state: 'ce', status: 'sold', featured: true, photoUrls: ['https://x/y.jpg'],
    city: { nome: 'Itapipoca' },
  });
  assert.deepEqual(fields, { title: 'Casa no centro', propertyType: 'house', price: 350000, bedrooms: 3, state: 'CE' });
});

test('assistente só para plano que inclui a linha', async () => {
  const check = (items, planId = 'pro') => assistantInPlan({
    query: async () => ({ rows: [{ published: { rows: [{ id: 'ia', label: 'IA' }], plans: [{ id: 'pro', items }] } }] }),
  }, { plan_id: planId });
  assert.equal(await check({ ia: true }), true);
  assert.equal(await check({ ia: '300 usos' }), true);
  assert.equal(await check({ ia: 'Como adicional' }), false);
  assert.equal(await check({}), false);
  assert.equal(await check({ ia: true }, null), false);
});

test('link só para imóvel visível no site', () => {
  const property = { slug: 'casa', status: 'available', pending_approval: false };
  assert.equal(propertyLink({ slug: 'ana', site_enabled: true }, property), 'https://imobgrowthos.com.br/imoveis/ana/casa');
  assert.equal(propertyLink({ slug: 'ana', site_enabled: true, custom_domain: 'ana.com' }, property), 'https://ana.com/casa');
  assert.equal(propertyLink({ slug: 'ana', site_enabled: false }, property), null);
  assert.equal(propertyLink({ slug: 'ana', site_enabled: true }, { ...property, status: 'sold' }), null);
});

test('primeira mensagem não usa telefone como nome e oferece saída', () => {
  const text = greetingText({ name: 'Imob' }, { name: '85999990000' }, null);
  assert.ok(text.startsWith('Olá!'));
  assert.match(text, /PARAR/);
});

test('primeira mensagem passa pela política de envio; resposta comum sem contato recente não', () => {
  const now = new Date();
  assert.equal(sendingDecision({ inboundAt: null, daily: 0, hourly: 0, failures: 0 }, now), 'expired');
  assert.equal(sendingDecision({ inboundAt: now, daily: 0, hourly: 0, failures: 0 }, now), 'send');
});

test('áudio recebido guarda a referência para download', () => {
  const event = normalizeEvent({
    event: 'messages.upsert',
    data: { key: { id: 'a1', remoteJid: '5585999990000@s.whatsapp.net' }, message: { audioMessage: { url: 'u', mimetype: 'audio/ogg' } } },
  });
  assert.equal(event.kind, 'audio');
  assert.equal(event.media.message.audioMessage.url, 'u');
});

test('consultas de equipe, origem e imóveis sem visita filtram pelo tenant e não expõem cliente', async () => {
  const tenants = [];
  const db = {
    query: async (sql, params) => {
      tenants.push(params[0]);
      if (sql.includes('FROM ig_members')) return { rows: [{ user_id: 'u1', name: 'João' }] };
      if (sql.includes('FROM ig_proposals')) {
        return { rows: [{ assigned_to: 'u1', amount: 100000, commission_percent: 5, broker_percent: 40 }] };
      }
      if (sql.includes('FROM ig_properties')) return { rows: [{ title: 'Casa', leads: 2 }] };
      return { rows: [{ source: 'form', status: 'fechado', assigned_to: 'u1', history: [] }] };
    },
  };
  const mcp = createImobMcp({ db, getImobTenant: async () => ({}), ensureSchema: async () => {} });
  const team = await mcp.callTool({ id: 't1' }, 'desempenho_corretores', {});
  assert.equal(team.periodo_dias, 180);
  assert.equal(team.corretores[0].corretor, 'João');
  assert.equal(team.corretores[0].conversao_percentual, 100);
  assert.equal(team.corretores[0].vgv, 100000);
  const sources = await mcp.callTool({ id: 't1' }, 'origem_vendas', { periodo_dias: 9999 });
  assert.equal(sources.periodo_dias, 365);
  assert.deepEqual(sources.origens, [{ origem: 'form', leads: 1, fechados: 1, conversao_percentual: 100 }]);
  assert.deepEqual(await mcp.callTool({ id: 't1' }, 'imoveis_sem_visita', {}), [{ title: 'Casa', leads: 2 }]);
  assert.ok(tenants.every((id) => id === 't1'));
});

test('MCP filtra pelo tenant e não devolve sobrenome nem contato', async () => {
  const seen = [];
  const db = {
    query: async (sql, params) => {
      seen.push(params[0]);
      return { rows: [{ kind: 'visit', title: 'Ligar 85 99999-0000', due_at: 'x', name: 'Maria Souza', broker: 'João' }] };
    },
  };
  const mcp = createImobMcp({ db, getImobTenant: async () => ({}), ensureSchema: async () => {} });
  const [item] = await mcp.callTool({ id: 't1' }, 'agenda', {});
  assert.deepEqual(seen, ['t1']);
  assert.equal(item.cliente, 'Maria');
  assert.ok(!item.titulo.includes('99999'));
  await assert.rejects(mcp.callTool({ id: 't1' }, 'constructor'), /desconhecida/);
});
