// ============================================================
// server.js — FlowOS API Gateway (SentinelaGPS + BarberFlow + GrillFlow)
// v3.0 — Traccar Edition
// ============================================================
//
// Histórico de versões:
//   v1.0 — Convex WebSocket
//   v2.0 — PostgreSQL + TCP server customizado (GT06/J16)
//   v3.0 — TCP delegado ao Traccar, este arquivo é só API HTTP
//
// O motor TCP (protocolo GT06/J16, decodificação de bytes,
// CRC, ACK, keep-alive dos sockets) foi migrado para o Traccar,
// que roda em Docker na mesma VPS.
//
// Este arquivo agora é responsável APENAS por:
//   - Receber o webhook de posições do Traccar
//   - Expor a API REST para o app Flutter
//   - Autenticação JWT
//   - Envio de comandos remotos via Traccar API
//   - Health check + rotas internas
// ============================================================

import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import admin from 'firebase-admin';
import fs from 'fs';
import path from 'path';
import { pool, getPlanningDataPg, savePlanningDataPg, runWatchdogAlertsPg } from './db.js';
import authRouter, { requireAuth } from './auth.js';
import marketingRouter from './marketing.js';
import convexEmu from './convex_emu.js';
import { setUploadHeaders, uploadGrantRewrite } from './upload_security.js';
import { traccarWebhookRouter } from './traccar_webhook.js';
import { telegramTasksWebhookRouter } from './telegram_tasks_webhook.js';
import { telegramFinanceiroWebhookRouter, registrarWebhookFinanceiro } from './telegram_financeiro_webhook.js';
import { createMcpRouter } from './mcp_server.js';
import apkDownloadRoutes from './routes/apk_download_routes.js';
import paginaSitesRoutes from './routes/pagina_sites_routes.js';
import bioflowRoutes from './routes/bioflow_routes.js';
import imobgrowthRoutes from './routes/imobgrowth_routes.js';
import screenRoutes from './routes/screen_routes.js';
import { growthRestauranteSiteRouter, fightGrowthSiteRouter, supportWhatsapp } from './routes/infra_site_routes.js';
import { mentorStreamHandler } from './routes/triforce_mentor_routes.js';
import desktopReleasesRouter from './routes/desktop_releases.js';
import {
  sendPendingCommandsViaTraccar,
  sendCommandViaTraccar,
  registerImeiInTraccar,
  listTraccarDevices,
} from './traccar_commands.js';
import { requireLocalhost } from './require_localhost.js';
import { authRateLimit } from './auth_rate_limit.js';
import { handleMercadoPagoWebhook } from './mercadopago.js';
import { runAutoflowInstallmentReminders, handleInfinityPayEvent } from './routes/autoflow_routes.js';
import { runAlinhamentoLembretes } from './routes/alinhamento_config_routes.js';
import { runAlinhamentoPushLembretes, runAlinhamentoPushBuilds } from './routes/alinhamento_push_routes.js';
import { isValidInfinityPayWebhook } from './infinitypay.js';
import { autoPool } from './db_auto.js';
import { processSmsFallbacks } from './sms_helpers.js';
import { generateMonthlyInvoicesBatch } from './fitflow_fga_billing_helpers.js';
import { runImobTaskReminders } from './imobgrowth/task_reminders.js';
import { runImobRentEmails, runImobRentReminders } from './imobgrowth/erp/reminders.js';
import { sendEmail } from './email.js';
import { runImobLeadRedistribution } from './imobgrowth/redistribution.js';
import { runImobReferralRewards } from './imobgrowth/referrals.js';
import { runSentinelaBillingReminders } from './sentinela_billing_notifications.js';
import {evolutionWebhook} from './communications/webhook.js';
import {instagramRouter} from './communications/instagram/webhook.js';
import {spotifyRouter} from './routes/spotify_routes.js';
import { subscribeTrackerSse } from './tracker_sse.js';
import jwt from 'jsonwebtoken';
import { fitflowPool } from './db_fitflow.js';
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import { buildGrillManifest } from './grill/web_slug.js';
import { grillCatalog } from './routes/grill_routes.js';
import { JWT_SECRET } from './jwt_secrets.js';
import helmet from 'helmet';
import rateLimit, { ipKeyGenerator } from 'express-rate-limit';
import {
  resolveCtSlugFromHost,
  resolveManifestHost,
  buildFightFlowManifest,
  buildCtManifest,
  buildEcosystemManifest,
  resolveRequestOrigin,
  resolvePublicAssetUrl,
  resolveCtIconTarget,
} from './fitflow/pwa_manifest.js';

// ── Carrega variáveis de ambiente ─────────────────────────────────────────────
dotenv.config();

// ── Inicializa Firebase Admin (FCM) ───────────────────────────────────────────
const serviceAccountPath = './serviceAccountKey.json';
if (fs.existsSync(serviceAccountPath)) {
  try {
    const serviceAccount = JSON.parse(fs.readFileSync(serviceAccountPath, 'utf8'));
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
    console.log('[FCM] ✅ Firebase Admin inicializado com sucesso.');
  } catch (err) {
    console.error('[FCM] ❌ Erro ao inicializar Firebase Admin:', err.message);
  }
} else {
  console.warn('[FCM] ⚠️  Arquivo serviceAccountKey.json não encontrado. Push notifications nativas desativadas.');
}

console.log('[Server] 🚀 FlowOS API Server v3.0 (Traccar Edition) iniciando...');
console.log(`[Server] 🗄️  Banco: ${process.env.GUARDIAN_DATABASE_URL?.replace(/:([^@]+)@/, ':***@') || 'NÃO CONFIGURADO!'}`);
console.log(`[Server] 📡 Traccar: ${process.env.TRACCAR_API_URL || 'http://localhost:8082'}`);
console.log('[Server] ℹ️  Motor TCP (GT06/J16) → delegado ao Traccar (Docker)');

const HTTP_PORT = parseInt(process.env.HTTP_PORT || '4000');

// ── Express App ───────────────────────────────────────────────────────────────
const app = express();
app.set('trust proxy', 1);
// Antes de qualquer rota: resolve o prefixo /api/u/<assinatura> das URLs de upload.
app.use(uploadGrantRewrite);

// Cabeçalhos de segurança. CSP desligada (API/JSON + páginas servidas por outros fronts);
// CORP cross-origin para /uploads continuar carregando nos apps e sites dos clientes.
app.use(helmet({
  contentSecurityPolicy: false,
  crossOriginResourcePolicy: { policy: 'cross-origin' },
  crossOriginEmbedderPolicy: false,
}));

// CORS aberto de propósito: a API usa Bearer token (sem cookies) e atende domínios
// white-label de clientes. Não há credenciais de navegador a proteger por origem.
app.use(cors({
  origin: '*',
  exposedHeaders: ['content-type'],
}));

// Limite global por IP. Webhooks (pagamento, WhatsApp, Telegram) e rotas internas ficam fora.
const skipTrusted = req =>
  req.path.startsWith('/webhook') || req.path.startsWith('/internal') ||
  req.path.startsWith('/api/webhooks') || req.path === '/health';
// Atrás do proxy de TCP + Nginx local, o IP visto pela API é sempre 127.0.0.1, então
// contar por IP faz todos os usuários dividirem o mesmo balde. Com Bearer token válido
// (assinatura verificada, para ninguém forjar um `sub` e escapar do limite) conta-se por
// usuário; sem token, ou com token inválido/expirado, por IP.
const globalKey = req => {
  const header = req.headers.authorization;
  if (typeof header === 'string' && header.startsWith('Bearer ')) {
    try {
      const claims = jwt.verify(header.substring(7), JWT_SECRET);
      if (claims?.sub) return `u:${claims.sub}`;
    } catch { /* cai para o IP */ }
  }
  return `ip:${ipKeyGenerator(req.ip)}`;
};
app.use(rateLimit({
  windowMs: 60 * 1000,
  limit: 600,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  keyGenerator: globalKey,
  skip: skipTrusted,
  message: { error: 'Muitas requisições. Tente novamente em instantes.' },
}));
// Limite mais estrito nas rotas de autenticação (força bruta / enumeração).
app.use('/auth', authRateLimit({ secret: JWT_SECRET }));

// Ignora o parsing de JSON e URL-encoded para a rota do MCP (/mcp),
app.use(instagramRouter);
// permitindo que o SDK do MCP leia o corpo HTTP (req) como uma stream nativa.
app.use((req, res, next) => {
  if (
    req.path.startsWith('/mcp') ||
    req.path.startsWith('/admin/downloads/apk') ||
    req.path.startsWith('/admin/downloads/windows') ||
    req.path.startsWith('/admin/downloads/android') ||
    req.path.startsWith('/admin/downloads/icon')
  ) {
    next();
  } else {
    express.json({ limit: '10mb' })(req, res, next);
  }
});

app.use((req, res, next) => {
  if (
    req.path.startsWith('/mcp') ||
    req.path.startsWith('/admin/downloads/apk') ||
    req.path.startsWith('/admin/downloads/windows') ||
    req.path.startsWith('/admin/downloads/android') ||
    req.path.startsWith('/admin/downloads/icon')
  ) {
    next();
  } else {
    express.urlencoded({ limit: '10mb', extended: true })(req, res, next);
  }
});

// Servir arquivos estáticos (upload de logotipo e vídeos)
app.use('/uploads', express.static('public/uploads', { setHeaders: setUploadHeaders }));

// Feed Velopack do GrillFlow Desktop (por slug): /desktop/grillflow/<slug>/
app.use(
  '/desktop',
  express.static('public/desktop', {
    setHeaders(res, filePath) {
      const base = path.basename(filePath);
      if (filePath.endsWith('.nupkg') || filePath.endsWith('.exe')) {
        res.setHeader('Content-Type', 'application/octet-stream');
      }
      if (base === 'RELEASES' || base.startsWith('RELEASES') || filePath.endsWith('.json')) {
        res.setHeader('Cache-Control', 'no-store');
      }
    },
  })
);

// APKs white-label para download (gerados pelo run.sh / build_client)
app.use(
  '/downloads',
  express.static('public/downloads', {
    setHeaders(res, filePath) {
      const base = path.basename(filePath);
      if (filePath.endsWith('.apk')) {
        res.setHeader('Content-Type', 'application/vnd.android.package-archive');
        res.setHeader('Content-Disposition', `attachment; filename="${base}"`);
      }
      if (filePath.endsWith('.nupkg')) {
        res.setHeader('Content-Type', 'application/octet-stream');
      }
      if (filePath.endsWith('.exe')) {
        res.setHeader('Content-Type', 'application/octet-stream');
        res.setHeader('Content-Disposition', `attachment; filename="${base}"`);
      }
      if (base === 'RELEASES' || base.startsWith('RELEASES') || filePath.endsWith('.json')) {
        res.setHeader('Cache-Control', 'no-store');
      }
    },
  })
);

// ── Rota Raiz (Evita 404 para monitores de Uptime) ───────────────────────────
app.get('/', (req, res) => {
  res.json({
    status: 'ok',
    message: 'FlowOS API Server is running',
    version: '3.0'
  });
});

// ── Autenticação própria (JWT) ────────────────────────────────────────────────
app.use('/auth', authRouter);

// Upload de APKs white-label (HTTPS, token MCP/APK_UPLOAD)
app.use('/admin/downloads', apkDownloadRoutes);

// Upload autenticado do feed de updates do desktop (Velopack)
app.use('/api/grillflow/desktop', desktopReleasesRouter);

// ── Marketing ────────────────────────────────────────────────────────────────
app.use('/marketing', marketingRouter);
// Alias sob /api: o app web na Vercel só repassa /api, /auth e /uploads para a VPS.
app.use('/api/marketing', marketingRouter);

// ── Spotify OAuth Callback ───────────────────────────────────────────────────
app.use('/api/spotify', spotifyRouter);

// Gerenciamento de Sites (pagina/)
app.use('/api/pagina', paginaSitesRoutes);

// BioFlow — BioSites + Plaquinhas NFC
app.use('/api/bioflow', bioflowRoutes);

// ImobGrowth — catálogo público de imóveis (pagina/ consome)
app.use('/api/imobgrowth', imobgrowthRoutes);

// Telas ligadas/desligadas por cliente e usuário (todos os apps)
app.use('/api/screens', screenRoutes);

// Growth Restaurante — conteúdo publicado do site (pagina/ consome)
app.use('/api/growth-restaurante', growthRestauranteSiteRouter);

// FightGrowth — conteúdo publicado do site (pagina/ consome)
app.use('/api/fightgrowth', fightGrowthSiteRouter);

// Jarvis — Streaming SSE em tempo real
app.post('/api/mentor/stream', mentorStreamHandler);

// ── Emulador da API Convex no PostgreSQL local ────────────────────────────────
app.use('/api', convexEmu);
app.use('/webhook/evolution', evolutionWebhook);

// ── SSE: stream de posições em tempo real ─────────────────────────────────────
app.get('/api/tracker/stream', async (req, res) => {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Token ausente' });
  }

  let email;
  try {
    const payload = jwt.verify(authHeader.substring(7), JWT_SECRET);
    email = payload.email;
  } catch {
    return res.status(401).json({ error: 'Token inválido' });
  }

  const vehicleIdsParam = req.query.vehicleIds;
  if (!vehicleIdsParam) {
    return res.status(400).json({ error: 'vehicleIds query param required' });
  }
  const vehicleIds = String(vehicleIdsParam).split(',').filter(Boolean);

  try {
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1', [email]);
    if (clientRes.rows.length > 0) {
      const clientId = clientRes.rows[0].id;
      const allowedRes = await pool.query(
        'SELECT id FROM gt_vehicles WHERE client_id = $1',
        [clientId]
      );
      const allowedIds = new Set(allowedRes.rows.map(r => r.id));
      for (const vid of vehicleIds) {
        if (!allowedIds.has(vid) && email !== 'admin@flowos.com') {
          return res.status(403).json({ error: 'Acesso negado ao veículo' });
        }
      }
    }
  } catch (err) {
    console.error('[SSE] Erro ao validar acesso:', err.message);
    return res.status(500).json({ error: 'Erro interno' });
  }

  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.flushHeaders?.();

  res.write(': connected\n\n');
  subscribeTrackerSse(res, vehicleIds);

  const heartbeat = setInterval(() => {
    try {
      res.write(': heartbeat\n\n');
    } catch {
      clearInterval(heartbeat);
    }
  }, 30000);

  req.on('close', () => clearInterval(heartbeat));
});

// ── Configuração de White Label FitFlow (Compilação Dinâmica) ─────────────────
app.get('/api/fitflow/pwa-manifest', async (req, res) => {
  const host = resolveManifestHost(req);
  const origin = resolveRequestOrigin(req, host);
  const slug = resolveCtSlugFromHost(host);

  res.setHeader('Content-Type', 'application/manifest+json; charset=utf-8');
  res.setHeader('Cache-Control', 'public, max-age=300, s-maxage=3600');

  if (!slug) {
    res.setHeader('X-PWA-Manifest', 'fightflow');
    return res.json(buildFightFlowManifest(origin));
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await fitflowPool.query(
      'SELECT name, app_name, logo_url, primary_color FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [cleanSlug],
    );

    if (rows.length === 0) {
      res.setHeader('X-PWA-Manifest', 'fightflow');
      return res.json(buildFightFlowManifest(origin));
    }

    res.setHeader('X-PWA-Manifest', 'ct');
    return res.json(buildCtManifest(origin, rows[0]));
  } catch (err) {
    console.error('[PWA Manifest] Erro:', err.message);
    res.setHeader('X-PWA-Manifest', 'fightflow');
    return res.json(buildFightFlowManifest(origin));
  }
});

// Manifest PWA dinâmico por ecossistema (ex.: Triforce) — usa a logo definida em Marca.
app.get('/api/pwa-manifest/:ecosystem', async (req, res) => {
  const ecosystem = String(req.params.ecosystem || '').toLowerCase().trim();
  const origin = resolveRequestOrigin(req, resolveManifestHost(req));
  res.setHeader('Content-Type', 'application/manifest+json; charset=utf-8');
  res.setHeader('Cache-Control', 'public, max-age=60, s-maxage=60');
  let row = null;
  try {
    const { rows } = await pool.query(
      'SELECT logo_url, primary_color FROM ecosystem_configs WHERE ecosystem = $1 LIMIT 1',
      [ecosystem],
    );
    row = rows[0] || null;
  } catch (err) {
    console.error('[PWA Manifest] ecossistema:', err.message);
  }
  return res.json(buildEcosystemManifest(origin, ecosystem, row));
});

// Ícone para "Adicionar à Tela de Início" no iOS Safari (ignora manifest, lê este link)
app.get('/api/fitflow/apple-touch-icon', async (req, res) => {
  try {
    const target = await resolveCtIconTarget(req, fitflowPool);
    const response = await fetch(target.url);
    if (!response.ok) {
      return res.status(404).send('Icon not found');
    }

    const buffer = Buffer.from(await response.arrayBuffer());
    res.setHeader('Content-Type', target.mime);
    res.setHeader('Cache-Control', 'public, max-age=300, must-revalidate');
    res.setHeader('Content-Length', buffer.length);
    return res.send(buffer);
  } catch (err) {
    console.error('[PWA Apple Touch Icon] Erro:', err.message);
    return res.status(500).send('Icon error');
  }
});

app.get('/api/fitflow/whitelabel/config', async (req, res) => {
  const { slug } = req.query;
  if (!slug) {
    return res.status(400).json({ error: 'Slug da organização é obrigatório.' });
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await fitflowPool.query(
      'SELECT * FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [cleanSlug]
    );

    if (rows.length === 0) {
      return res.status(404).json({ error: `Organização com slug '${slug}' não encontrada.` });
    }

    const org = rows[0];
    const origin = resolveRequestOrigin(req);
    const logoUrl = resolvePublicAssetUrl(origin, org.logo_url || '') || org.logo_url || '';
    const loginVideoUrl =
      resolvePublicAssetUrl(origin, org.login_video_url || '') || org.login_video_url || '';
    
    res.json({
      org_slug: org.slug || org.subdomain || cleanSlug,
      app_name: org.app_name || org.name,
      package_id: org.package_id || 'com.fightflow.fightflow_app',
      primary_color: (org.primary_color || '00F0FF').replace('#', ''),
      secondary_color: (org.secondary_color || '0B0C10').replace('#', ''),
      logo_url: logoUrl,
      server_url: origin || 'https://api.fgaos.com.br',
      version_name: org.version_name || '1.0.0',
      version_code: String(org.version_code || 1),
      login_video_url: loginVideoUrl,
    });
  } catch (err) {
    console.error('[Whitelabel API] Erro ao buscar configuração:', err.message);
    res.status(500).json({ error: 'Erro interno ao processar a configuração.' });
  }
});

// Planos publicados no painel do ChefGrowth, lidos pelo site /planos. null = nada publicado.
app.get('/api/grillflow/public/plans', async (_req, res) => {
  try {
    res.set('Cache-Control', 'public, max-age=30, s-maxage=30');
    res.json({ catalog: await grillCatalog.publicPlans() });
  } catch (err) {
    console.error('[GrillFlow] planos públicos:', err.message);
    res.status(500).json({ error: 'Não foi possível carregar os planos.' });
  }
});

app.get('/api/grillflow/whitelabel/config', async (req, res) => {
  const { slug } = req.query;
  if (!slug) {
    return res.status(400).json({ error: 'Slug da organização é obrigatório.' });
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await grillPool.query(
      'SELECT * FROM organizations WHERE slug = $1 LIMIT 1',
      [cleanSlug]
    );

    if (rows.length === 0) {
      return res.status(404).json({ error: `Organização com slug '${slug}' não encontrada.` });
    }

    const org = rows[0];

    res.json({
      org_slug: org.slug || cleanSlug,
      app_name: org.app_name || org.name,
      package_id: org.package_id || `com.grillflow.${cleanSlug}_app`,
      primary_color: (org.primary_color || 'FF4500').replace('#', ''),
      secondary_color: (org.secondary_color || 'FFB300').replace('#', ''),
      logo_url: org.logo_url || '',
      server_url: 'https://api.fgaos.com.br',
      version_name: org.version_name || '1.0.0',
      version_code: String(org.version_code || 1),
      login_video_url: org.login_video_url || '',
      support_whatsapp: (await supportWhatsapp()) || ''
    });
  } catch (err) {
    console.error('[GrillFlow Whitelabel API] Erro ao buscar configuração:', err.message);
    res.status(500).json({ error: 'Erro interno ao processar a configuração.' });
  }
});

// Manifest PWA do restaurante (<slug>.fgaos.com.br): nome, cor e ícone da organização.
app.get('/api/grillflow/pwa-manifest', async (req, res) => {
  const origin = resolveRequestOrigin(req, resolveManifestHost(req));
  const slug = String(req.query.slug || '').toLowerCase().trim();
  res.setHeader('Content-Type', 'application/manifest+json; charset=utf-8');
  res.setHeader('Cache-Control', 'public, max-age=300, s-maxage=600');
  let org = null;
  if (slug) {
    try {
      const { rows } = await grillPool.query(
        'SELECT name, app_name, logo_url, primary_color FROM organizations WHERE slug = $1 LIMIT 1',
        [slug],
      );
      org = rows[0] || null;
    } catch (err) {
      console.error('[GrillFlow PWA Manifest] Erro:', err.message);
    }
  }
  return res.json(buildGrillManifest(origin, org));
});

app.get('/api/grillflow/organizations', async (req, res) => {
  try {
    const { rows } = await grillPool.query(
      'SELECT slug, name FROM organizations ORDER BY name ASC'
    );
    res.json({
      organizations: rows.map((row) => ({
        slug: row.slug,
        name: row.name,
      })),
    });
  } catch (err) {
    console.error('[GrillFlow API] Erro ao listar organizações:', err.message);
    res.status(500).json({ error: 'Erro interno ao listar organizações.' });
  }
});

app.get('/api/barberflow/whitelabel/config', async (req, res) => {
  const { slug } = req.query;
  if (!slug) {
    return res.status(400).json({ error: 'Slug da organização é obrigatório.' });
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await barberPool.query(
      'SELECT * FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [cleanSlug]
    );

    if (rows.length === 0) {
      return res.status(404).json({ error: `Organização com slug '${slug}' não encontrada.` });
    }

    const org = rows[0];

    res.json({
      org_slug: org.slug || org.subdomain || cleanSlug,
      app_name: org.app_name || org.name,
      package_id: org.package_id || `com.barberflow.${cleanSlug}_app`,
      primary_color: (org.primary_color || '00F0FF').replace('#', ''),
      secondary_color: (org.secondary_color || '0B0C10').replace('#', ''),
      logo_url: org.logo_url || '',
      server_url: 'https://api.fgaos.com.br',
      version_name: org.version_name || '1.0.0',
      version_code: String(org.version_code || 1),
      login_video_url: org.login_video_url || ''
    });
  } catch (err) {
    console.error('[BarberFlow Whitelabel API] Erro ao buscar configuração:', err.message);
    res.status(500).json({ error: 'Erro interno ao processar a configuração.' });
  }
});

app.get('/api/autoflow/whitelabel/config', async (req, res) => {
  const { slug } = req.query;
  if (!slug) {
    return res.status(400).json({ error: 'Slug da revenda é obrigatório.' });
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await autoPool.query(
      'SELECT * FROM auto_agencies WHERE slug = $1 LIMIT 1',
      [cleanSlug]
    );

    if (rows.length === 0) {
      return res.status(404).json({ error: `Revenda com slug '${slug}' não encontrada.` });
    }

    const org = rows[0];

    res.json({
      org_slug: org.slug || cleanSlug,
      app_name: org.name,
      package_id: `com.autoflow.${cleanSlug}_app`,
      primary_color: (org.primary_color || '0EA5E9').replace('#', ''),
      secondary_color: (org.secondary_color || '0B0C10').replace('#', ''),
      logo_url: org.logo_url || '',
      server_url: 'https://api.fgaos.com.br',
      version_name: '1.0.0',
      version_code: '1',
      login_video_url: '',
    });
  } catch (err) {
    console.error('[AutoFlow Whitelabel API] Erro ao buscar configuração:', err.message);
    res.status(500).json({ error: 'Erro interno ao processar a configuração.' });
  }
});

app.get('/api/autoflow/organizations', async (req, res) => {
  try {
    const { rows } = await autoPool.query(
      'SELECT slug, name FROM auto_agencies WHERE slug IS NOT NULL ORDER BY name ASC'
    );
    res.json({
      organizations: rows.map((row) => ({
        slug: row.slug,
        name: row.name,
      })),
    });
  } catch (err) {
    console.error('[AutoFlow API] Erro ao listar revendas:', err.message);
    res.status(500).json({ error: 'Erro interno ao listar revendas.' });
  }
});

app.get('/api/barberflow/organizations', async (req, res) => {
  try {
    const { rows } = await barberPool.query(
      'SELECT slug, name FROM organizations ORDER BY name ASC'
    );
    res.json({
      organizations: rows.map((row) => ({
        slug: row.slug,
        name: row.name,
      })),
    });
  } catch (err) {
    console.error('[BarberFlow API] Erro ao listar organizações:', err.message);
    res.status(500).json({ error: 'Erro interno ao listar organizações.' });
  }
});

app.get('/api/fitflow/organizations', async (req, res) => {
  try {
    const { rows } = await fitflowPool.query(
      "SELECT slug, name FROM organizations WHERE status = 'active' ORDER BY name ASC"
    );
    res.json({
      organizations: rows.map((row) => ({
        slug: row.slug,
        name: row.name,
      })),
    });
  } catch (err) {
    console.error('[FitFlow API] Erro ao listar organizações:', err.message);
    res.status(500).json({ error: 'Erro interno ao listar organizações.' });
  }
});

// ── Planejamento FGA (FlowOS) ──────────────────────────────────────────────────
// Planejamento estratégico da FGA: só as contas administradoras da plataforma.
const requirePlanningOwner = (req, res, next) =>
  ['flowos_admin', 'alinhamento_admin'].includes(req.user?.role)
    ? next()
    : res.status(403).json({ status: 'error', message: 'Acesso restrito.' });

app.get('/api/planning', requireAuth, requirePlanningOwner, async (req, res) => {
  try {
    const data = await getPlanningDataPg();
    res.json({ status: 'ok', data });
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

app.post('/api/planning', requireAuth, requirePlanningOwner, async (req, res) => {
  try {
    const jsonData = req.body;
    await savePlanningDataPg(jsonData);
    res.json({ status: 'ok' });
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── MCP Server (VPS Tools via HTTPS) ────────────────────────────────────────
// Acessível em https://api.fgaos.com.br/mcp
// Autenticação via Bearer token (MCP_SECRET_TOKEN no .env)
app.use('/mcp', createMcpRouter());

// ── Webhook do Traccar ────────────────────────────────────────────────────────
// O Traccar posta aqui a cada posição recebida de um rastreador.
// Só aceita chamadas do próprio container do Traccar (ver require_localhost.js).
app.use('/internal/traccar-webhook', requireLocalhost, traccarWebhookRouter);

// ── Endpoint Interno: Envio Imediato de Comandos Pendentes ───────────────────
// Chamado pelo convex_emu.js logo após inserir um comando no banco.
// Substitui o antigo /internal/send-pending/:imei
app.post('/internal/traccar-send-command/:imei', requireLocalhost, async (req, res) => {
  const { imei } = req.params;

  try {
    const result = await sendPendingCommandsViaTraccar(imei);
    res.json({
      status: 'ok',
      message: `${result.sent}/${result.total} comandos enviados via Traccar para IMEI ${imei}`,
      ...result,
    });
  } catch (err) {
    console.error(`[Server] Erro no envio de comandos para ${imei}:`, err.message);
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Endpoint: Comando Raw via Traccar ────────────────────────────────────────
app.post('/internal/raw-command/:imei', requireLocalhost, async (req, res) => {
  const { imei } = req.params;
  const command = (req.body && req.body.command) || req.query.command;

  if (!command) {
    return res.status(400).json({ error: 'Forneça o comando via body JSON {"command":"..."} ou query ?command=...' });
  }

  try {
    const result = await sendCommandViaTraccar(imei, 'custom', command);
    if (result.success) {
      res.json({ status: 'ok', message: `Comando "${command}" enviado via Traccar ao IMEI ${imei}` });
    } else {
      res.status(500).json({ status: 'error', message: result.reason });
    }
  } catch (err) {
    console.error(`[Server] Erro no raw-command para ${imei}:`, err.message);
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Endpoint: Registrar IMEI Existente no Traccar ────────────────────────────
// Usado durante a migração para registrar IMEIs já cadastrados no banco.
app.post('/internal/register-imei', requireLocalhost, async (req, res) => {
  const { imei, name } = req.body;
  if (!imei) return res.status(400).json({ error: 'Forneça o IMEI' });

  try {
    const device = await registerImeiInTraccar(imei, name);
    if (device) {
      res.json({ status: 'ok', device });
    } else {
      res.status(500).json({ status: 'error', message: 'Falha ao registrar no Traccar' });
    }
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Endpoint: Listar Devices no Traccar ──────────────────────────────────────
app.get('/internal/traccar-devices', requireLocalhost, async (req, res) => {
  try {
    const devices = await listTraccarDevices();
    res.json({ status: 'ok', devices, count: devices.length });
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Endpoint: Migrar todos os IMEIs do banco para o Traccar ──────────────────
// Executa uma única vez após o deploy para registrar todos os rastreadores.
app.post('/internal/migrate-imeis-to-traccar', requireLocalhost, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT t.imei, v.brand, v.model, v.plate
       FROM gt_trackers t
       LEFT JOIN gt_vehicles v ON v.id = t.vehicle_id
       WHERE t.imei IS NOT NULL AND t.imei != ''
       ORDER BY t.created_at ASC`
    );

    const trackers = result.rows;
    console.log(`[Server] 🔄 Iniciando migração de ${trackers.length} IMEIs para o Traccar...`);

    const results = [];
    for (const tracker of trackers) {
      const deviceName = tracker.plate
        ? `${tracker.brand} ${tracker.model} (${tracker.plate})`
        : `Rastreador ${tracker.imei}`;
      const device = await registerImeiInTraccar(tracker.imei, deviceName);
      results.push({
        imei: tracker.imei,
        name: deviceName,
        traccarId: device?.id || null,
        success: !!device,
      });
    }

    const succeeded = results.filter(r => r.success).length;
    console.log(`[Server] ✅ Migração concluída: ${succeeded}/${trackers.length} IMEIs registrados no Traccar`);

    res.json({
      status: 'ok',
      total: trackers.length,
      succeeded,
      results,
    });
  } catch (err) {
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Webhook Telegram → tarefas FGA (uso pessoal) ─────────────────────────────
app.use('/webhook/telegram/tasks', telegramTasksWebhookRouter);
// ── Webhook Telegram → saídas financeiras do Triforce (multiusuário, vínculo em ⚙️ Configurações) ──
app.use('/webhook/telegram/financeiro', telegramFinanceiroWebhookRouter);

// ── Webhook do Mercado Pago ──────────────────────────────────────────────────
app.post('/webhook/mercadopago', async (req, res) => {
  const { action, type, data } = req.body;

  console.log(`[Webhook MP] Evento recebido: action=${action}, type=${type}`, data);

  if (type === 'payment' && data && data.id) {
    try {
      await handleMercadoPagoWebhook(data.id);
      res.status(200).json({ status: 'ok' });
    } catch (err) {
      console.error(`[Webhook MP] Erro ao processar pagamento ${data.id}:`, err.message);
      res.status(500).json({ status: 'error', message: err.message });
    }
  } else {
    res.status(200).json({ status: 'ignored' });
  }
});

// ── Webhook da InfinityPay (AutoFlow) ───────────────────────────────────────
app.post('/api/webhooks/infinitypay', async (req, res) => {
  if (!isValidInfinityPayWebhook(req)) {
    console.warn('[Webhook InfinityPay] Token inválido ou ausente.');
    return res.status(401).json({ status: 'error', message: 'Token inválido.' });
  }

  try {
    const result = await handleInfinityPayEvent(req.body);
    // Fora do 200, a InfinityPay reenvia o aviso (pagamento ainda não confirmado).
    res.status(result.status === 'not_paid' ? 400 : 200).json(result);
  } catch (err) {
    console.error('[Webhook InfinityPay] Erro ao processar evento:', err.message);
    res.status(500).json({ status: 'error', message: 'Erro ao processar evento.' });
  }
});

// ── Callback OAuth do Mercado Pago (Conexão de Academias) ──────────────────────────
app.get('/webhook/mercadopago/oauth', async (req, res) => {
  const { code, state, orgId } = req.query;
  const targetOrgId = state || orgId;

  if (!code || !targetOrgId) {
    return res.status(400).send('<h1>Erro na Integração</h1><p>Código de autorização ou ID da organização não fornecidos.</p>');
  }

  console.log(`[MercadoPago OAuth] Recebido code=${code} para orgId=${targetOrgId}`);

  const clientId = process.env.MP_CLIENT_ID || '4778400429392372';
  const clientSecret = process.env.MP_CLIENT_SECRET || 'OLerxlgdNfvcnBnNHqWJD4Km6uDbYAKl';
  const redirectUri = `https://api.fgaos.com.br/webhook/mercadopago/oauth`;

  try {
    // Se for chaves fake/desenvolvimento ou code de simulação, gera credenciais fake
    if (code.startsWith('TG-fake') || code.startsWith('fake')) {
      const fakeToken = `APP_USR-fake-sandbox-access-token-${Date.now()}`;
      const fakePubKey = `APP_USR-fake-sandbox-public-key-${Date.now()}`;

      await fitflowPool.query(
        'UPDATE organizations SET mercadopago_access_token = $1, mercadopago_public_key = $2 WHERE id = $3',
        [fakeToken, fakePubKey, targetOrgId]
      );

      return res.send(`
        <html>
          <head>
            <meta charset="utf-8">
            <title>Conexão Mercado Pago</title>
            <style>
              body { background: #0B0C10; color: white; font-family: sans-serif; text-align: center; padding: 50px; }
              .card { background: #16161C; border: 1px solid #333; padding: 40px; border-radius: 20px; max-width: 400px; margin: 0 auto; box-shadow: 0 10px 20px rgba(0,0,0,0.5); }
              h1 { color: #00E5FF; }
              .btn { background: #009EE3; color: white; border: none; padding: 12px 24px; border-radius: 8px; font-weight: bold; cursor: pointer; text-decoration: none; display: inline-block; margin-top: 20px; }
            </style>
          </head>
          <body>
            <div class="card">
              <h1>Conexão Concluída!</h1>
              <p>Sua conta do Mercado Pago (Modo Sandbox) foi conectada com sucesso ao FitFlow.</p>
              <p>Você já pode fechar esta janela e retornar ao aplicativo.</p>
              <button onclick="window.close()" class="btn">Fechar Janela</button>
            </div>
          </body>
        </html>
      `);
    }

    // Realiza a troca do código de autorização pelo token definitivo na API do Mercado Pago
    const response = await fetch('https://api.mercadopago.com/oauth/token', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded'
      },
      body: new URLSearchParams({
        client_secret: clientSecret,
        client_id: clientId,
        grant_type: 'authorization_code',
        code: code,
        redirect_uri: redirectUri
      })
    });

    if (!response.ok) {
      const errText = await response.text();
      throw new Error(`Erro na API OAuth do Mercado Pago: ${response.status} - ${errText}`);
    }

    const tokenData = await response.json();
    const accessToken = tokenData.access_token;
    const publicKey = tokenData.public_key;

    if (!accessToken || !publicKey) {
      throw new Error('Chaves de Token não retornadas pelo Mercado Pago.');
    }

    // Salva no banco de dados do FitFlow
    await fitflowPool.query(
      'UPDATE organizations SET mercadopago_access_token = $1, mercadopago_public_key = $2 WHERE id = $3',
      [accessToken, publicKey, targetOrgId]
    );

    console.log(`[MercadoPago OAuth] Sucesso ao salvar credenciais para a organização ${targetOrgId}`);

    return res.send(`
      <html>
        <head>
          <meta charset="utf-8">
          <title>Conexão Mercado Pago</title>
          <style>
            body { background: #0B0C10; color: white; font-family: sans-serif; text-align: center; padding: 50px; }
            .card { background: #16161C; padding: 40px; border-radius: 20px; max-width: 400px; margin: 0 auto; border: 1px solid #333; box-shadow: 0 10px 20px rgba(0,0,0,0.5); }
            h1 { color: #00FF66; }
            .btn { background: #009EE3; color: white; border: none; padding: 12px 24px; border-radius: 8px; font-weight: bold; cursor: pointer; text-decoration: none; display: inline-block; margin-top: 20px; }
          </style>
        </head>
        <body>
          <div class="card">
            <h1>Conexão Concluída!</h1>
            <p>Sua conta oficial do Mercado Pago foi integrada com sucesso ao FitFlow.</p>
            <p>Você já pode fechar esta janela e retornar ao aplicativo.</p>
            <button onclick="window.close()" class="btn">Fechar Janela</button>
          </div>
        </body>
      </html>
    `);

  } catch (err) {
    console.error('[MercadoPago OAuth Error]:', err.message);
    return res.status(500).send(`<h1>Erro na Integração</h1><p>Ocorreu uma falha ao tentar conectar ao Mercado Pago: ${err.message}</p>`);
  }
});

// ── Health Check ──────────────────────────────────────────────────────────────
app.get('/health', async (req, res) => {
  let dbStatus = 'ok';
  let traccarStatus = 'unknown';

  // Verifica PostgreSQL
  try {
    await pool.query('SELECT 1');
  } catch (err) {
    dbStatus = `error: ${err.message}`;
  }

  // Verifica Traccar API
  try {
    const traccarRes = await fetch(
      `${process.env.TRACCAR_API_URL || 'http://localhost:8082'}/api/server`,
      { signal: AbortSignal.timeout(3000) }
    );
    traccarStatus = traccarRes.ok ? 'ok' : `http_${traccarRes.status}`;
  } catch (err) {
    traccarStatus = `error: ${err.message}`;
  }

  const isHealthy = dbStatus === 'ok';
  res.status(isHealthy ? 200 : 503).json({
    status: isHealthy ? 'ok' : 'degraded',
    version: '3.0-traccar',
    db: { status: dbStatus, engine: 'postgresql' },
    traccar: { status: traccarStatus, url: process.env.TRACCAR_API_URL || 'http://localhost:8082' },
    timestamp: new Date().toISOString(),
  });
});

// ── Inicia o Servidor HTTP ────────────────────────────────────────────────────
app.listen(HTTP_PORT, () => {
  console.log(`[API] ✅ Servidor HTTP rodando na porta ${HTTP_PORT}`);
  console.log(`[Health] ✅ Health check em http://localhost:${HTTP_PORT}/health`);
  console.log(`[Webhook] ✅ Traccar webhook em http://localhost:${HTTP_PORT}/internal/traccar-webhook`);
  console.log('');
  console.log('  Para migrar os IMEIs existentes para o Traccar (execute uma vez):');
  console.log(`  curl -X POST http://localhost:${HTTP_PORT}/internal/migrate-imeis-to-traccar`);

  // ── Watchdog de Inatividade ─────────────────────────────────────────────────
  // A cada 1 minuto, classifica rastreadores sem ping há mais de 3 min:
  //   • 'sleeping' → ignição estava desligada (modo sleep normal do dispositivo)
  //   • 'offline'  → ignição estava ligada e sumiu (perda de sinal inesperada)
  // E reclassifica dispositivos que estão em 'sleeping' há mais de 12 horas para 'offline' (realmente OFF).
  setInterval(async () => {
    try {
      // 1. Reclassifica os ativos ('online') há mais de 3 min
      const onlineTimeoutResult = await pool.query(
        `UPDATE gt_trackers SET
          status     = CASE WHEN last_ignition = false THEN 'sleeping'::"TrackerStatus" ELSE 'offline'::"TrackerStatus" END,
          last_speed = 0,
          updated_at = NOW()
         WHERE status = 'online' AND last_seen_at < NOW() - INTERVAL '3 minutes'`
      );
      if (onlineTimeoutResult.rowCount > 0) {
        console.log(`[Watchdog] 🐶 ${onlineTimeoutResult.rowCount} rastreador(es) inativo(s) reclassificado(s) (sleeping/offline).`);
      }

      // 2. Reclassifica os em descanso ('sleeping') há mais de 12 horas para 'offline'
      const sleepingTimeoutResult = await pool.query(
        `UPDATE gt_trackers SET
          status     = 'offline'::"TrackerStatus",
          updated_at = NOW()
         WHERE status = 'sleeping' AND last_seen_at < NOW() - INTERVAL '12 hours'`
      );
      if (sleepingTimeoutResult.rowCount > 0) {
        console.log(`[Watchdog] 💤🐶 ${sleepingTimeoutResult.rowCount} rastreador(es) em descanso (sleeping) há mais de 12h reclassificado(s) para offline.`);
      }

      await runWatchdogAlertsPg();
    } catch (err) {
      console.error('[Watchdog] Erro ao executar watchdog:', err.message);
    }
  }, 1 * 60 * 1000);

  // ── Watchdog de Fallback de SMS Automático ──────────────────────────────────
  // A cada 15 segundos, verifica se comandos de bloqueio/desbloqueio falharam no GPRS
  // por mais de 30 segundos sem confirmação e realiza o fallback automático via SMS.
  setInterval(async () => {
    await processSmsFallbacks();
  }, 15 * 1000);

  // ── FitFlow FGA: gera mensalidades no billing_day de cada CT ───────────────
  setInterval(async () => {
    try {
      const result = await generateMonthlyInvoicesBatch();
      if (result.created > 0) {
        console.log(`[FitFlow FGA Billing] ${result.created} mensalidade(s) gerada(s) (dia ${result.billingDay}).`);
      }
    } catch (err) {
      console.error('[FitFlow FGA Billing] Erro no job de mensalidades:', err.message);
    }
  }, 24 * 60 * 60 * 1000);

  // ── Sentinela GPS: lembretes de mensalidade (10/5/3/1d + atrasado diário) ──
  const runBillingRemindersSafe = async (label) => {
    try {
      const result = await runSentinelaBillingReminders();
      if (result.sent > 0) {
        console.log(`[Sentinela Billing] ${label}: ${result.sent} lembrete(s) enviados`, result.byKind);
      } else {
        console.log(`[Sentinela Billing] ${label}: nenhum lembrete pendente (scanned=${result.scanned}).`);
      }
    } catch (err) {
      console.error(`[Sentinela Billing] Erro no job (${label}):`, err.message);
    }
  };
  // Roda uma vez ~2 min após boot (evita pico no restart) e depois a cada 24h
  setTimeout(() => runBillingRemindersSafe('boot'), 2 * 60 * 1000);
  setInterval(() => runBillingRemindersSafe('daily'), 24 * 60 * 60 * 1000);

  // ── AutoFlow: lembretes de parcela (10/5/3/1d) + marcação de atraso ────────
  const runAutoflowRemindersSafe = async (label) => {
    try {
      const result = await runAutoflowInstallmentReminders();
      console.log(`[AutoFlow Reminders] ${label}: ${result.sent} lembrete(s) enviado(s).`);
    } catch (err) {
      console.error(`[AutoFlow Reminders] Erro no job (${label}):`, err.message);
    }
  };
  setTimeout(() => runAutoflowRemindersSafe('boot'), 3 * 60 * 1000);
  setInterval(() => runAutoflowRemindersSafe('daily'), 24 * 60 * 60 * 1000);

  // ── Triforce: lembretes por e-mail (fechar o dia, revisão semanal, fim de ciclo, sequência em risco) ──
  const runAlnLembretesSafe = async () => {
    try {
      const r = await runAlinhamentoLembretes();
      if (r.sent > 0) console.log(`[Triforce Lembretes] ${r.sent} lembrete(s) enviado(s) (${r.scanned} usuário(s)).`);
    } catch (err) {
      console.error('[Triforce Lembretes] Erro no job:', err.message);
    }
  };
  setTimeout(runAlnLembretesSafe, 4 * 60 * 1000);
  setTimeout(() => registrarWebhookFinanceiro().catch((e) => console.error('[Triforce Telegram] webhook:', e.message)), 20 * 1000);
  setInterval(runAlnLembretesSafe, 15 * 60 * 1000);

  // ── Triforce: Web Push (número no ícone e aviso com o app fechado) ──
  const runAlnPushSafe = (job) => () => job().catch((err) => console.error('[Triforce Push]', err.message));
  setInterval(runAlnPushSafe(runAlinhamentoPushLembretes), 5 * 60 * 1000);
  setInterval(runAlnPushSafe(runAlinhamentoPushBuilds), 2 * 60 * 1000);

  // ── ImobGrowth: push diário das visitas e retornos (entre 8h e 11h de Brasília) ──
  const runImobRemindersSafe = async () => {
    if (!admin.apps?.length) return;
    try {
      const r = await runImobTaskReminders({ db: pool, send: (m) => admin.messaging().send(m) });
      if (r.sent > 0) console.log(`[ImobGrowth] ${r.sent} lembrete(s) de agenda enviado(s).`);
    } catch (err) {
      console.error('[ImobGrowth] Erro no job de lembretes:', err.message);
    }
  };
  const runImobRentRemindersSafe = async () => {
    if (!admin.apps?.length) return;
    try {
      await runImobRentReminders({ db: pool, send: (m) => admin.messaging().send(m) });
    } catch (err) {
      // 42P01/42703: o schema é criado no primeiro acesso ao ImobGrowth.
      if (!['42P01', '42703'].includes(err.code)) console.error('[ImobGrowth] Erro no push de cobrança:', err.message);
    }
  };
  setInterval(runImobRentRemindersSafe, 30 * 60 * 1000);
  // Régua por e-mail ao inquilino (só para quem ligou nas cobranças).
  const runImobRentEmailsSafe = async () => {
    try {
      const r = await runImobRentEmails({ db: pool, send: sendEmail });
      if (r.sent > 0) console.log(`[ImobGrowth] ${r.sent} e-mail(s) de cobrança enviado(s).`);
    } catch (err) {
      if (!['42P01', '42703'].includes(err.code)) console.error('[ImobGrowth] Erro na régua por e-mail:', err.message);
    }
  };
  setInterval(runImobRentEmailsSafe, 30 * 60 * 1000);
  setTimeout(runImobRemindersSafe, 5 * 60 * 1000);
  setInterval(runImobRemindersSafe, 30 * 60 * 1000);

  // ── ImobGrowth: repasse de lead sem resposta para o próximo da roleta ──
  const runImobRedistributionSafe = async () => {
    try {
      const r = await runImobLeadRedistribution({
        db: pool,
        send: admin.apps?.length ? (m) => admin.messaging().send(m) : null,
      });
      if (r.moved > 0) console.log(`[ImobGrowth] ${r.moved} lead(s) repassado(s) por falta de resposta.`);
    } catch (err) {
      // 42703 = coluna ainda não criada: o schema é aplicado no primeiro acesso ao ImobGrowth.
      if (err.code !== '42703') console.error('[ImobGrowth] Erro no repasse de leads:', err.message);
    }
  };
  setInterval(runImobRedistributionSafe, 5 * 60 * 1000);

  // ── ImobGrowth: mês grátis de quem indicou (30 dias após o 1º pagamento do indicado) ──
  const runImobReferralRewardsSafe = async () => {
    try {
      const r = await runImobReferralRewards({ db: pool });
      if (r.rewarded > 0) console.log(`[ImobGrowth] ${r.rewarded} mês(es) grátis por indicação.`);
    } catch (err) {
      if (!['42P01', '42703'].includes(err.code)) console.error('[ImobGrowth] Erro no prêmio de indicação:', err.message);
    }
  };
  setTimeout(runImobReferralRewardsSafe, 10 * 60 * 1000);
  setInterval(runImobReferralRewardsSafe, 6 * 60 * 60 * 1000);
});
