import test from 'node:test';
import assert from 'node:assert/strict';
import { buildDashboard } from '../src/imobgrowth/deals.js';
import { mapPropertyRow, parseNumber } from '../src/imobgrowth/import.js';
import { runImobLeadRedistribution } from '../src/imobgrowth/redistribution.js';

test('planilha: números em formato brasileiro e palavras viram valores do banco', () => {
  assert.equal(parseNumber('R$ 450.000,00'), 450000);
  assert.equal(parseNumber('1.250'), 1250);
  assert.equal(parseNumber('90.5'), 90.5);
  assert.equal(parseNumber(''), undefined);
  const p = mapPropertyRow({ titulo: 'Casa', finalidade: 'Locação', tipo: 'Sítio', preco: '2.500' });
  assert.equal(p.purpose, 'rent');
  assert.equal(p.propertyType, 'farm');
  assert.equal(p.price, 2500);
  assert.throws(() => mapPropertyRow({ titulo: 'x', tipo: 'castelo' }), /Tipo não reconhecido/);
});

test('painel: motivo da perda, mediana de resposta e leads sem resposta', () => {
  const lead = (status, extra) => ({ source: 'form', status, assignedTo: 'a', history: [], tracked: true, responseMinutes: null, ...extra });
  const d = buildDashboard(
    [
      lead('perdido', { lostReason: 'preco', responseMinutes: 10 }),
      lead('perdido', { responseMinutes: 30 }),
      lead('novo'),
      lead('novo', { tracked: false }),
    ],
    [],
    new Map([['a', 'Ana']]),
  );
  assert.deepEqual(d.response, { medianMinutes: 20, answered: 2, unanswered: 1 });
  assert.deepEqual(d.lostReasons, [{ reason: 'preco', count: 1 }, { reason: 'nao_informado', count: 1 }]);
  assert.equal(d.brokers[0].responseMinutes, 20);
});

test('repasse não roda fora do horário comercial', async () => {
  const db = { query: async () => assert.fail('não deveria consultar o banco') };
  // 02:00 em Brasília.
  assert.deepEqual(await runImobLeadRedistribution({ db, now: new Date('2026-12-24T05:00:00Z') }), { moved: 0 });
});
