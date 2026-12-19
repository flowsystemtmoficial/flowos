import test from 'node:test';
import assert from 'node:assert/strict';
import { isValidCpf, normalizeSupplier } from '../src/grill/suppliers.js';

test('valida CPF pelos dígitos verificadores', () => {
  assert.equal(isValidCpf('529.982.247-25'), true);
  assert.equal(isValidCpf('52998224725'), true);
  assert.equal(isValidCpf('52998224726'), false);
  assert.equal(isValidCpf('11111111111'), false);
  assert.equal(isValidCpf('123'), false);
});

test('normaliza fornecedor com CNPJ, telefone e e-mail', () => {
  const s = normalizeSupplier({
    name: '  Distribuidora   Silva ', document: '11.222.333/0001-81', phone: '(85) 3222-1234',
    email: ' Vendas@Silva.com ', contact: 'João',
  });
  assert.equal(s.name, 'Distribuidora Silva');
  assert.equal(s.document, '11222333000181');
  assert.equal(s.phone, '8532221234');
  assert.equal(s.email, 'vendas@silva.com');
});

test('só o nome é obrigatório', () => {
  assert.deepEqual(normalizeSupplier({ name: 'Padaria' }), { name: 'Padaria', document: '', contact: '', phone: '', email: '', notes: '' });
});

test('rejeita nome vazio e dados inválidos', () => {
  assert.throws(() => normalizeSupplier({ name: ' ' }), /nome/);
  assert.throws(() => normalizeSupplier({ name: 'A', document: '12345' }), /CPF\/CNPJ/);
  assert.throws(() => normalizeSupplier({ name: 'A', document: '11222333000182' }), /CPF\/CNPJ/);
  assert.throws(() => normalizeSupplier({ name: 'A', phone: '123' }), /Telefone/);
  assert.throws(() => normalizeSupplier({ name: 'A', email: 'x@y' }), /E-mail/);
});
