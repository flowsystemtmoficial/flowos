import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeBankAccount } from '../src/grill/bank_accounts.js';

test('normalizeBankAccount limpa o nome e aceita ícone conhecido', () => {
  assert.deepEqual(normalizeBankAccount({ name: '  Banco   do Brasil ', icon: 'BANCO' }), { name: 'Banco do Brasil', icon: 'banco' });
});

test('normalizeBankAccount usa ícone banco quando desconhecido', () => {
  assert.equal(normalizeBankAccount({ name: 'Itaú', icon: 'xyz' }).icon, 'banco');
});

test('normalizeBankAccount recusa nome vazio ou longo demais', () => {
  assert.throws(() => normalizeBankAccount({ name: '  ' }), /nome/i);
  assert.throws(() => normalizeBankAccount({ name: 'a'.repeat(61) }), /60/);
});
