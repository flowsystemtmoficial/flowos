import test from 'node:test';
import assert from 'node:assert/strict';
import { movementCounts, normalizeMovementFilter } from '../src/grill/stock_movements.js';

test('filtro: período obrigatório, demais opcionais', () => {
  assert.deepEqual(normalizeMovementFilter({ from: '2026-12-01', to: '2026-12-31' }),
    { from: '2026-12-01', to: '2026-12-31', kind: 'todos', type: null, search: null });
  assert.deepEqual(normalizeMovementFilter({ from: '2026-12-01', to: '2026-12-31', kind: 'Produto', type: ' Saida ', search: ' pic ' }),
    { from: '2026-12-01', to: '2026-12-31', kind: 'produto', type: 'saida', search: 'pic' });
  assert.throws(() => normalizeMovementFilter({ from: '2026-12-31', to: '2026-12-01' }));
  assert.throws(() => normalizeMovementFilter({ from: '2026-12-01', to: '2026-12-31', kind: 'x' }), /Tipo/);
});

test('contagem de entradas e saídas', () => {
  assert.deepEqual(movementCounts([{ quantity: 2 }, { quantity: '-1' }, { quantity: -3 }, { quantity: 0 }]), { entries: 1, exits: 2 });
});
