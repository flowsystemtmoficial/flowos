import express from 'express';
import fs from 'fs';
import crypto from 'crypto';
import { pool } from './db.js';
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import { fitflowPool } from './db_fitflow.js';

// Import local route modules
import { grillQueries, grillMutations, grillActions } from './routes/grill_routes.js';
import { grillPdvQueries, grillPdvMutations } from './routes/grill_pdv_routes.js';
import { grillSyncQueries, grillSyncMutations, ensureGrillSyncSchema } from './routes/grill_sync_routes.js';
import { barberQueries, barberMutations } from './routes/barber_routes.js';
import { billingQueries, billingMutations } from './routes/billing_routes.js';
import { trackerQueries, trackerMutations } from './routes/tracker_routes.js';
import { leadsQueries, leadsMutations } from './routes/leads_routes.js';
import { socialQueries, socialMutations } from './routes/social_routes.js';
import { sitesQueries, sitesMutations, ensureSitesDaySchema } from './routes/sites_routes.js';
import { fitflowQueries, fitflowMutations, fitflowActions } from './routes/fitflow_routes.js';
import { getAppFlavorFromRequest } from './routes/convex_emu_core.js';

// ── Banco de Dados: Migrações de Inicialização (Garante colunas dinâmicas) ───
(async () => {
  try {
    await barberPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS photo_url TEXT');
    await barberPool.query('ALTER TABLE members ALTER COLUMN photo_url TYPE TEXT');
    console.log('[BarberDB] Coluna photo_url verificada/alterada para TEXT na tabela members.');
  } catch (err) {
    console.error('[BarberDB] Erro ao alterar coluna photo_url para TEXT na tabela members:', err.message);
  }

  try {
    await barberPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS commission_percentage INTEGER DEFAULT 50');
    console.log('[BarberDB] Coluna commission_percentage verificada na tabela members.');
  } catch (err) {
    console.error('[BarberDB] Erro ao adicionar coluna commission_percentage na tabela members:', err.message);
  }

  try {
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS primary_color VARCHAR(50)');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS monthly_price NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS setup_fee NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS margin_percent NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS agenda_os_features TEXT');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS grill_os_features TEXT');
    console.log('[MasterDB] Colunas de cor, finanças e features verificadas na tabela ecosystem_configs.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de personalização na tabela ecosystem_configs:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_clients ADD COLUMN IF NOT EXISTS photo_url TEXT');
    console.log('[MasterDB] Coluna photo_url verificada na tabela gt_clients.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna photo_url na tabela gt_clients:', err.message);
  }

  try {
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS photo_url TEXT');
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS name VARCHAR(255)');
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS phone VARCHAR(50)');
    console.log('[MasterDB] Colunas photo_url/name/phone verificadas na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de perfil na tabela auth_users:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS agenda_os_plan VARCHAR(50) DEFAULT 'AgendaOsPlan.appointmentsOnly'");
    await pool.query("ALTER TABLE auth_users ALTER COLUMN agenda_os_plan SET DEFAULT 'AgendaOsPlan.appointmentsOnly'");
    console.log('[MasterDB] Coluna agenda_os_plan verificada na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna agenda_os_plan na tabela auth_users:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS grill_os_plan VARCHAR(50) DEFAULT 'GrillOsPlan.pdvOnly'");
    await pool.query("ALTER TABLE auth_users ALTER COLUMN grill_os_plan SET DEFAULT 'GrillOsPlan.pdvOnly'");
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS grill_os_paid_until TIMESTAMP DEFAULT (NOW() + INTERVAL '7 days')");
    console.log('[MasterDB] Colunas grill_os_plan e grill_os_paid_until verificadas na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas grill_os_plan/grill_os_paid_until:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS agenda_os_paid_until TIMESTAMP DEFAULT (NOW() + INTERVAL '7 days')");
    console.log('[MasterDB] Coluna agenda_os_paid_until verificada na tabela auth_users.');
    await pool.query(
      `UPDATE auth_users 
       SET agenda_os_paid_until = NOW() - INTERVAL '1 day' 
       WHERE email = 'douglas@flowos.com'`
    );
    console.log('[MasterDB] Expiração de teste para douglas@flowos.com aplicada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna agenda_os_paid_until na tabela auth_users:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_expenses ADD COLUMN IF NOT EXISTS metric VARCHAR(50) DEFAULT \'cac\'');
    console.log('[MasterDB] Coluna metric verificada na tabela gt_expenses.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna metric na tabela gt_expenses:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS due_date TIMESTAMP');
    await pool.query("ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS invoice_type VARCHAR(50) DEFAULT 'monthly'");
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS is_first_invoice BOOLEAN DEFAULT FALSE');
    await pool.query('UPDATE gt_invoices SET due_date = created_at + INTERVAL \'30 days\' WHERE due_date IS NULL');
    console.log('[MasterDB] Colunas de faturamento automático verificadas na tabela gt_invoices.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de faturamento automático:', err.message);
  }

  try {
    await pool.query(`ALTER TABLE gt_trackers ADD COLUMN IF NOT EXISTS lifecycle_status VARCHAR(30) DEFAULT 'instalado'`);
    console.log('[MasterDB] Coluna lifecycle_status verificada na tabela gt_trackers.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna lifecycle_status na tabela gt_trackers:', err.message);
  }

  try {
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS belt VARCHAR(50)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS academy VARCHAR(100)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS weight VARCHAR(50)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS modality VARCHAR(100)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS notes TEXT');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS payment_id UUID');
    console.log('[FitFlowDB] Colunas de inscrição verificadas na tabela fit_event_registrations.');
  } catch (err) {
    console.error('[FitFlowDB] Erro ao adicionar colunas de inscrição na tabela fit_event_registrations:', err.message);
  }

  try {
    await ensureGrillSyncSchema();
    console.log('[GrillDB] Schema de sync offline verificado.');
  } catch (err) {
    console.error('[GrillDB] Erro ao verificar schema de sync offline:', err.message);
  }

  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_profiles (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        platform VARCHAR(40) NOT NULL DEFAULT 'instagram',
        handle VARCHAR(120) NOT NULL,
        display_name VARCHAR(200),
        avatar_url TEXT,
        bio TEXT,
        followers_count INTEGER NOT NULL DEFAULT 0,
        following_count INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_posts (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID NOT NULL REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        title VARCHAR(300),
        caption TEXT,
        image_url TEXT,
        prompt TEXT,
        status VARCHAR(30) NOT NULL DEFAULT 'draft',
        published_at TIMESTAMPTZ,
        permalink TEXT,
        external_id VARCHAR(200),
        likes INTEGER NOT NULL DEFAULT 0,
        comments INTEGER NOT NULL DEFAULT 0,
        reach INTEGER NOT NULL DEFAULT 0,
        saves INTEGER NOT NULL DEFAULT 0,
        shares INTEGER NOT NULL DEFAULT 0,
        stats_updated_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_posts_profile
      ON gt_social_posts(profile_id, created_at DESC)
    `);
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_stat_snapshots (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        post_id UUID REFERENCES gt_social_posts(id) ON DELETE CASCADE,
        captured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        followers INTEGER,
        likes INTEGER,
        comments INTEGER,
        reach INTEGER,
        saves INTEGER,
        shares INTEGER
      )
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_profile
      ON gt_social_stat_snapshots(profile_id, captured_at DESC)
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_post
      ON gt_social_stat_snapshots(post_id, captured_at DESC)
    `);
    console.log('[MasterDB] Tabelas gt_social_* verificadas.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar tabelas gt_social_*:', err.message);
  }

  try {
    await ensureSitesDaySchema();
    console.log('[MasterDB] Tabela gt_sites_day verificada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar gt_sites_day:', err.message);
  }
})();

const router = express.Router();

// Helper to resolve base URL with correct HTTP/HTTPS protocol.
// PWA em HTTPS bloqueia Mixed Content se devolvermos http://IP.
function getBaseUrl(req) {
  const host = String(req.get('host') || 'localhost:5000').toLowerCase();
  const isLocal =
    host.includes('localhost') ||
    host.startsWith('127.') ||
    host.startsWith('10.') ||
    host.startsWith('192.168.');

  if (
    host.includes('167.172.136.42') ||
    host.includes('api.fgaos.com.br') ||
    host.includes('fgaos.com.br') ||
    host.includes('vercel.app') ||
    host.includes('fightflow') ||
    host.includes('fitflow')
  ) {
    return 'https://api.fgaos.com.br';
  }

  if (isLocal) {
    const protocol = req.headers['x-forwarded-proto'] || req.protocol || 'http';
    return `${protocol}://${host}`;
  }

  return `https://${host.split(':')[0]}`;
}

// Combine all queries, mutations, and actions
const queryHandlers = {
  ...grillQueries,
  ...grillPdvQueries,
  ...grillSyncQueries,
  ...barberQueries,
  ...billingQueries,
  ...trackerQueries,
  ...leadsQueries,
  ...socialQueries,
  ...sitesQueries,
  ...fitflowQueries,

  'api:getUserContext': async (req, args) => {
    const appFlavor = getAppFlavorFromRequest(req);
    if (appFlavor === 'fitflow') {
      return fitflowQueries['api:getUserContext'](req, args);
    }
    if (appFlavor === 'grillflow') {
      return grillQueries['grill:getUserContext'](req, args);
    }
    return barberQueries['api:getUserContext'](req, args);
  },

  'files:getUrl': async (req, args) => {
    const { storageId } = args;
    if (!storageId) return null;
    const baseUrl = getBaseUrl(req);
    return `${baseUrl}/uploads/${storageId}`;
  }
};

const mutationHandlers = {
  ...grillMutations,
  ...grillPdvMutations,
  ...grillSyncMutations,
  ...barberMutations,
  ...billingMutations,
  ...trackerMutations,
  ...leadsMutations,
  ...socialMutations,
  ...sitesMutations,
  ...fitflowMutations,

  'auth:generateUploadUrl': async (req, args) => {
    const baseUrl = getBaseUrl(req);
    return `${baseUrl}/api/convex_upload`;
  }
};

const actionHandlers = {
  ...grillActions,
  ...fitflowActions
};

// ── 1. ROTA DE QUERIES ────────────────────────────────────────────────────────
router.post('/query', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Query: ${path}`, args);

  try {
    if (queryHandlers[path]) {
      const value = await queryHandlers[path](req, args);
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Query não encontrada: ${path}`);
      return res.status(404).json({ status: 'error', errorMessage: `Query não encontrada: ${path}` });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Query ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// ── 2. ROTA DE MUTATIONS ──────────────────────────────────────────────────────
router.post('/mutation', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Mutation: ${path}`, args);

  try {
    if (mutationHandlers[path]) {
      const value = await mutationHandlers[path](req, args);
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Mutation não encontrada: ${path}`);
      return res.status(404).json({ status: 'error', errorMessage: `Mutation não encontrada: ${path}` });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Mutation ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// ── 3. ROTA DE ACTIONS ────────────────────────────────────────────────────────
router.post('/action', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Action: ${path}`, args);

  try {
    if (actionHandlers[path]) {
      const value = await actionHandlers[path](req, args);
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Action não encontrada: ${path}`);
      return res.json({ status: 'success', value: {} });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Action ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// Rota de upload emulado para simular o Convex Storage
router.post('/convex_upload', express.raw({ type: '*/*', limit: '10mb' }), async (req, res) => {
  try {
    const bytes = req.body;
    if (!bytes || bytes.length === 0) {
      return res.status(400).json({ error: 'Nenhum dado enviado' });
    }

    const randomHex = crypto.randomBytes(16).toString('hex');
    const contentType = req.headers['content-type'] || 'image/jpeg';
    const ext = contentType.split('/')[1] || 'jpg';
    const sanitizedExt = ext === 'jpeg' ? 'jpg' : ext;
    const filename = `upload_${Date.now()}_${randomHex}.${sanitizedExt}`;

    const uploadDir = 'public/uploads';
    if (!fs.existsSync(uploadDir)) {
      fs.mkdirSync(uploadDir, { recursive: true });
    }

    const filePath = `${uploadDir}/${filename}`;
    fs.writeFileSync(filePath, bytes);

    console.log(`[Convex Emu] Arquivo salvo localmente: ${filePath}`);
    return res.json({ storageId: filename });
  } catch (err) {
    console.error('[Convex Emu] Erro no upload:', err.message);
    return res.status(500).json({ error: err.message });
  }
});

export default router;
