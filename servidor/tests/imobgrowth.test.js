import test from 'node:test';
import assert from 'node:assert/strict';
import {
  cleanPropertyInput,
  cleanTenantInput,
  cleanTenantSlug,
  normalizeDomain,
  slugify,
} from '../src/imobgrowth/core.js';
import { createImobService } from '../src/imobgrowth/service.js';

test('slugify e slug de tenant normalizam acentos e rejeitam slugs curtos', () => {
  assert.equal(slugify('Assis Almeida Imóveis'), 'assis-almeida-imoveis');
  assert.equal(slugify('  ---  ', 'x'), 'x');
  assert.equal(cleanTenantSlug('Assis Almeida'), 'assis-almeida');
  assert.throws(() => cleanTenantSlug('a!'), /Slug inválido/);
});

test('normalizeDomain remove protocolo, www, caminho e porta', () => {
  assert.equal(normalizeDomain('https://www.AssisAlmeida.com.br/'), 'assisalmeida.com.br');
  assert.equal(normalizeDomain('assisalmeida.com.br:443/imoveis?x=1'), 'assisalmeida.com.br');
  assert.equal(normalizeDomain(''), null);
  assert.equal(normalizeDomain(null), null);
  for (const bad of ['assis', 'http://', 'a..com', '-x.com.br', 'exa mple.com']) {
    assert.throws(() => normalizeDomain(bad), /Domínio inválido/);
  }
});

test('cleanTenantInput e cleanPropertyInput validam enums, números e cores', () => {
  assert.deepEqual(cleanTenantInput({ name: ' Assis ', primaryColor: '#0ea5e9', creciState: 'ce' }), {
    name: 'Assis',
    primary_color: '#0EA5E9',
    creci_state: 'CE',
  });
  assert.equal(cleanTenantInput({ email: null }).email, null);
  assert.throws(() => cleanTenantInput({ primaryColor: 'azul' }), /Cor inválida/);

  const p = cleanPropertyInput({
    title: 'Casa',
    purpose: 'sale',
    price: '450000',
    bedrooms: 3.4,
    photoUrls: ['https://x/a.jpg', 'javascript:alert(1)', ''],
  });
  assert.deepEqual(p, {
    title: 'Casa',
    purpose: 'sale',
    price: 450000,
    bedrooms: 3,
    photo_urls: ['https://x/a.jpg'],
  });
  assert.throws(() => cleanPropertyInput({ purpose: 'lease' }), /purpose/);
  assert.throws(() => cleanPropertyInput({ price: -1 }), /price/);
});

// ── Isolamento de tenant ─────────────────────────────────────────────────────

const TENANTS = {
  assis: { id: 't-assis', slug: 'assis', status: 'active' },
  maria: { id: 't-maria', slug: 'maria', status: 'active' },
  parado: { id: 't-parado', slug: 'parado', status: 'suspended' },
};
const USERS = {
  'assis@x.com': { email: 'assis@x.com', role: 'imobgrowth_admin', organization_slug: 'assis' },
  'maria@x.com': { email: 'maria@x.com', role: 'imobgrowth_admin', organization_slug: 'maria' },
  'parado@x.com': { email: 'parado@x.com', role: 'imobgrowth_admin', organization_slug: 'parado' },
  'fit@x.com': { email: 'fit@x.com', role: 'fitflow_admin', organization_slug: 'assis' },
  'gabriel@x.com': { email: 'gabriel@x.com', role: 'flowos_admin', organization_slug: null },
  // Papel primário de outro produto; Triforce/ImobGrowth via user_app_access
  'socio@x.com': { id: 'u-socio', email: 'socio@x.com', role: 'fitflow_admin', organization_slug: 'ct' },
  'multi@x.com': { id: 'u-multi', email: 'multi@x.com', role: 'grill_admin', organization_slug: 'rest' },
  'fitextra@x.com': { id: 'u-fitextra', email: 'fitextra@x.com', role: 'fitflow_admin', organization_slug: 'ct' },
};
const EXTRA_ACCESS = {
  'u-socio': [{ app: 'alinhamento', role: 'alinhamento_admin', organization_slug: null }],
  'u-multi': [{ app: 'imobgrowth', role: 'imobgrowth_admin', organization_slug: 'assis' }],
  'u-fitextra': [{ app: 'imobgrowth', role: 'fitflow_admin', organization_slug: 'assis' }],
};

function fakeDb() {
  const calls = [];
  return {
    calls,
    async query(sql, params = []) {
      calls.push({ sql, params });
      if (/FROM auth_users WHERE LOWER\(email\)/.test(sql)) {
        const u = USERS[params[0]];
        return { rows: u ? [u] : [] };
      }
      if (/FROM user_app_access/.test(sql)) {
        return { rows: EXTRA_ACCESS[params[0]] || [] };
      }
      if (/SELECT \* FROM ig_tenants WHERE slug = \$1/.test(sql)) {
        const t = TENANTS[params[0]];
        return { rows: t ? [t] : [] };
      }
      if (/^SELECT \* FROM ig_properties WHERE id = \$1 AND tenant_id = \$2/.test(sql)) {
        // imóvel p1 pertence somente a assis
        return { rows: params[0] === 'p1' && params[1] === 't-assis' ? [{ id: 'p1', tenant_id: 't-assis' }] : [] };
      }
      if (/^DELETE FROM ig_properties/.test(sql)) {
        return { rowCount: params[0] === 'p1' && params[1] === 't-assis' ? 1 : 0, rows: [] };
      }
      if (/^\s*UPDATE ig_properties SET/.test(sql)) {
        return { rows: params[0] === 'p1' && params[1] === 't-assis' ? [{ id: 'p1' }] : [] };
      }
      if (/SELECT \* FROM ig_properties WHERE tenant_id = \$1/.test(sql)) {
        return { rows: [] };
      }
      return { rows: [] };
    },
  };
}

function service() {
  const db = fakeDb();
  const svc = createImobService({ db, getEmail: async (req) => req.email ?? null, toClient: (r) => r });
  return { db, svc };
}

test('handlers de tenant exigem login e role do ImobGrowth', async () => {
  const { svc } = service();
  await assert.rejects(svc.queries['imob:listProperties']({}, {}), (e) => e.statusCode === 401);
  await assert.rejects(svc.queries['imob:listProperties']({ email: 'fit@x.com' }, {}), (e) => e.statusCode === 403);
  await assert.rejects(svc.queries['imob:getMyTenant']({ email: 'parado@x.com' }, {}), (e) => e.statusCode === 403);
});

test('corretor nunca acessa imóvel de outro tenant, mesmo passando tenantSlug', async () => {
  const { svc, db } = service();
  const maria = { email: 'maria@x.com' };
  await assert.rejects(svc.queries['imob:getProperty'](maria, { id: 'p1' }), (e) => e.statusCode === 404);
  await assert.rejects(svc.mutations['imob:updateProperty'](maria, { id: 'p1', title: 'x' }), (e) => e.statusCode === 404);
  await assert.rejects(svc.mutations['imob:deleteProperty'](maria, { id: 'p1' }), (e) => e.statusCode === 404);
  // tenantSlug só vale para admins
  await assert.rejects(
    svc.queries['imob:getProperty'](maria, { id: 'p1', tenantSlug: 'assis' }),
    (e) => e.statusCode === 404,
  );
  const listCall = (await svc.queries['imob:listProperties'](maria, { tenantSlug: 'assis' }), db.calls.at(-1));
  assert.deepEqual(listCall.params[0], 't-maria');

  assert.equal(await svc.mutations['imob:deleteProperty']({ email: 'assis@x.com' }, { id: 'p1' }), true);
});

test('admin gerencia qualquer tenant via tenantSlug e só admin acessa handlers admin', async () => {
  const { svc } = service();
  const admin = { email: 'gabriel@x.com' };
  const prop = await svc.queries['imob:getProperty'](admin, { id: 'p1', tenantSlug: 'assis' });
  assert.equal(prop.id, 'p1');
  await assert.rejects(svc.queries['imob:getMyTenant'](admin, {}), (e) => e.statusCode === 403);
  await assert.rejects(svc.queries['imob:adminListTenants']({ email: 'assis@x.com' }, {}), (e) => e.statusCode === 403);
  await assert.doesNotReject(svc.queries['imob:adminListTenants'](admin, {}));
});

test('acesso extra (user_app_access) libera admin do Triforce e corretor do ImobGrowth', async () => {
  const { svc } = service();
  // Papel primário fitflow_admin + acesso extra alinhamento_admin → admin (era o 403 do Triforce)
  await assert.doesNotReject(svc.queries['imob:adminListTenants']({ email: 'socio@x.com' }, {}));
  // Acesso extra imobgrowth_admin → corretor do tenant do acesso extra
  const t = await svc.queries['imob:getMyTenant']({ email: 'multi@x.com' }, {});
  assert.equal(t.slug, 'assis');
  // Acesso extra ao app com papel errado não vira corretor nem admin
  await assert.rejects(svc.queries['imob:getMyTenant']({ email: 'fitextra@x.com' }, {}), (e) => e.statusCode === 403);
  await assert.rejects(svc.queries['imob:adminListTenants']({ email: 'fitextra@x.com' }, {}), (e) => e.statusCode === 403);
});
