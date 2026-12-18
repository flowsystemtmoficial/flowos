import test from 'node:test';
import assert from 'node:assert/strict';
import { analisarSono, hhmm, minutosHora, rotuloScore, sleepScore } from '../src/routes/alinhamento_sono_estrategico.js';

const noite = (dia, horas, extra = {}) => ({
  dia,
  diaSemana: 'Segunda',
  registrado: true,
  horasSono: horas,
  ciclosSono: Math.round((horas / 1.5) * 10) / 10,
  statusSono: '🟢',
  horaDormi: '23:00',
  horaAcordei: '07:00',
  scoreDia: 70,
  tempoProdutivo: 240,
  ...extra,
});

test('minutosHora trata madrugada como continuação da noite', () => {
  assert.equal(minutosHora('01:00', true), 25 * 60);
  assert.equal(minutosHora('23:00', true), 23 * 60);
  assert.equal(minutosHora('07:30'), 450);
  assert.equal(minutosHora(null), null);
  assert.equal(hhmm(25 * 60), '01:00');
});

test('sleepScore pesa duração, regularidade, meta e ciclos', () => {
  assert.equal(sleepScore({ media7: 8, meta: 8, regularidadeMin: 10, pctNaMeta: 100, ciclosMedio: 5.3 }), 100);
  assert.equal(sleepScore({ media7: null, meta: 8, regularidadeMin: null, pctNaMeta: null, ciclosMedio: null }), null);
  const ruim = sleepScore({ media7: 4, meta: 8, regularidadeMin: 120, pctNaMeta: 0, ciclosMedio: 2.5 });
  assert.ok(ruim < 30);
  assert.equal(rotuloScore(90), 'Sono de elite');
  assert.equal(rotuloScore(null), 'Sem dados');
});

test('dívida acumulada soma meta − dormido e vira crédito quando negativa', () => {
  const dias = [noite('2026-12-10', 6), noite('2026-12-11', 7), noite('2026-12-12', 9)];
  const r = analisarSono(dias, 8, '2026-12-06');
  assert.deepEqual(r.serie.map((s) => s.divida), [2, 3, 2]);
  assert.equal(r.dividaTotal, 2);
  assert.equal(r.dividaSemana, 2);
  assert.equal(r.noitesRegistradas, 3);
});

test('horário ideal de deitar usa ciclos de 90 min e 15 min de latência', () => {
  const r = analisarSono([noite('2026-12-10', 8)], 8, '2026-12-06');
  // acordar 07:00, meta 8h ≈ 5 ciclos (450 min) + 15 min → 23:15
  assert.equal(r.ciclosAlvo, 5);
  assert.equal(r.deitarIdeal, '23:15');
});

test('correlação gera insight quando noites boas rendem mais', () => {
  const dias = [
    noite('2026-12-01', 8, { scoreDia: 90, tempoProdutivo: 300 }),
    noite('2026-12-02', 8, { scoreDia: 88, tempoProdutivo: 280 }),
    noite('2026-12-03', 5, { scoreDia: 50, tempoProdutivo: 120 }),
    noite('2026-12-04', 5, { scoreDia: 55, tempoProdutivo: 130 }),
  ];
  const r = analisarSono(dias, 8, '2026-11-28');
  assert.equal(r.correlacao.bom.n, 2);
  assert.equal(r.correlacao.ruim.n, 2);
  assert.ok(r.correlacao.insights.length >= 2);
});

test('sem noites registradas não quebra', () => {
  const r = analisarSono([{ dia: '2026-12-10', diaSemana: 'Quinta', registrado: false, horasSono: null }], 8, '2026-12-06');
  assert.equal(r.score, null);
  assert.equal(r.serie.length, 0);
  assert.equal(r.deitarIdeal, null);
  assert.equal(r.heatmap.length, 1);
});
