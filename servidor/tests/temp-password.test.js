import test from 'node:test';
import assert from 'node:assert/strict';
import { generateTempPassword } from '../src/temp_password.js';

test('senha temporária tem tamanho pedido, sem caracteres ambíguos e varia', () => {
  const a = generateTempPassword();
  const b = generateTempPassword();
  assert.equal(a.length, 10);
  assert.match(a, /^[A-HJ-NP-Za-km-z2-9]+$/);
  assert.notEqual(a, b);
  assert.equal(generateTempPassword(16).length, 16);
});
