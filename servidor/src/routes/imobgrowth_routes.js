// ImobGrowth — handlers Convex-emu (app do corretor + Triforce) e rotas públicas do catálogo.
import crypto from 'node:crypto';
import express from 'express';
import rateLimit from 'express-rate-limit';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';
import { createImobService } from '../imobgrowth/service.js';
import { createLeadNotifier } from '../imobgrowth/lead_notification.js';
import { sendEmail } from '../email.js';
import { createPixPayment } from '../mercadopago.js';
import { buildVrSyncXml } from '../imobgrowth/portal_feed.js';
import { resolveRequestOrigin, resolvePublicAssetUrl } from '../fitflow/pwa_manifest.js';

const imob = createImobService({
  db: pool,
  getEmail: getUserEmailFromRequest,
  toClient: toConvex,
  // Sem RESEND_API_KEY o envio falha e só é logado; o lead é gravado do mesmo jeito.
  notify: createLeadNotifier(sendEmail),
  createPix: ({ amount, description, email, name, invoiceId }) => createPixPayment(amount, description, email, name, invoiceId),
});

imob.ensureSchema().catch((err) => {
  console.error('[ImobGrowth] Erro ao inicializar schema PostgreSQL:', err.message);
});

export const imobQueries = imob.queries;
export const imobMutations = imob.mutations;

const router = express.Router();

function publicCache(res) {
  res.set('Cache-Control', 'public, max-age=30, s-maxage=30');
}

// ── White-label (dashboard e app): mesmo contrato do FitFlow ─────────────────
router.get('/organizations', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ organizations: await imob.publicOrganizations() });
  } catch (err) {
    console.error('[ImobGrowth] organizations:', err.message);
    res.status(500).json({ error: 'Erro ao listar clientes.' });
  }
});

router.get('/whitelabel/config', async (req, res) => {
  try {
    const slug = String(req.query.slug || '').trim();
    if (!slug) return res.status(400).json({ error: 'Slug do cliente é obrigatório.' });
    const cfg = await imob.publicWhiteLabelConfig(slug);
    if (!cfg) return res.status(404).json({ error: `Cliente '${slug}' não encontrado.` });
    const origin = resolveRequestOrigin(req);
    res.set('Cache-Control', 'public, max-age=30, s-maxage=30');
    res.json({
      ...cfg,
      logo_url: resolvePublicAssetUrl(origin, cfg.logo_url) || cfg.logo_url,
      login_video_url: resolvePublicAssetUrl(origin, cfg.login_video_url) || cfg.login_video_url,
      server_url: origin || 'https://api.fgaos.com.br',
    });
  } catch (err) {
    console.error('[ImobGrowth] whitelabel/config:', err.message);
    res.status(500).json({ error: 'Erro ao carregar a configuração.' });
  }
});

// Planos publicados no Triforce (Precificação) para o site /planos. null = nada publicado ainda.
router.get('/public/plans', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ catalog: await imob.publicPlans() });
  } catch (err) {
    console.error('[ImobGrowth] public/plans:', err.message);
    res.status(500).json({ error: 'Erro ao carregar os planos.' });
  }
});

router.get('/public/domains', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ domains: await imob.publicDomains() });
  } catch (err) {
    console.error('[ImobGrowth] public/domains:', err.message);
    res.status(500).json({ error: 'Erro ao listar domínios.' });
  }
});

// Vitrine: lista os sites ativos de clientes (nome, slug e domínio próprio, se houver).
router.get('/public/sites', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ sites: await imob.publicSites() });
  } catch (err) {
    console.error('[ImobGrowth] public/sites:', err.message);
    res.status(500).json({ error: 'Erro ao listar sites.' });
  }
});

router.get('/public/site/:slug', async (req, res) => {
  try {
    const data = await imob.publicSite(req.params.slug);
    if (!data) return res.status(404).json({ error: 'Site não encontrado.' });
    publicCache(res);
    res.json(data);
  } catch (err) {
    console.error('[ImobGrowth] public/site:', err.message);
    res.status(500).json({ error: 'Erro ao carregar o site.' });
  }
});

// Feed XML (VRSync) para ZAP/VivaReal/OLX: só imóveis disponíveis e completos do site público.
router.get('/public/site/:slug/feed/vrsync.xml', async (req, res) => {
  try {
    const data = await imob.publicSite(req.params.slug);
    if (!data) return res.status(404).type('text/plain').send('Site não encontrado.');
    const t = data.tenant;
    const origin = resolveRequestOrigin(req);
    const site = t.customDomain ? `https://${t.customDomain}` : `https://sites.fgaos.com.br/imoveis/${t.slug}`;
    const { xml } = buildVrSyncXml({
      tenant: t,
      properties: data.properties,
      propertyUrl: (p) => `${site}/${p.slug}`,
      assetUrl: (u) => resolvePublicAssetUrl(origin, u) || u,
    });
    publicCache(res);
    res.type('application/xml; charset=utf-8').send(xml);
  } catch (err) {
    console.error('[ImobGrowth] public/feed:', err.message);
    res.status(500).type('text/plain').send('Erro ao gerar o feed.');
  }
});

router.get('/public/site/:slug/imovel/:propertySlug', async (req, res) => {
  try {
    const data = await imob.publicProperty(req.params.slug, req.params.propertySlug);
    if (!data) return res.status(404).json({ error: 'Imóvel não encontrado.' });
    publicCache(res);
    res.json(data);
  } catch (err) {
    console.error('[ImobGrowth] public/imovel:', err.message);
    res.status(500).json({ error: 'Erro ao carregar o imóvel.' });
  }
});

// ── Admin (Triforce › Gerenciamento de Sites › Infras) ───────────────────────
router.get('/admin/sites', async (req, res) => {
  try {
    res.set('Cache-Control', 'no-store');
    res.json({ sites: await imob.adminListSites(req) });
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] admin/sites:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao listar sites.' : err.message });
  }
});

router.get('/admin/sites/overview', async (req, res) => {
  try {
    res.set('Cache-Control', 'no-store');
    res.json({ sites: await imob.adminSitesOverview(req) });
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] admin/sites/overview:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao carregar a visão geral dos sites.' : err.message });
  }
});

router.patch('/admin/sites/:slug', express.json(), async (req, res) => {
  try {
    res.json({ ok: true, site: await imob.adminSetSiteEnabled(req, req.params.slug, req.body?.enabled) });
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] admin/sites PATCH:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao atualizar site.' : err.message });
  }
});

// Leads do site público: limite por IP para evitar spam.
const leadLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 30,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: { error: 'Muitas mensagens enviadas. Tente novamente mais tarde.' },
});

// Identifica o visitante sem guardar o IP em si.
const clientKey = (req) => crypto.createHash('sha256').update(String(req.ip || '')).digest('hex').slice(0, 32);

async function handleLead(req, res, source) {
  try {
    const data = await imob.publicCreateLead(req.params.slug, req.body || {}, { source, clientKey: clientKey(req) });
    res.status(201).json(data);
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] public/lead:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao registrar o contato.' : err.message });
  }
}

router.post('/public/site/:slug/lead', leadLimiter, (req, res) => handleLead(req, res, 'form'));
router.post('/public/site/:slug/whatsapp-click', leadLimiter, (req, res) => handleLead(req, res, 'whatsapp_click'));

export default router;
