import test from 'node:test';
import assert from 'node:assert/strict';
import { buildVrSyncXml, listingIssues } from '../src/imobgrowth/portal_feed.js';
import { computeKpis } from '../src/imobgrowth/kpis.js';

const ok = {
  slug: 'casa-praia', title: 'Casa <na> praia & sol', purpose: 'sale', propertyType: 'house', status: 'available',
  price: 450000, condoFee: 0, iptu: 1200, areaM2: 120.4, bedrooms: 3, suites: 1, bathrooms: 2, parkingSpots: 2,
  neighborhood: 'Centro', city: 'Itapipoca', state: 'CE', address: 'Rua A, 10', description: 'Linda & ampla',
  photoUrls: ['/uploads/a.jpg', 'https://x.com/b.jpg'],
};
const tenant = { name: 'Assis Imóveis', whatsapp: '+55 (85) 99999-0000', logoUrl: null };
const common = { tenant, propertyUrl: (p) => `https://imobgrowthos.com.br/imoveis/assis/${p.slug}`, assetUrl: (u) => (u.startsWith('/') ? `https://api.x.com${u}` : u), now: new Date('2026-12-15T10:00:00Z') };

test('feed: só imóveis prontos, XML escapado, fotos absolutas e venda x aluguel', () => {
  const rent = { ...ok, slug: 'ap', purpose: 'rent', propertyType: 'apartment', price: 1800 };
  const bad = [
    { ...ok, slug: 'v', status: 'sold' }, { ...ok, slug: 'sp', price: 0 }, { ...ok, slug: 'sf', photoUrls: [] },
    { ...ok, slug: 'ot', propertyType: 'other' }, { ...ok, slug: 'sc', city: '' },
  ];
  const { xml, count } = buildVrSyncXml({ ...common, properties: [ok, rent, ...bad] });
  assert.equal(count, 2);
  assert.match(xml, /Casa &lt;na&gt; praia &amp; sol/);
  assert.match(xml, /<Item medium="image" primary="true">https:\/\/api\.x\.com\/uploads\/a\.jpg<\/Item>/);
  assert.match(xml, /<ListPrice currency="BRL">450000\.00<\/ListPrice>/);
  assert.match(xml, /<RentalPrice currency="BRL" period="Monthly">1800\.00<\/RentalPrice>/);
  assert.match(xml, /<Telephone>5585999990000<\/Telephone>/);
  assert.ok(!xml.includes('<Email>'));
  assert.ok(!/id="v"|>v<\/ListingID>/.test(xml));
});

test('feed: remove caracteres de controle inválidos em XML', () => {
  const { xml } = buildVrSyncXml({ ...common, properties: [{ ...ok, title: 'A\u0008B\u0000C' }] });
  assert.match(xml, /<Title>ABC<\/Title>/);
});

test('listingIssues: explica o que falta', () => {
  assert.deepEqual(listingIssues(ok), []);
  assert.deepEqual(listingIssues({ ...ok, price: 0, photoUrls: [] }), ['Sem preço', 'Sem foto']);
  assert.deepEqual(listingIssues({ ...ok, status: 'reserved' }), ['Não está disponível']);
});

const now = new Date('2026-12-15T12:00:00Z');
const T = (o) => ({ status: 'active', paymentStatus: 'em_dia', monthlyFee: 100, propertyCount: 1, hasPaidInvoice: true, lastSeenAt: '2026-12-14T00:00:00Z', ...o });

test('KPIs: MRR, ARPU, atraso, cortesia fora do MRR', () => {
  const k = computeKpis({ now, tenants: [T({}), T({ monthlyFee: 300, paymentStatus: 'atrasado' }), T({ paymentStatus: 'cortesia', monthlyFee: 999 }), T({ status: 'suspended' })] });
  assert.equal(k.mrr, 400);
  assert.equal(k.payingCount, 2);
  assert.equal(k.arpu, 200);
  assert.equal(k.lateCount, 1);
  assert.equal(k.lateValue, 300);
});

test('KPIs: churn 30d, ativação, trial→pago e risco', () => {
  const k = computeKpis({
    now,
    tenants: [
      T({ trialEndsAt: '2026-12-01', hasPaidInvoice: true }),
      T({ trialEndsAt: '2026-12-02', hasPaidInvoice: false, propertyCount: 0, lastSeenAt: null }),
      T({ trialEndsAt: '2026-12-20', hasPaidInvoice: false }),
      T({ status: 'active', paymentStatus: 'cancelado', canceledAt: '2026-12-05' }),
      T({ status: 'active', paymentStatus: 'cancelado', canceledAt: '2026-01-05' }),
    ],
  });
  assert.equal(k.activeCount, 3);
  assert.equal(k.canceled30Count, 1);
  assert.equal(k.churn30Pct, 25);
  assert.equal(k.activationPct, 66.7);
  assert.equal(k.trialConversionPct, 50);
  assert.equal(k.trialingCount, 1);
  assert.equal(k.atRiskCount, 1);
});

test('KPIs: funil de prospecção e base vazia sem dividir por zero', () => {
  const k = computeKpis({ now, tenants: [], funnel: { novo: 50, contatado: 20, interessado: 10, demo: 5, cliente: 5, perdido: 10 } });
  assert.equal(k.funnel.total, 100);
  assert.equal(k.funnel.contactRatePct, 40);
  assert.equal(k.funnel.winRatePct, 12.5);
  assert.equal(k.churn30Pct, null);
  assert.equal(k.arpu, 0);
  assert.equal(computeKpis({ now, tenants: [] }).funnel.winRatePct, null);
});
