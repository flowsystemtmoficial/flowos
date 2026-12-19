import test from 'node:test';
import assert from 'node:assert/strict';
import {
  composeAddress,
  legacyAddressList,
  normalizeAddresses,
  normalizeCustomerInput,
} from '../src/grill/customer_rules.js';

const flores = { street: 'Rua das Flores', number: '120', neighborhood: 'Centro', city: 'Canoas' };

test('composeAddress monta o texto sem partes vazias', () => {
  assert.equal(composeAddress(flores), 'Rua das Flores, 120 - Centro - Canoas');
  assert.equal(composeAddress({ ...flores, complement: 'apto 3' }), 'Rua das Flores, 120 - apto 3 - Centro - Canoas');
  assert.equal(composeAddress(null), '');
});

test('normalizeAddresses descarta sem rua, repetidos e valores inválidos', () => {
  const out = normalizeAddresses([flores, { ...flores }, { number: '5' }, 'x', null, { street: '  Av. B  ' }]);
  assert.equal(out.length, 2);
  assert.equal(out[1].street, 'Av. B');
  assert.deepEqual(normalizeAddresses('nada'), []);
});

test('normalizeAddresses limita a quantidade', () => {
  const many = Array.from({ length: 40 }, (_, i) => ({ street: `Rua ${i}` }));
  assert.equal(normalizeAddresses(many).length, 20);
});

test('legacyAddressList usa a lista ou o texto antigo', () => {
  assert.equal(legacyAddressList({ addresses: [flores], address: 'velho' })[0].street, 'Rua das Flores');
  const legacy = legacyAddressList({ addresses: [], address: 'Rua Velha, 10 - Centro' });
  assert.equal(legacy.length, 1);
  assert.equal(composeAddress(legacy[0]), 'Rua Velha, 10 - Centro');
  assert.deepEqual(legacyAddressList({ addresses: [], address: '' }), []);
});

test('normalizeCustomerInput exige nome e grava o texto do endereço principal', () => {
  assert.throws(() => normalizeCustomerInput({ name: '  ' }), /nome/i);
  const c = normalizeCustomerInput({ name: ' Ana ', phone: '51 9', addresses: [flores], document: '123', notes: ' Muito molho! ' });
  assert.equal(c.name, 'Ana');
  assert.equal(c.address, 'Rua das Flores, 120 - Centro - Canoas');
  assert.equal(c.notes, 'Muito molho!');
  assert.equal(c.document, '123');
  assert.equal(c.email, null);
});

test('normalizeCustomerInput aceita app antigo que manda só address em texto', () => {
  const c = normalizeCustomerInput({ name: 'Bia', address: 'Rua X, 1' });
  assert.equal(c.addresses.length, 1);
  assert.equal(c.address, 'Rua X, 1');
  assert.deepEqual(normalizeCustomerInput({ name: 'Bia' }).addresses, []);
  assert.equal(normalizeCustomerInput({ name: 'Bia' }).address, null);
});
