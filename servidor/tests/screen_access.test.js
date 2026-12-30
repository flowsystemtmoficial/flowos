import { test } from 'node:test';
import assert from 'node:assert/strict';

import { createScreenAccess, layerHidden } from '../src/screens/screen_access.js';

const USERS = {
  'fga@x.com': { id: 1, role: 'flowos_admin', app: 'flowos', organization_slug: null },
  'gestor@a.com': { id: 2, role: 'imobgrowth_admin', app: 'imobgrowth', organization_slug: 'a' },
  'corretor@a.com': { id: 3, role: 'imobgrowth_corretor', app: 'imobgrowth', organization_slug: 'a' },
  'corretor@b.com': { id: 4, role: 'imobgrowth_corretor', app: 'imobgrowth', organization_slug: 'b' },
  'gestor@r.com': { id: 5, role: 'grill_admin', app: 'grillflow', organization_slug: 'r' },
};

function fakeDb() {
  const rows = new Map();
  const key = (p) => p.slice(0, 4).join('|');
  return {
    async query(sql, params = []) {
      if (sql.includes('FROM auth_users')) {
        const user = USERS[params[0]];
        return { rows: user ? [{ email: params[0], ...user }] : [] };
      }
      if (sql.includes('FROM user_app_access')) return { rows: [] };
      if (sql.startsWith('SELECT user_email')) {
        return { rows: [...rows.values()].filter((r) => r.app === params[0] && r.org_slug === params[1]) };
      }
      if (sql.startsWith('INSERT')) {
        const [app, org, email, layer, hidden] = params;
        rows.set(key(params), { app, org_slug: org, user_email: email, layer, hidden });
      }
      if (sql.startsWith('DELETE')) rows.delete(key(params));
      return { rows: [] };
    },
  };
}

const claims = (email) => ({ email });

test('linha do usuário substitui o padrão do cliente na mesma camada', () => {
  const rows = [
    { layer: 'platform', user_email: '', hidden: ['agenda'] },
    { layer: 'platform', user_email: 'u@x.com', hidden: [] },
  ];
  assert.deepEqual(layerHidden(rows, 'platform', 'u@x.com'), []);
  assert.deepEqual(layerHidden(rows, 'platform', 'outro@x.com'), ['agenda']);
});

test('gestor não religa o que a plataforma desligou, e a camada dele não vale para ele', async () => {
  const screens = createScreenAccess({ db: fakeDb() });
  await screens.setConfig(claims('fga@x.com'), { app: 'imobgrowth', orgSlug: 'a', hidden: ['site'] });
  await screens.setConfig(claims('gestor@a.com'), { app: 'imobgrowth', userEmail: 'corretor@a.com', hidden: ['agenda'] });

  const broker = await screens.me(claims('corretor@a.com'), 'imobgrowth');
  assert.deepEqual(broker.hidden.sort(), ['agenda', 'site']);
  const manager = await screens.me(claims('gestor@a.com'), 'imobgrowth');
  assert.deepEqual(manager.hidden, ['site']);
});

test('gestor não alcança outro cliente, outro gestor nem quem não é gestor configura', async () => {
  const screens = createScreenAccess({ db: fakeDb() });
  const args = { app: 'imobgrowth', hidden: [] };
  await assert.rejects(screens.setConfig(claims('gestor@a.com'), { ...args, userEmail: 'corretor@b.com' }), { status: 404 });
  await assert.rejects(screens.setConfig(claims('gestor@a.com'), { ...args, userEmail: 'gestor@a.com' }), { status: 403 });
  await assert.rejects(screens.setConfig(claims('corretor@a.com'), { ...args, orgSlug: 'a' }), { status: 403 });
});

test('GrillFlow nasce sem balcão e delivery, e só o suporte religa', async () => {
  const screens = createScreenAccess({ db: fakeDb() });
  const me = async () => (await screens.me(claims('gestor@r.com'), 'grillflow')).hidden;
  assert.deepEqual(await me(), ['balcao', 'delivery']);
  const seen = await screens.getConfig(claims('gestor@r.com'), { app: 'grillflow' });
  assert.deepEqual(seen.other, ['balcao', 'delivery']);

  await screens.setConfig(claims('fga@x.com'), { app: 'grillflow', orgSlug: 'r', hidden: [] });
  assert.deepEqual(await me(), []);
  await screens.setConfig(claims('fga@x.com'), { app: 'grillflow', orgSlug: 'r', hidden: null });
  assert.deepEqual(await me(), ['balcao', 'delivery']);
});
