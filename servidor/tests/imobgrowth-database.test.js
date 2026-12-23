import test from 'node:test';
import assert from 'node:assert/strict';
import { createImobDatabase } from '../src/imobgrowth/database.js';
import { imobError } from '../src/imobgrowth/core.js';

const ID = '11111111-1111-1111-1111-111111111111';

function setup({ rows = () => [], admin = true } = {}) {
  const calls = [];
  const db = {
    query: async (sql, params = []) => {
      calls.push({ sql, params });
      return { rows: rows(sql) };
    },
  };
  const requireAdmin = async () => {
    if (!admin) throw imobError('Acesso restrito ao administrador.', 403);
    return { email: 'admin@teste.com' };
  };
  return { calls, api: createImobDatabase({ db, requireAdmin }) };
}

test('banco: quem não é admin não lê nem grava', async () => {
  const { api, calls } = setup({ admin: false });
  await assert.rejects(api.adminDbRows({}, { table: 'clientes' }), { statusCode: 403 });
  await assert.rejects(api.adminDbDelete({}, { table: 'leads', id: ID }), { statusCode: 403 });
  assert.equal(calls.length, 0);
});

test('banco: tabela e coluna fora da lista são recusadas', async () => {
  const { api, calls } = setup();
  await assert.rejects(api.adminDbRows({}, { table: 'auth_users' }), { statusCode: 404 });
  await assert.rejects(api.adminDbRows({}, { table: 'constructor' }), { statusCode: 404 });
  await assert.rejects(api.adminDbSave({}, { table: 'leads', id: ID, values: { client_key: 'x' } }));
  await assert.rejects(api.adminDbSave({}, { table: 'logins', id: '1', values: { role: 'flowos_admin' } }), { statusCode: 403 });
  assert.equal(calls.filter((c) => /^\s*(UPDATE|INSERT|DELETE)/.test(c.sql)).length, 0);
});

test('banco: funil sempre filtra pelo produto e não vaza segredos', async () => {
  const { api, calls } = setup();
  await api.adminDbRows({}, { table: 'funil', search: 'ana', sort: 'name; DROP TABLE x' });
  assert.ok(calls.every((c) => !c.sql.includes('DROP') && c.sql.includes("product_id = 'imobgrowth'")));
  const logins = setup();
  await logins.api.adminDbRows({}, { table: 'logins' });
  assert.ok(logins.calls.every((c) => !/password_hash|reset_code/.test(c.sql)));
});

test('banco: fatura paga não é alterada nem excluída', async () => {
  const { api, calls } = setup({ rows: (sql) => (sql.includes('FROM ig_invoices t') ? [{ id: ID, status: 'paid' }] : []) });
  await assert.rejects(api.adminDbSave({}, { table: 'faturas', id: ID, values: { status: 'pending' } }), { statusCode: 409 });
  await assert.rejects(api.adminDbDelete({}, { table: 'faturas', id: ID }), { statusCode: 409 });
  assert.equal(calls.filter((c) => /^\s*(UPDATE|DELETE)/.test(c.sql)).length, 0);
});

test('banco: excluir cliente exige o nome digitado', async () => {
  const { api } = setup({ rows: (sql) => (sql.includes('FROM ig_tenants t') ? [{ id: ID, name: 'Assis', slug: 'assis' }] : []) });
  await assert.rejects(api.adminDbDelete({}, { table: 'clientes', id: ID, confirm: 'errado' }), /Digite "Assis"/);
});
