import test from 'node:test';
import assert from 'node:assert/strict';
import { sanitizarFluxos, sanitizarContexto, sanitizarPreset } from '../src/ai/tri_router.js';

const flows = sanitizarFluxos([
  { id: 'saida', title: 'Saída', description: 'x', fields: [
    { key: 'descricao', type: 'text' },
    { key: 'valor', type: 'number' },
    { key: 'pago', type: 'choice', options: ['sim', 'nao'] },
  ] },
  { id: '', title: 'sem id' },
]);

test('sanitizarFluxos descarta fluxos inválidos e mantém campos', () => {
  assert.equal(flows.length, 1);
  assert.equal(flows[0].fields.length, 3);
});

test('sanitizarPreset descarta chaves fora da lista e coage tipos', () => {
  const p = sanitizarPreset({ descricao: ' Almoço ', valor: '50,5', pago: 'talvez', hack: 'x', __proto__: { y: 1 } }, flows[0]);
  assert.deepEqual(p, { descricao: 'Almoço', valor: 50.5 });
});

test('sanitizarPreset aceita choice válida e rejeita número negativo', () => {
  assert.deepEqual(sanitizarPreset({ pago: 'sim', valor: -3 }, flows[0]), { pago: 'sim' });
});

test('sanitizarPreset sem fluxo retorna vazio', () => {
  assert.deepEqual(sanitizarPreset({ valor: 1 }, undefined), {});
});

test('sanitizarContexto limita histórico a 4 mensagens e trunca texto', () => {
  const c = sanitizarContexto({ route: '/x', history: Array.from({ length: 9 }, (_, i) => ({ from: 'bot', text: 'a'.repeat(500) + i })) });
  assert.equal(c.history.length, 4);
  assert.equal(c.history[0].text.length, 300);
});
