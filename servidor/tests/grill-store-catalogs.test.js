import test from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_SALE_STATUSES, normalizeCancelReason, normalizeCancelReasonText, normalizeHexColor, normalizeSaleStatus, normalizeShift, normalizeTime,
} from '../src/grill/store_catalogs.js';

test('motivo de cancelamento: limpa espaços e exige nome', () => {
  assert.deepEqual(normalizeCancelReason({ name: '  Erro   de lançamento ' }), { name: 'Erro de lançamento' });
  assert.throws(() => normalizeCancelReason({ name: '  ' }), /obrigatório/);
  assert.throws(() => normalizeCancelReason({ name: 'x'.repeat(61) }), /no máximo/);
});

test('status da venda: cor hexadecimal válida ou padrão', () => {
  assert.equal(normalizeHexColor('#abc123'), '#ABC123');
  assert.equal(normalizeHexColor('vermelho'), '#6B7280');
  assert.deepEqual(normalizeSaleStatus({ name: 'Em preparo', color: '#f59e0b' }), { name: 'Em preparo', color: '#F59E0B' });
  assert.equal(DEFAULT_SALE_STATUSES.length, 3);
});

test('turno: horários HH:MM', () => {
  assert.equal(normalizeTime('9:05', 'Horário'), '09:05');
  assert.throws(() => normalizeTime('25:00', 'Horário'), /inválido/);
  assert.deepEqual(normalizeShift({ name: 'Almoço', startTime: '11:00', endTime: '15:00' }),
    { name: 'Almoço', startTime: '11:00', endTime: '15:00' });
  assert.throws(() => normalizeShift({ name: 'X', startTime: '11:00' }), /final/);
});

test('motivo do cancelamento de mesa: opcional e limitado', () => {
  assert.equal(normalizeCancelReasonText('  Desistência   do cliente '), 'Desistência do cliente');
  assert.equal(normalizeCancelReasonText('   '), null);
  assert.equal(normalizeCancelReasonText(undefined), null);
  assert.equal(normalizeCancelReasonText(42), null);
  assert.equal(normalizeCancelReasonText('x'.repeat(300)).length, 200);
});
