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

test('cleanTenantInput aceita marca white-label e valida tema e cor secundária', () => {
  assert.deepEqual(
    cleanTenantInput({ appName: ' Assis App ', secondaryColor: '#0b0c10', themeMode: 'light', loginVideoUrl: 'https://x/v.mp4' }),
    { app_name: 'Assis App', secondary_color: '#0B0C10', theme_mode: 'light', login_video_url: 'https://x/v.mp4' },
  );
  assert.throws(() => cleanTenantInput({ themeMode: 'neon' }), /themeMode/);
  assert.throws(() => cleanTenantInput({ secondaryColor: 'verde' }), /Cor inválida/);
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

// ── Plano/cobrança e leads ───────────────────────────────────────────────────

import { cleanLeadInput, cleanTenantBillingInput } from '../src/imobgrowth/core.js';

test('cleanTenantBillingInput valida plano, valores, dia e situação', () => {
  assert.deepEqual(
    cleanTenantBillingInput({ planName: ' Pro ', monthlyFee: '199.9', billingDay: 10, paymentStatus: 'atrasado', startedAt: '2026-01-15' }),
    { plan_name: 'Pro', monthly_fee: 199.9, billing_day: 10, payment_status: 'atrasado', started_at: '2026-01-15' },
  );
  assert.throws(() => cleanTenantBillingInput({ billingDay: 40 }), /1 a 31/);
  assert.throws(() => cleanTenantBillingInput({ paymentStatus: 'pago' }), /paymentStatus/);
  assert.throws(() => cleanTenantBillingInput({ startedAt: '15/01/2026' }), /Data inválida/);
  assert.throws(() => cleanTenantBillingInput({ monthlyFee: -1 }), /monthlyFee/);
});

test('cleanLeadInput exige nome e contato no formulário, mas não no clique', () => {
  assert.throws(() => cleanLeadInput({ phone: '85999' }, 'form'), /nome/);
  assert.throws(() => cleanLeadInput({ name: 'Ana' }, 'form'), /telefone ou e-mail/);
  assert.throws(() => cleanLeadInput({ name: 'Ana', email: 'x' }, 'form'), /E-mail inválido/);
  assert.equal(cleanLeadInput({ name: 'Ana', phone: '85999' }, 'form').source, 'form');
  assert.equal(cleanLeadInput({}, 'whatsapp_click').source, 'whatsapp_click');
  assert.throws(() => cleanLeadInput({}, 'spam'), /source/);
});

function leadDb({ dupClick = false } = {}) {
  const base = fakeDb();
  const inner = base.query;
  base.query = async (sql, params = []) => {
    if (/FROM ig_tenants WHERE slug = \$1 AND status = 'active'/.test(sql)) {
      const t = TENANTS[params[0]];
      return { rows: t && t.status === 'active' ? [{ id: t.id }] : [] };
    }
    if (/SELECT id, title FROM ig_properties WHERE tenant_id = \$1 AND slug = \$2/.test(sql)) {
      return { rows: params[0] === 't-assis' && params[1] === 'casa' ? [{ id: 'p1' }] : [] };
    }
    if (/source = 'whatsapp_click' AND client_key/.test(sql)) return { rows: dupClick ? [{ '?column?': 1 }] : [] };
    if (/^\s*UPDATE ig_leads SET/.test(sql)) {
      return { rows: params[0] === 'l1' && params[1] === 't-assis' ? [{ id: 'l1', status: params[2] }] : [] };
    }
    return inner(sql, params);
  };
  return base;
}

test('lead público: grava no tenant certo, ignora site suspenso e deduplica clique', async () => {
  const db = leadDb();
  const svc = createImobService({ db, getEmail: async () => null, toClient: (r) => r });
  await svc.publicCreateLead('assis', { name: 'Ana', phone: '85999', propertySlug: 'casa' });
  const insert = db.calls.find((c) => /INSERT INTO ig_leads/.test(c.sql));
  assert.equal(insert.params[0], 't-assis');
  assert.equal(insert.params[1], 'p1');
  assert.equal(insert.params[6], 'form');

  await assert.rejects(svc.publicCreateLead('parado', { name: 'Ana', phone: '1' }), (e) => e.statusCode === 404);
  await assert.rejects(svc.publicCreateLead('assis', { phone: '1' }), (e) => e.statusCode === 400);

  const dupDb = leadDb({ dupClick: true });
  const dupSvc = createImobService({ db: dupDb, getEmail: async () => null, toClient: (r) => r });
  const r = await dupSvc.publicCreateLead('assis', {}, { source: 'whatsapp_click', clientKey: 'k' });
  assert.equal(r.duplicate, true);
  assert.equal(dupDb.calls.some((c) => /INSERT INTO ig_leads/.test(c.sql)), false);
});

test('corretor só lista e atualiza leads do próprio tenant', async () => {
  const db = leadDb();
  const svc = createImobService({ db, getEmail: async (req) => req.email ?? null, toClient: (r) => r });
  const maria = { email: 'maria@x.com' };
  await svc.queries['imob:listLeads'](maria, { tenantSlug: 'assis' });
  const list = db.calls.filter((c) => /FROM ig_leads l/.test(c.sql)).at(-1);
  assert.equal(list.params[0], 't-maria');
  await assert.rejects(svc.mutations['imob:updateLead'](maria, { id: 'l1', status: 'visita' }), (e) => e.statusCode === 404);
  const ok = await svc.mutations['imob:updateLead']({ email: 'assis@x.com' }, { id: 'l1', status: 'visita' });
  assert.equal(ok.status, 'visita');
  await assert.rejects(svc.mutations['imob:updateLead']({ email: 'assis@x.com' }, { id: 'l1', status: 'xyz' }), /não existe no funil/);
});

test('corretor não vê anotações internas de cobrança', async () => {
  const db = fakeDb();
  const inner = db.query;
  db.query = async (sql, params) =>
    /SELECT \* FROM ig_tenants WHERE slug = \$1/.test(sql)
      ? { rows: [{ ...TENANTS.assis, billing_notes: 'negociar desconto', monthly_fee: 199 }] }
      : inner(sql, params);
  const svc = createImobService({ db, getEmail: async (req) => req.email ?? null, toClient: (r) => r });
  const t = await svc.queries['imob:getMyTenant']({ email: 'assis@x.com' }, {});
  assert.equal(t.billing_notes, undefined);
  assert.equal(t.monthly_fee, 199);
});

test('filtros de leads usam parâmetros posicionais ($2, $3)', async () => {
  const db = leadDb();
  const svc = createImobService({ db, getEmail: async (req) => req.email ?? null, toClient: (r) => r });
  await svc.queries['imob:listLeads']({ email: 'assis@x.com' }, { status: 'novo', source: 'form' });
  const call = db.calls.filter((c) => /FROM ig_leads l/.test(c.sql)).at(-1);
  assert.match(call.sql, /l\.status = \$2/);
  assert.match(call.sql, /l\.source = \$3/);
  assert.deepEqual(call.params, ['t-assis', 'novo', 'form', ['fechado', 'perdido']]);
});

test('base de imóveis cruzada: só admin, filtros parametrizados e limite', async () => {
  const { svc, db } = service();
  await assert.rejects(svc.queries['imob:adminListAllProperties']({ email: 'maria@x.com' }, {}), (e) => e.statusCode === 403);
  await assert.rejects(svc.queries['imob:adminMarketSummary']({ email: 'maria@x.com' }), (e) => e.statusCode === 403);

  const out = await svc.queries['imob:adminListAllProperties'](
    { email: 'gabriel@x.com' },
    { status: 'available', search: 'centro', limit: 9999 },
  );
  assert.deepEqual(out, { total: 0, items: [] });
  const list = db.calls.filter((c) => /FROM ig_properties p JOIN ig_tenants t/.test(c.sql)).pop();
  assert.match(list.sql, /p\.status = \$1/);
  assert.deepEqual(list.params, ['available', '%centro%', 500, 0]);
  await assert.rejects(
    svc.queries['imob:adminListAllProperties']({ email: 'gabriel@x.com' }, { status: 'x; DROP' }),
    /status/,
  );
});

// ── Suporte ──────────────────────────────────────────────────────────────────

import { cleanSupportWhatsapp, cleanTicketInput } from '../src/imobgrowth/core.js';

test('cleanSupportWhatsapp normaliza dígitos, assume 55 e rejeita inválidos', () => {
  assert.equal(cleanSupportWhatsapp('(85) 99999-1234'), '5585999991234');
  assert.equal(cleanSupportWhatsapp('+55 85 99999-1234'), '5585999991234');
  assert.equal(cleanSupportWhatsapp(''), null);
  assert.throws(() => cleanSupportWhatsapp('123'), /WhatsApp inválido/);
});

test('cleanTicketInput exige assunto e mensagem', () => {
  assert.deepEqual(cleanTicketInput({ subject: ' Erro ao salvar ', message: ' Não consigo publicar ' }), {
    subject: 'Erro ao salvar',
    message: 'Não consigo publicar',
  });
  assert.throws(() => cleanTicketInput({ subject: 'x', message: 'mensagem longa' }), /assunto/);
  assert.throws(() => cleanTicketInput({ subject: 'Assunto', message: 'oi' }), /Descreva/);
});

test('suporte: só admin salva contato; corretor cria/lista só os próprios chamados', async () => {
  const { svc, db } = service();
  const maria = { email: 'maria@x.com' };
  const admin = { email: 'gabriel@x.com' };

  await assert.rejects(
    svc.mutations['imob:adminSaveSupportSettings'](maria, { whatsapp: '85999991234' }),
    (e) => e.statusCode === 403,
  );
  await assert.rejects(svc.queries['imob:adminListTickets'](maria, {}), (e) => e.statusCode === 403);
  await assert.rejects(
    svc.mutations['imob:adminReplyTicket'](maria, { id: 'k1', reply: 'oi' }),
    (e) => e.statusCode === 403,
  );
  await assert.rejects(
    svc.mutations['imob:adminSaveSupportSettings'](admin, { whatsapp: '12' }),
    /WhatsApp inválido/,
  );

  await svc.mutations['imob:adminSaveSupportSettings'](admin, { whatsapp: '85999991234', photoUrl: 'https://x/f.jpg' });
  assert.deepEqual(db.calls.at(-1).params.slice(0, 2), ['5585999991234', 'https://x/f.jpg']);

  // tenantSlug de outro tenant é ignorado para corretor: sempre o dele
  await svc.mutations['imob:createTicket'](maria, { subject: 'Ajuda', message: 'Preciso de ajuda', tenantSlug: 'assis' });
  const ins = db.calls.filter((c) => /INSERT INTO ig_support_tickets/.test(c.sql)).at(-1);
  assert.equal(ins.params[0], 't-maria');

  await svc.queries['imob:listMyTickets'](maria, { tenantSlug: 'assis' });
  const sel = db.calls.filter((c) => /FROM ig_support_tickets WHERE tenant_id/.test(c.sql)).at(-1);
  assert.equal(sel.params[0], 't-maria');
});

// ── Catálogo de planos do site ───────────────────────────────────────────────
import { cleanPlanCatalogInput, DEFAULT_PLAN_CATALOG } from '../src/imobgrowth/core.js';

const catalogBase = () => ({
  yearlyDiscount: 0.2,
  rows: [{ id: 'site', moduleId: 'mod-1', label: 'Site com catálogo' }, { id: 'dominio', label: 'Domínio próprio' }],
  plans: [{ id: 'essencial', name: 'Essencial', monthlyPrice: 97, items: { site: true, dominio: 'Pago à parte' } }],
  addons: [{ id: 'dominio', label: 'Domínio próprio', billing: 'mensal', price: 19.9, icon: 'globe', href: '/produtos/sites' }],
});

test('cleanPlanCatalogInput normaliza o catálogo e o padrão é válido', () => {
  const c = cleanPlanCatalogInput(catalogBase());
  assert.equal(c.version, 1);
  assert.equal(c.rows[1].moduleId, null);
  assert.deepEqual(c.plans[0].items, { site: true, dominio: 'Pago à parte' });
  assert.equal(c.plans[0].setupPrice, 0);
  assert.equal(c.addons[0].price, 19.9);
  assert.deepEqual(cleanPlanCatalogInput(DEFAULT_PLAN_CATALOG), DEFAULT_PLAN_CATALOG);
});

test('cleanPlanCatalogInput rejeita preço, linha inexistente, ids repetidos e dois populares', () => {
  const bad = (mut, re) => {
    const c = catalogBase();
    mut(c);
    assert.throws(() => cleanPlanCatalogInput(c), re);
  };
  bad((c) => { c.plans[0].monthlyPrice = -1; }, /mensalidade/);
  bad((c) => { c.plans[0].monthlyPrice = 9.999; }, /duas casas/);
  bad((c) => { c.plans[0].items.fantasma = true; }, /não existe/);
  bad((c) => { c.rows.push({ id: 'site', label: 'Outro' }); }, /repetido/);
  bad((c) => { c.plans.push({ ...c.plans[0] }); }, /repetido/);
  bad((c) => { c.plans.push({ id: 'pro', name: 'Pro', popular: true }); c.plans[0].popular = true; }, /mais popular/);
  bad((c) => { c.addons[0].billing = 'semanal'; }, /Cobrança/);
  bad((c) => { c.addons[0].href = 'javascript:alert(1)'; }, /Link/);
  bad((c) => { c.yearlyDiscount = 1; }, /Desconto/);
  assert.throws(() => cleanPlanCatalogInput(null), /inválido/);
});

test('cleanTenantBillingInput aceita planId e limpa com null', () => {
  assert.deepEqual(cleanTenantBillingInput({ planId: 'profissional' }), { plan_id: 'profissional' });
  assert.deepEqual(cleanTenantBillingInput({ planId: null }), { plan_id: null });
  assert.throws(() => cleanTenantBillingInput({ planId: 'Plano X!' }), /Plano inválido/);
});

test('catálogo de planos: só admin lê/salva; sem publicação, o rascunho é o padrão', async () => {
  const { svc, db } = service();
  await assert.rejects(svc.queries['imob:adminGetPlanCatalog']({ email: 'maria@x.com' }, {}), (e) => e.statusCode === 403);
  await assert.rejects(svc.mutations['imob:adminSavePlanCatalog']({ email: 'maria@x.com' }, { catalog: catalogBase() }), (e) => e.statusCode === 403);
  const state = await svc.queries['imob:adminGetPlanCatalog']({ email: 'socio@x.com' }, {});
  assert.deepEqual(state.draft, DEFAULT_PLAN_CATALOG);
  assert.equal(state.published, null);
  await svc.mutations['imob:adminSavePlanCatalog']({ email: 'socio@x.com' }, { catalog: catalogBase() });
  const save = db.calls.find((c) => /INSERT INTO ig_plan_catalog/.test(c.sql));
  assert.equal(JSON.parse(save.params[0]).plans[0].id, 'essencial');
  assert.equal(await svc.publicPlans(), null);
});

test('getMyPlan: corretor vê o próprio plano e o catálogo publicado, sem anotações internas', async () => {
  const published = {
    ...cleanPlanCatalogInput(catalogBase()),
    plans: [
      ...cleanPlanCatalogInput(catalogBase()).plans,
      { id: 'pro', name: 'Pro', monthlyPrice: 197, items: { site: true, dominio: true } },
    ],
  };
  const withTenant = (extra) => {
    const db = fakeDb();
    const inner = db.query;
    db.query = async (sql, params) => {
      if (/SELECT \* FROM ig_tenants WHERE slug = \$1/.test(sql) && params[0] === 'assis') {
        return { rows: [{ ...TENANTS.assis, billing_notes: 'segredo', ...extra }] };
      }
      if (/SELECT \* FROM ig_plan_catalog WHERE id = 1/.test(sql)) return { rows: [{ id: 1, published }] };
      return inner(sql, params);
    };
    return createImobService({ db, getEmail: async (req) => req.email ?? null, toClient: (r) => r });
  };

  const svc = withTenant({ plan_id: 'essencial', plan_name: 'Essencial', monthly_fee: '97.00', billing_day: 10, payment_status: 'em_dia' });
  const p = await svc.queries['imob:getMyPlan']({ email: 'assis@x.com' }, {});
  assert.equal(p.planId, 'essencial');
  assert.equal(p.plan.name, 'Essencial');
  assert.equal(p.monthlyFee, 97);
  assert.equal(p.billingDay, 10);
  assert.deepEqual(p.otherPlans.map((x) => x.id), ['pro']);
  assert.equal(p.rows.length, 2);
  assert.equal(p.addons[0].id, 'dominio');
  assert.equal(p.billingNotes, undefined);
  assert.equal(p.billing_notes, undefined);

  const custom = await withTenant({ plan_id: null, plan_name: 'Parceria Assis' }).queries['imob:getMyPlan']({ email: 'assis@x.com' }, {});
  assert.equal(custom.plan, null);
  assert.equal(custom.planName, 'Parceria Assis');
  assert.equal(custom.otherPlans.length, 2);

  const none = await withTenant({}).queries['imob:getMyPlan']({ email: 'assis@x.com' }, {});
  assert.equal(none.plan, null);
  assert.equal(none.planName, null);

  await assert.rejects(svc.queries['imob:getMyPlan']({ email: 'fit@x.com' }, {}), (e) => e.statusCode === 403);
});


import { buildLeadEmail } from '../src/imobgrowth/lead_notification.js';

test('aviso de lead: escapa HTML do visitante e inclui o imóvel', () => {
  const m = buildLeadEmail({
    tenant: { name: 'Assis Imóveis' },
    lead: { name: '<b>Ana</b>', phone: '85999', email: null, message: 'Quero visitar' },
    propertyTitle: 'Casa na praia',
  });
  assert.match(m.subject, /Casa na praia/);
  assert.ok(!m.html.includes('<b>Ana'));
  assert.match(m.html, /&lt;b&gt;Ana/);
  assert.ok(!m.text.includes('E-mail'));
});

test('lead de formulário avisa o corretor; clique no WhatsApp e tenant sem e-mail não', async () => {
  const sent = [];
  const notify = async (p) => { sent.push(p); };
  const withEmail = leadDb();
  const orig = withEmail.query;
  withEmail.query = async (sql, params) => {
    const r = await orig(sql, params);
    if (/FROM ig_tenants WHERE slug/.test(sql)) return { rows: r.rows.map((x) => ({ ...x, name: 'Assis', email: 'a@x.com' })) };
    return r;
  };
  const svc = createImobService({ db: withEmail, getEmail: async () => null, toClient: (r) => r, notify });
  await svc.publicCreateLead('assis', { name: 'Ana', phone: '85999' });
  await svc.publicCreateLead('assis', {}, { source: 'whatsapp_click', clientKey: 'k' });
  await new Promise((r) => setImmediate(r));
  assert.equal(sent.length, 1);
  assert.equal(sent[0].tenant.email, 'a@x.com');

  const noEmail = createImobService({ db: leadDb(), getEmail: async () => null, toClient: (r) => r, notify });
  await noEmail.publicCreateLead('assis', { name: 'Ana', phone: '85999' });
  await new Promise((r) => setImmediate(r));
  assert.equal(sent.length, 1);
});
