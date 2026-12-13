import test from 'node:test';
import assert from 'node:assert/strict';
import {
  normalizarTraco,
  normalizarTracos,
  normalizarFundo,
  MAX_TRACOS,
} from '../src/routes/cerebro_cadernos_helpers.js';

test('normalizarTraco aceita traço válido e arredonda pontos', () => {
  const t = normalizarTraco({ c: '#FF0000', w: 3, k: 'marca', p: [0.123456, 0.5, 0.2, 0.6] });
  assert.deepEqual(t, { c: '#FF0000', w: 3, k: 'marca', p: [0.1235, 0.5, 0.2, 0.6] });
});

test('normalizarTraco aplica padrões e descarta o que não serve', () => {
  const t = normalizarTraco({ c: 'vermelho', w: 999, k: 'x', p: [0.1, 0.1, 0.2] });
  assert.equal(t.c, '#F5F5F5');
  assert.equal(t.k, 'caneta');
  assert.equal(t.w, 60);
  assert.equal(t.p.length, 2); // ponto ímpar sobrando é cortado
  assert.equal(normalizarTraco({ p: [0.1] }), null);
  assert.equal(normalizarTraco({ p: [0.1, 'a'] }), null);
  assert.equal(normalizarTraco(null), null);
});

test('normalizarTracos filtra inválidos e respeita limites', () => {
  assert.deepEqual(normalizarTracos(undefined), []);
  assert.equal(normalizarTracos([{ p: [0, 0, 1, 1] }, { p: [] }]).length, 1);
  assert.throws(() => normalizarTracos('x'), /inválidos/);
  const muitos = Array.from({ length: MAX_TRACOS + 1 }, () => ({ p: [0, 0] }));
  assert.throws(() => normalizarTracos(muitos), /traços demais/);
});

test('normalizarFundo usa o padrão para valores desconhecidos', () => {
  assert.equal(normalizarFundo('quadriculado'), 'quadriculado');
  assert.equal(normalizarFundo('xyz'), 'pautado');
  assert.equal(normalizarFundo(undefined, 'liso'), 'liso');
});
