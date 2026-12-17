import test from 'node:test';
import assert from 'node:assert/strict';
import {
  fechamentoLiberado,
  horaLocal,
  podeFecharDia,
  sequenciaFechamentos,
} from '../src/routes/alinhamento_fechamento_regras.js';

// São Paulo = UTC-3 (sem horário de verão).
const as = (hhmmUtc) => new Date(`2026-12-17T${hhmmUtc}:00Z`);

test('fechamento de hoje abre às 20h de São Paulo', () => {
  assert.equal(horaLocal(as('22:59')), 19);
  assert.equal(fechamentoLiberado(as('22:59')), false); // 19:59
  assert.equal(fechamentoLiberado(as('23:00')), true); // 20:00
  assert.equal(fechamentoLiberado(as('02:30')), true); // 23:30 do dia anterior em SP
  assert.equal(fechamentoLiberado(as('03:00')), false); // 00:00 SP
});

test('podeFecharDia: passado sempre, futuro nunca, hoje só após 20h', () => {
  assert.equal(podeFecharDia('2026-12-16', '2026-12-17', as('13:00')), true);
  assert.equal(podeFecharDia('2026-12-18', '2026-12-17', as('23:30')), false);
  assert.equal(podeFecharDia('2026-12-17', '2026-12-17', as('13:00')), false);
  assert.equal(podeFecharDia('2026-12-17', '2026-12-17', as('23:30')), true);
});

test('sequenciaFechamentos conta dias seguidos até hoje ou ontem', () => {
  const dias = ['2026-12-10', '2026-12-11', '2026-12-12', '2026-12-15', '2026-12-16'];
  assert.deepEqual(sequenciaFechamentos(dias, '2026-12-17'), { atual: 2, melhor: 3 });
  assert.deepEqual(sequenciaFechamentos(dias, '2026-12-19'), { atual: 0, melhor: 3 });
  assert.deepEqual(sequenciaFechamentos([], '2026-12-17'), { atual: 0, melhor: 0 });
});
