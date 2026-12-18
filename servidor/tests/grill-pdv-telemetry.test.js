import test from 'node:test';
import assert from 'node:assert/strict';
import {
  errorSignature,
  normalizeLevel,
  sanitizeHeartbeat,
  sanitizeErrorEntries,
  recordErrors,
  recordHeartbeat,
  MAX_ERRORS_PER_BATCH,
} from '../src/routes/grill_pdv_telemetry.js';

function fakePool() {
  const calls = [];
  return {
    calls,
    query: async (sql, params) => {
      calls.push({ sql, params });
      return { rows: [] };
    },
  };
}

test('assinatura agrupa o mesmo erro com números, GUIDs e caminhos diferentes', () => {
  const a = errorSignature('Sync', 'Falha no pedido 123 em C:\\Users\\ana\\x.db (a0b1c2d3-0000-1111-2222-333344445555)');
  const b = errorSignature('sync', 'Falha no pedido 987 em C:\\Users\\bob\\y.db (ffffffff-0000-1111-2222-333344445555)');
  assert.equal(a, b);
  assert.notEqual(a, errorSignature('Sync', 'Outra falha'));
  assert.notEqual(a, errorSignature('Print', 'Falha no pedido 123 em C:\\Users\\ana\\x.db (a0b1c2d3-0000-1111-2222-333344445555)'));
});

test('nível desconhecido vira ERROR e WARNING vira WARN', () => {
  assert.equal(normalizeLevel('warn'), 'WARN');
  assert.equal(normalizeLevel('WARNING'), 'WARN');
  assert.equal(normalizeLevel('fatal'), 'ERROR');
  assert.equal(normalizeLevel(undefined), 'ERROR');
});

test('heartbeat exige deviceId e corta campos longos', () => {
  assert.throws(() => sanitizeHeartbeat({}), /deviceId/);
  const hb = sanitizeHeartbeat({ deviceId: 'pc-1', appVersion: '1.2.3', machineName: 'x'.repeat(500) });
  assert.equal(hb.machineName.length, 120);
  assert.equal(hb.os, null);
});

test('lote de erros: limite, descarte de mensagem vazia e corte de stack', () => {
  assert.throws(() => sanitizeErrorEntries('x'), /lista/);
  assert.throws(
    () => sanitizeErrorEntries(Array.from({ length: MAX_ERRORS_PER_BATCH + 1 }, () => ({ message: 'a' }))),
    /No máximo/
  );
  const out = sanitizeErrorEntries([
    { message: '', level: 'ERROR' },
    { message: 'falhou', stack: 's'.repeat(20000), level: 'warn', source: 'Print' },
  ]);
  assert.equal(out.length, 1);
  assert.equal(out[0].level, 'WARN');
  assert.equal(out[0].stack.length, 6000);
});

test('data do PC no futuro ou muito antiga é trocada pela hora do servidor', () => {
  const [future, old, good] = sanitizeErrorEntries([
    { message: 'a', occurredAt: new Date(Date.now() + 3_600_000).toISOString() },
    { message: 'b', occurredAt: '2001-01-01T00:00:00Z' },
    { message: 'c', occurredAt: new Date(Date.now() - 60_000).toISOString() },
  ]);
  assert.ok(Math.abs(future.occurredAt - Date.now()) < 5_000);
  assert.ok(Math.abs(old.occurredAt - Date.now()) < 5_000);
  assert.ok(Math.abs(good.occurredAt - (Date.now() - 60_000)) < 5_000);
});

test('recordErrors grava sempre na org informada (isolamento por tenant)', async () => {
  const pool = fakePool();
  const res = await recordErrors(pool, 'braga', {
    deviceId: 'pc-1',
    appVersion: '1.0.0',
    entries: [{ message: 'falhou', orgSlug: 'outra-org' }],
  });
  assert.equal(res.saved, 1);
  const insert = pool.calls.find((c) => c.sql.includes('INSERT INTO grill_pdv_errors'));
  assert.equal(insert.params[0], 'braga');
});

test('recordHeartbeat faz upsert por (org, device)', async () => {
  const pool = fakePool();
  await recordHeartbeat(pool, 'braga', { deviceId: 'pc-1', appVersion: '1.0.1' });
  const up = pool.calls.find((c) => c.sql.includes('INSERT INTO grill_pdv_devices'));
  assert.deepEqual(up.params.slice(0, 3), ['braga', 'pc-1', '1.0.1']);
  assert.match(up.sql, /ON CONFLICT \(organization_slug, device_id\)/);
});
