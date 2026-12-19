import test from 'node:test';
import assert from 'node:assert/strict';
import { isValidCnpj, normalizeFiscalProfile } from '../src/grill/fiscal_profile.js';

test('valida CNPJ pelos dígitos verificadores', () => {
  assert.equal(isValidCnpj('11.222.333/0001-81'), true);
  assert.equal(isValidCnpj('11222333000181'), true);
  assert.equal(isValidCnpj('11.222.333/0001-82'), false);
  assert.equal(isValidCnpj('00000000000000'), false);
  assert.equal(isValidCnpj('123'), false);
  assert.equal(isValidCnpj(''), false);
});

test('normaliza o cadastro fiscal', () => {
  const p = normalizeFiscalProfile({
    legalName: '  Braga  Alimentos LTDA ', cnpj: '11.222.333/0001-81', stateRegistration: 'isento',
    taxRegime: 'Simples', state: 'ce', zip: '62600-000',
  });
  assert.equal(p.legalName, 'Braga Alimentos LTDA');
  assert.equal(p.cnpj, '11222333000181');
  assert.equal(p.stateRegistration, 'ISENTO');
  assert.equal(p.taxRegime, 'simples');
  assert.equal(p.state, 'CE');
  assert.equal(p.zip, '62600000');
});

test('rejeita razão social vazia, CNPJ, regime, IE, UF e CEP inválidos', () => {
  const ok = { legalName: 'A', cnpj: '11222333000181' };
  assert.throws(() => normalizeFiscalProfile({ ...ok, legalName: ' ' }), /razão social/);
  assert.throws(() => normalizeFiscalProfile({ ...ok, cnpj: '11222333000182' }), /CNPJ/);
  assert.throws(() => normalizeFiscalProfile({ ...ok, taxRegime: 'xpto' }), /Regime/);
  assert.throws(() => normalizeFiscalProfile({ ...ok, stateRegistration: 'abc' }), /Inscrição estadual/);
  assert.throws(() => normalizeFiscalProfile({ ...ok, state: 'CEA' }), /UF/);
  assert.throws(() => normalizeFiscalProfile({ ...ok, zip: '12' }), /CEP/);
});
