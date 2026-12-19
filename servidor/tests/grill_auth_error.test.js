import test from 'node:test';
import assert from 'node:assert/strict';
import { unauthorizedError } from '../src/grill/auth_error.js';

test('unauthorizedError devolve Error com statusCode 401', () => {
  const err = unauthorizedError('Não autenticado ou organização não associada.');
  assert.ok(err instanceof Error);
  assert.equal(err.statusCode, 401);
  assert.equal(err.message, 'Não autenticado ou organização não associada.');
});

test('unauthorizedError tem mensagem padrão', () => {
  assert.equal(unauthorizedError().message, 'Não autenticado');
});
