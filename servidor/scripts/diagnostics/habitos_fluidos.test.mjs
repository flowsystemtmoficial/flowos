import test from 'node:test';
import assert from 'node:assert/strict';
import { alertaRetomada } from '../../src/routes/habitos_fluidos.js';

const diario = { diaria: true, ativo: true, created_at: '2026-10-01', frequencia_semanal: 7 };
test('retomada após falha e dispensa após registro completo ou mini', () => {
  assert.match(alertaRetomada(diario, ['2026-10-06'], '2026-10-08'), /Não falhe duas vezes/);
  assert.equal(alertaRetomada(diario, ['2026-10-07'], '2026-10-08'), null);
  assert.equal(alertaRetomada(diario, ['2026-10-08'], '2026-10-08'), null);
});
test('agenda fixa pula folgas e considera o último dia previsto', () => {
  const agenda = { ...diario, dias_fixos: '0,2,4' };
  assert.equal(alertaRetomada(agenda, [], '2026-10-08'), null);
  assert.equal(alertaRetomada(agenda, ['2026-10-07'], '2026-10-09'), null);
  assert.match(alertaRetomada(agenda, [], '2026-10-09'), /último dia previsto/);
});
test('não cobra antes da criação, hábitos pausados ou tarefas únicas', () => {
  assert.equal(alertaRetomada({ ...diario, created_at: '2026-10-08' }, [], '2026-10-08'), null);
  assert.equal(alertaRetomada({ ...diario, ativo: false }, [], '2026-10-08'), null);
  assert.equal(alertaRetomada({ ...diario, diaria: false }, [], '2026-10-08'), null);
});
test('anti-hábito não interpreta ausência de registro como recaída', () => {
  assert.match(alertaRetomada({ ...diario, mau_habito: true }, [], '2026-10-08'), /sem registro de dia limpo/);
});
test('frequência flexível compara metas semanais, sem inventar dias fixos', () => {
  const flexivel = { ...diario, created_at: '2026-09-01', frequencia_semanal: 3 };
  assert.equal(alertaRetomada(flexivel, ['2026-09-28', '2026-09-30', '2026-10-02'], '2026-10-08'), null);
  assert.match(alertaRetomada(flexivel, ['2026-09-28'], '2026-10-08'), /semana passada/);
  assert.equal(alertaRetomada(flexivel, ['2026-10-05', '2026-10-06', '2026-10-07'], '2026-10-08'), null);
  assert.equal(alertaRetomada({ ...flexivel, created_at: '2026-10-01' }, [], '2026-10-08'), null);
});
