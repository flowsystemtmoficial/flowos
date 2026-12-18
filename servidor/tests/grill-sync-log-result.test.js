import test from 'node:test';
import assert from 'node:assert/strict';
import { parseLoggedResult } from '../src/routes/grill_sync_log_result.js';

test('JSONB já vem como objeto do pg e não é re-parseado', () => {
  assert.deepEqual(parseLoggedResult({ success: true }), { success: true });
  assert.deepEqual(parseLoggedResult({}), {});
});

test('aceita resultado em string JSON', () => {
  assert.deepEqual(parseLoggedResult('{"id":"a"}'), { id: 'a' });
});

test('valores vazios ou inválidos viram objeto vazio', () => {
  assert.deepEqual(parseLoggedResult(null), {});
  assert.deepEqual(parseLoggedResult(undefined), {});
  assert.deepEqual(parseLoggedResult('não é json'), {});
});
