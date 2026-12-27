// ImobGrowth — handlers Convex-emu (app do corretor + Triforce) e rotas públicas do catálogo.
import crypto from 'node:crypto';
import express from 'express';
import admin from 'firebase-admin';
import rateLimit from 'express-rate-limit';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';
import { createImobService } from '../imobgrowth/service.js';
import { inboundHooks } from '../communications/webhook.js';
import { createLeadNotifier } from '../imobgrowth/lead_notification.js';
import { imobTenantTopic, imobUserTopic } from '../imobgrowth/task_reminders.js';
import { sendEmail } from '../email.js';
import { createPixPayment, getPaymentDetails } from '../mercadopago.js';
import { buildVrSyncXml } from '../imobgrowth/portal_feed.js';
import { resolveRequestOrigin, resolvePublicAssetUrl } from '../fitflow/pwa_manifest.js';

const emailLead = createLeadNotifier(sendEmail);

/** `route` é a tela que o app abre ao tocar na notificação. */
function sendPush({ tenant, assignee = null, title, body, route, label }) {
  if (!admin.apps?.length) return;
  admin
    .messaging()
    .send({ topic: assignee ? imobUserTopic(assignee) : imobTenantTopic(tenant.id), notification: { title, body }, data: { route } })
    .catch((err) => console.error(`[ImobGrowth] push de ${label}:`, err.message));
}

const leadRoute = (leadId) => (leadId ? `/imobgrowth/leads/${leadId}` : '/imobgrowth/leads');

/** Push (e e-mail, quando o formulário ainda não mandou) para lead novo. Falha nunca derruba o lead. */
function onNewLead({ tenant, lead, leadId, propertyTitle, assignee = null, emailed = false }) {
  if (!emailed && tenant.email) {
    emailLead({ tenant, lead, propertyTitle }).catch((err) => console.error('[ImobGrowth] aviso de lead:', err.message));
  }
  sendPush({ tenant, assignee, title: 'Novo lead', body: 'Chegou um contato. Responda agora.', route: leadRoute(leadId), label: 'lead' });
}

function onNewMessage({ tenant, leadId, assignee = null }) {
  sendPush({ tenant, assignee, title: 'Nova mensagem', body: 'Um cliente respondeu no WhatsApp.', route: leadRoute(leadId), label: 'mensagem' });
}

/** Cliente respondeu na página de imóveis: avisa quem atende. */
function onReaction({ tenant, leadId, assignee = null, detail }) {
  sendPush({ tenant, assignee, title: 'Resposta na página de imóveis', body: detail, route: leadRoute(leadId), label: 'resposta' });
}

function onSigned({ tenant, agreementId, assignee = null, detail }) {
  sendPush({ tenant, assignee, title: 'Contrato digital', body: detail, route: `/imobgrowth/contratos-digitais/${agreementId}`, label: 'contrato' });
}

/** Lead do site comercial (interessado no ImobGrowth): avisa o time de vendas. Sem IMOB_SALES_EMAIL não envia. */
function onSalesLead({ lead }) {
  const email = process.env.IMOB_SALES_EMAIL;
  if (!email) return;
  emailLead({ tenant: { name: 'ImobGrowth', email }, lead }).catch((err) => console.error('[ImobGrowth] aviso de lead comercial:', err.message));
}

const imob = createImobService({
  db: pool,
  getEmail: getUserEmailFromRequest,
  toClient: toConvex,
  // Sem RESEND_API_KEY o envio falha e só é logado; o lead é gravado do mesmo jeito.
  notify: emailLead,
  onNewLead,
  onNewMessage,
  onReaction,
  onSalesLead,
  onSigned,
  createPix: ({ amount, description, email, name, invoiceId }) => createPixPayment(amount, description, email, name, invoiceId),
  getPayment: getPaymentDetails,
});

imob.ensureSchema().catch((err) => {
  console.error('[ImobGrowth] Erro ao inicializar schema PostgreSQL:', err.message);
});

export const imobQueries = imob.queries;
export const imobMutations = imob.mutations;
inboundHooks.set('imobgrowth', imob.receiveWhatsapp);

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

// Texto vigente do termo de adesão, para a página /contrato do site comercial.
router.get('/public/terms', (_req, res) => {
  publicCache(res);
  res.json(imob.publicTerms());
});

router.get('/public/domains', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ domains: await imob.publicDomains(), apps: await imob.publicAppDomains() });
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
    const site = t.customDomain ? `https://${t.customDomain}` : `https://imobgrowthos.com.br/imoveis/${t.slug}`;
    const { xml } = buildVrSyncXml({
      tenant: t,
      contactEmail: await imob.feedContactEmail(t.slug),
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

// Nomes da equipe (vazio enquanto o gestor não ligar a opção).
router.get('/public/site/:slug/team', async (req, res) => {
  try {
    publicCache(res);
    res.json({ team: await imob.publicTeam(req.params.slug) });
  } catch (err) {
    console.error('[ImobGrowth] public/team:', err.message);
    res.status(500).json({ error: 'Erro ao listar a equipe.' });
  }
});

router.get('/public/site/:slug/posts', async (req, res) => {
  try {
    publicCache(res);
    res.json({ posts: await imob.publicPosts(req.params.slug) });
  } catch (err) {
    console.error('[ImobGrowth] public/posts:', err.message);
    res.status(500).json({ error: 'Erro ao listar artigos.' });
  }
});

router.get('/public/site/:slug/posts/:postSlug', async (req, res) => {
  try {
    const post = await imob.publicPost(req.params.slug, req.params.postSlug);
    if (!post) return res.status(404).json({ error: 'Artigo não encontrado.' });
    publicCache(res);
    res.json({ post });
  } catch (err) {
    console.error('[ImobGrowth] public/post:', err.message);
    res.status(500).json({ error: 'Erro ao carregar o artigo.' });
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

// Chat do site comercial (imobgrowthos.com.br).
router.post('/public/sales-lead', leadLimiter, async (req, res) => {
  try {
    res.status(201).json(await imob.publicCreateSalesLead(req.body || {}));
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] public/sales-lead:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao registrar o contato.' : err.message });
  }
});

router.post('/public/site/:slug/lead', leadLimiter, (req, res) => handleLead(req, res, 'form'));
router.post('/public/site/:slug/whatsapp-click', leadLimiter, (req, res) => handleLead(req, res, 'whatsapp_click'));

// Contagem de visualizações: quem navega abre várias páginas, então o limite é maior que o dos leads.
const visitLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false });

router.post('/public/site/:slug/visit', visitLimiter, async (req, res) => {
  try {
    const meta = { ip: req.ip, userAgent: req.get('user-agent') };
    res.json(await imob.publicRegisterVisit(req.params.slug, req.body || {}, meta));
  } catch (err) {
    console.error('[ImobGrowth] public/visit:', err.message);
    res.status(500).json({ error: 'Erro ao registrar a visita.' });
  }
});

// Permanência, buscas e passos do formulário: mais frequentes que as visualizações.
const eventLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 600, standardHeaders: 'draft-8', legacyHeaders: false });

router.post('/public/site/:slug/event', eventLimiter, async (req, res) => {
  try {
    res.json(await imob.publicRegisterEvent(req.params.slug, req.body || {}));
  } catch (err) {
    console.error('[ImobGrowth] public/event:', err.message);
    res.status(500).json({ error: 'Erro ao registrar o evento.' });
  }
});

// ── Página do cliente (link secreto por lead). Nunca logar a URL: ela carrega o token. ──
const selectionLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false });

function selectionError(res, err) {
  const status = err.statusCode || 500;
  if (status >= 500) console.error('[ImobGrowth] página do cliente:', err.message);
  res.status(status).json({ error: status >= 500 ? 'Erro ao carregar a página.' : err.message });
}

// Sem limite por IP: quem chama é o servidor da página (um IP só) e o token não é adivinhável.
router.get('/public/site/:slug/selection/:token', async (req, res) => {
  try {
    res.set('Cache-Control', 'no-store');
    const data = await imob.publicSelection(req.params.slug, req.params.token);
    if (!data) return res.status(404).json({ error: 'Página não encontrada.' });
    res.json(data);
  } catch (err) {
    selectionError(res, err);
  }
});

router.post('/public/site/:slug/selection/:token/view', selectionLimiter, async (req, res) => {
  try {
    res.json(await imob.publicSelectionView(req.params.slug, req.params.token));
  } catch (err) {
    selectionError(res, err);
  }
});

router.post('/public/site/:slug/selection/:token/reaction', selectionLimiter, async (req, res) => {
  try {
    res.json(await imob.publicSelectionReaction(req.params.slug, req.params.token, req.body || {}));
  } catch (err) {
    selectionError(res, err);
  }
});

// ── Contrato digital (link secreto por signatário). Nunca logar a URL: ela carrega o token. ──
router.get('/public/site/:slug/contract/:token', async (req, res) => {
  try {
    res.set('Cache-Control', 'no-store');
    const data = await imob.publicAgreement(req.params.slug, req.params.token);
    if (!data) return res.status(404).json({ error: 'Contrato não encontrado.' });
    res.json(data);
  } catch (err) {
    selectionError(res, err);
  }
});

router.post('/public/site/:slug/contract/:token/view', selectionLimiter, async (req, res) => {
  try {
    res.json(await imob.publicAgreementView(req.params.slug, req.params.token));
  } catch (err) {
    selectionError(res, err);
  }
});

// Limite curto: é o passo que confere o CPF/CNPJ.
const acceptLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 20, standardHeaders: 'draft-8', legacyHeaders: false, message: { error: 'Muitas tentativas. Tente novamente mais tarde.' } });

router.post('/public/site/:slug/contract/:token/accept', acceptLimiter, async (req, res) => {
  try {
    res.json(await imob.publicAgreementAccept(req.params.slug, req.params.token, req.body || {}, req));
  } catch (err) {
    selectionError(res, err);
  }
});

// ── Entrada automática de leads (portais e automações). O token na URL identifica o cliente. ──
const inboundLimiter = rateLimit({ windowMs: 60 * 1000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false });

/** O Grupo OLX envia Basic Auth com a chave do CRM; só é conferida quando a chave está configurada. */
function validOlxAuth(req) {
  const secret = process.env.IMOB_OLX_SECRET_KEY;
  if (!secret) return true;
  const decoded = Buffer.from(String(req.headers.authorization || '').replace(/^Basic\s+/i, ''), 'base64').toString('utf8');
  const given = Buffer.from(decoded.slice(decoded.indexOf(':') + 1));
  const expected = Buffer.from(secret);
  return given.length === expected.length && crypto.timingSafeEqual(given, expected);
}

async function handleInbound(req, res, kind) {
  try {
    res.status(200).json(await imob.receiveLead(req.params.token, kind, req.body || {}));
  } catch (err) {
    const status = err.statusCode || 500;
    // Nunca logar a URL: ela carrega o token do cliente.
    if (status >= 500) console.error(`[ImobGrowth] lead ${kind}:`, err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao registrar o lead.' : err.message });
  }
}

router.post('/public/leads/olx/:token', inboundLimiter, (req, res) => {
  if (!validOlxAuth(req)) return res.status(401).json({ error: 'Não autorizado.' });
  return handleInbound(req, res, 'olx');
});
router.post('/public/leads/inbound/:token', inboundLimiter, (req, res) => handleInbound(req, res, 'generic'));

// ── Aviso de pagamento do Asaas. O token vem no cabeçalho e identifica a conta do cliente. ──
// Limite folgado: falhas seguidas interrompem a fila de avisos no Asaas.
const asaasLimiter = rateLimit({ windowMs: 60 * 1000, limit: 600, standardHeaders: 'draft-8', legacyHeaders: false });

router.post('/public/asaas/:tenantId', asaasLimiter, async (req, res) => {
  try {
    res.json(await imob.asaasWebhook(req.params.tenantId, req.get('asaas-access-token'), req.body || {}));
  } catch (err) {
    const status = err.statusCode || 500;
    if (status >= 500) console.error('[ImobGrowth] webhook Asaas:', err.message);
    res.status(status).json({ error: status >= 500 ? 'Erro ao processar o aviso.' : err.message });
  }
});

// ── MCP da imobiliária (Claude/ChatGPT), só leitura. O token na URL identifica o cliente: nunca logar a URL. ──
router.post('/mcp/:token', inboundLimiter, async (req, res) => {
  try {
    res.set('Cache-Control', 'no-store');
    await imob.handleMcp(req, res, req.params.token);
  } catch (err) {
    console.error('[ImobGrowth] MCP:', err.message);
    if (!res.headersSent) res.status(500).json({ error: 'Erro no MCP.' });
  }
});
// Sem sessão nem SSE: só POST.
router.all('/mcp/:token', (_req, res) => res.status(405).set('Allow', 'POST').end());

export default router;
