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
  assert.equal(propertyLink({ slug: 'ana', site_enabled: true }, property), 'https://sites.fgaos.com.br/imoveis/ana/casa');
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
