import test from 'node:test';
import assert from 'node:assert/strict';
import { mapSiteOverviewRow, SITES_OVERVIEW_SQL } from '../src/imobgrowth/sites_overview.js';

test('overview: mapeia agregados e calcula leads por imóvel', () => {
  const r = mapSiteOverviewRow({
    slug: 'assis', name: 'Assis', status: 'active', site_enabled: true, custom_domain: 'assis.com.br',
    properties_on_site: 4, leads_30d: 10, leads_form_30d: 6, leads_whatsapp_30d: 4,
    last_lead_at: '2026-12-10T12:00:00Z',
  });
  assert.equal(r.enabled, true);
  assert.equal(r.host, 'assis.com.br');
  assert.equal(r.leadsPerProperty, 2.5);
  assert.equal(r.lastLeadAt, '2026-12-10T12:00:00.000Z');
});

test('overview: sem imóveis não divide por zero; site desligado e sem lead', () => {
  const r = mapSiteOverviewRow({ slug: 'x', name: 'X', status: 'active', site_enabled: false, custom_domain: '', properties_on_site: 0, leads_30d: 0, leads_form_30d: 0, leads_whatsapp_30d: 0, last_lead_at: null });
  assert.equal(r.enabled, false);
  assert.equal(r.host, null);
  assert.equal(r.leadsPerProperty, null);
  assert.equal(r.lastLeadAt, null);
});

test('overview: consulta é só leitura', () => {
  assert.match(SITES_OVERVIEW_SQL, /^\s*SELECT/);
  assert.doesNotMatch(SITES_OVERVIEW_SQL, /\b(INSERT|UPDATE|DELETE|ALTER)\b/i);
});
