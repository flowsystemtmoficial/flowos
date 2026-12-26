import test from 'node:test';
import assert from 'node:assert/strict';
import { createImobTeam } from '../src/imobgrowth/team.js';
import { imobError } from '../src/imobgrowth/core.js';

const A = { id: 'aaaa', slug: 'alfa' };
const B = { id: 'bbbb', slug: 'beta' };

function setup({ user, extras = [], memberOf = null, tenant = A, admin = true }) {
  const calls = [];
  const db = {
    query: async (sql, params = []) => {
      calls.push({ sql, params });
      if (sql.includes('FROM auth_users')) return { rows: user ? [user] : [] };
      if (sql.startsWith('SELECT app, role FROM user_app_access')) return { rows: extras };
      if (sql.includes('FROM ig_members m JOIN ig_tenants')) return { rows: memberOf ? [memberOf] : [] };
      if (sql.includes('FROM ig_tenants')) return { rows: tenant ? [tenant] : [] };
      return { rows: [] };
    },
  };
  const requireAdmin = async () => {
    if (!admin) throw imobError('Acesso restrito ao administrador.', 403);
  };
  const link = createImobTeam({ db, requireAdmin }).mutations['imob:adminLinkUser'];
  const ran = (part) => calls.find((c) => c.sql.includes(part));
  return { calls, ran, link: (args) => link({}, args) };
}

const broker = { id: 7, email: 'c@teste.com', username: 'c', role: 'imobgrowth_corretor', app: 'imobgrowth' };
const tracker = { id: 8, email: 't@teste.com', username: 't', role: 'tracker_user', app: 'tracker' };

test('vínculo: só admin, e-mail precisa existir e cargo precisa ser do ImobGrowth', async () => {
  const blocked = setup({ user: broker, admin: false });
  await assert.rejects(blocked.link({ email: 'c@teste.com' }), { statusCode: 403 });
  assert.equal(blocked.calls.length, 0);

  await assert.rejects(setup({ user: null }).link({ email: 'x@teste.com' }), { statusCode: 404 });
  await assert.rejects(setup({ user: broker }).link({ email: 'c@teste.com', tenantId: A.id, role: 'flowos_admin' }));
});

test('vínculo: conta de administrador é recusada sem nenhuma escrita', async () => {
  const { link, calls } = setup({ user: tracker, extras: [{ app: 'imobgrowth', role: 'alinhamento_admin' }] });
  await assert.rejects(link({ userId: 8, tenantId: A.id, role: 'imobgrowth_corretor' }), { statusCode: 403 });
  await assert.rejects(link({ userId: 8, tenantId: null }), { statusCode: 403 });
  assert.equal(calls.filter((c) => /^\s*(UPDATE|INSERT|DELETE)/.test(c.sql)).length, 0);
});

test('vínculo: conta do ImobGrowth grava cargo e slug no login e entra na equipe', async () => {
  const { link, ran } = setup({ user: broker });
  await link({ email: 'C@teste.com', tenantId: A.id, role: 'imobgrowth_admin' });
  assert.deepEqual(ran('UPDATE auth_users').params, [7, 'imobgrowth_admin', 'alfa']);
  assert.deepEqual(ran('INSERT INTO ig_members').params, ['7', A.id, 'c']);
  assert.equal(ran('INSERT INTO user_app_access'), undefined);
});

test('vínculo: conta de outro produto ganha acesso extra sem mexer no login', async () => {
  const { link, ran } = setup({ user: tracker });
  await link({ userId: 8, tenantId: A.id, role: 'imobgrowth_corretor' });
  assert.deepEqual(ran('INSERT INTO user_app_access').params, [8, 'imobgrowth_corretor', 'alfa']);
  assert.equal(ran('UPDATE auth_users'), undefined);
});

test('vínculo: mudar de cliente solta o trabalho do anterior', async () => {
  const { link, ran } = setup({ user: broker, memberOf: A, tenant: B });
  await link({ userId: 7, tenantId: B.id, role: 'imobgrowth_corretor' });
  assert.equal(ran('UPDATE ig_leads').params[0], A.id);
  assert.equal(ran('UPDATE ig_tasks').params[0], A.id);
  assert.ok(ran('DELETE FROM ig_members'));
  assert.equal(ran('INSERT INTO ig_members').params[1], B.id);
});

test('vínculo: desvincular mantém a conta e tira da equipe', async () => {
  const { link, ran } = setup({ user: tracker, memberOf: A });
  await link({ userId: 8, tenantId: null });
  assert.ok(ran('DELETE FROM user_app_access'));
  assert.ok(ran('DELETE FROM ig_members'));
  assert.equal(ran('DELETE FROM auth_users'), undefined);
  assert.equal(ran('INSERT INTO ig_members'), undefined);
});
