import test from 'node:test';
import assert from 'node:assert/strict';
import { buildMentorContext } from '../src/mentor/context.js';
import { ecosystemPortfolio, ECOSYSTEM_PORTFOLIO_SOURCE } from '../src/mentor/portfolio.js';

test('portfólio diz que o GrillFlow já é um PDV e não traz dados de clientes', () => {
  const grill = ecosystemPortfolio().produtos.find(p => p.nome.startsWith('GrillFlow'));
  assert.match(grill.oQueFaz, /PDV/);
  assert.ok(grill.lacunasAConfirmar.some(l => /NFC-e/.test(l)));
  assert.ok(!/@|cpf|cnpj/i.test(JSON.stringify(ecosystemPortfolio())));
});

test('Jarvis travado numa infra recebe o portfólio; o chat geral não', async () => {
  const withInfra = await buildMentorContext({}, 'dono@teste.com', 'Quero oferecer um PDV', 'business', [], { infraKey: 'growth-restaurante' });
  const record = withInfra.records.find(r => r.source === ECOSYSTEM_PORTFOLIO_SOURCE);
  assert.ok(record, 'registro do portfólio ausente');
  assert.match(JSON.stringify(record.data), /GrillFlow/);
  const general = await buildMentorContext({}, 'dono@teste.com', 'Quero oferecer um PDV', 'business', [], {});
  assert.ok(!general.records.some(r => r.source === ECOSYSTEM_PORTFOLIO_SOURCE));
});
