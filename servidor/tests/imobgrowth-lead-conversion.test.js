import test from 'node:test';
import assert from 'node:assert/strict';
import { convertLeadToTenant, slugForLead } from '../src/imobgrowth/lead_conversion.js';

const lead = { id: 'L1', name: 'Imobiliária Praia Azul', whatsapp: '5585999990000', city: 'Itapipoca', email: null, owner_name: 'Ana' };
const now = new Date(2026, 11, 15);

function db({ existing = null, taken = [] } = {}) {
  const calls = [];
  return {
    calls,
    async query(sql, p) {
      calls.push({ sql, p });
      if (/FROM ig_tenants WHERE source_lead_id/.test(sql)) return { rows: existing ? [existing] : [] };
      if (/INSERT INTO ig_tenants/.test(sql)) {
        if (taken.includes(p[0])) { const e = new Error('dup'); e.code = '23505'; e.constraint = 'ig_tenants_slug_key'; throw e; }
        return { rows: [{ id: 't1', slug: p[0], trial_ends_at: p[6] }] };
      }
      if (/UPDATE gt_leads SET status = 'cliente'/.test(sql)) return { rows: [] };
      throw new Error('SQL inesperado');
    },
  };
}

test('converte lead: cria cliente com trial de 7 dias e marca o lead como cliente', async () => {
  const d = db();
  const r = await convertLeadToTenant({ db: d, lead, adminEmail: 'a@x.com', now });
  assert.equal(r.alreadyConverted, false);
  const ins = d.calls.find((c) => /INSERT/.test(c.sql));
  assert.equal(ins.p[0], 'imobiliaria-praia-azul');
  assert.equal(ins.p[4], '5585999990000');
  assert.equal(ins.p[6], '2026-12-22');
  assert.equal(ins.p[7], 'L1');
  assert.ok(d.calls.some((c) => /UPDATE gt_leads/.test(c.sql)));
});

test('converte lead: é idempotente e reaproveita o cliente existente', async () => {
  const d = db({ existing: { id: 't9', slug: 'ja-existe' } });
  const r = await convertLeadToTenant({ db: d, lead, adminEmail: 'a@x.com', now });
  assert.equal(r.alreadyConverted, true);
  assert.equal(r.tenant.slug, 'ja-existe');
  assert.equal(d.calls.some((c) => /INSERT/.test(c.sql)), false);
});

test('converte lead: slug ocupado ganha sufixo; sem trial quando 0 dias; valida entradas', async () => {
  const d = db({ taken: ['imobiliaria-praia-azul'] });
  const r = await convertLeadToTenant({ db: d, lead, adminEmail: 'a@x.com', trialDays: 0, now });
  assert.equal(r.tenant.slug, 'imobiliaria-praia-azul-2');
  assert.equal(r.tenant.trial_ends_at, null);
  await assert.rejects(convertLeadToTenant({ db: db(), lead, adminEmail: 'a', trialDays: 400 }), (e) => e.statusCode === 400);
  await assert.rejects(convertLeadToTenant({ db: db(), lead: null, adminEmail: 'a' }), (e) => e.statusCode === 404);
  assert.equal(slugForLead('!!'), 'corretor');
});
