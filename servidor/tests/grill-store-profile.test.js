import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeStoreProfile } from '../src/grill/store_profile.js';

test('normaliza e limpa os campos', () => {
  const p = normalizeStoreProfile({
    name: '  Braga   Grill ', phone: '(85) 99999-1234', email: ' Contato@Braga.com ', instagram: '@bragagrill',
    state: 'ce', zip: '62.600-000', city: 'Itapipoca',
  });
  assert.equal(p.name, 'Braga Grill');
  assert.equal(p.phone, '85999991234');
  assert.equal(p.email, 'contato@braga.com');
  assert.equal(p.instagram, 'bragagrill');
  assert.equal(p.state, 'CE');
  assert.equal(p.zip, '62600000');
  assert.equal(p.whatsapp, '');
});

test('exige o nome da loja', () => {
  assert.throws(() => normalizeStoreProfile({ name: '  ' }), /nome da loja/);
});

test('rejeita telefone, e-mail, UF e CEP inválidos', () => {
  assert.throws(() => normalizeStoreProfile({ name: 'A', phone: '123' }), /Telefone/);
  assert.throws(() => normalizeStoreProfile({ name: 'A', email: 'x@y' }), /E-mail/);
  assert.throws(() => normalizeStoreProfile({ name: 'A', state: 'CEA' }), /UF/);
  assert.throws(() => normalizeStoreProfile({ name: 'A', zip: '123' }), /CEP/);
});

test('rejeita textos longos demais', () => {
  assert.throws(() => normalizeStoreProfile({ name: 'x'.repeat(101) }));
});
