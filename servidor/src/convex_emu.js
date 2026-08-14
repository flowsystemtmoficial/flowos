import express from 'express';
import { pool } from './db.js';
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import { exec } from 'child_process';
import { createPixPayment } from './mercadopago.js';
import { generateFirstInstallationInvoice, generateNextMonthlyInvoice } from './billing_helpers.js';

// Garante que a coluna photo_url existe na tabela members do db_barberflow com tipo TEXT (suporte a base64)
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
    console.log('[MasterDB] Colunas de cor e finanças verificadas na tabela ecosystem_configs.');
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
    console.log('[MasterDB] Coluna photo_url verificada na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna photo_url na tabela auth_users:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_expenses ADD COLUMN IF NOT EXISTS metric VARCHAR(50) DEFAULT \'cac\'');
    console.log('[MasterDB] Coluna metric verificada na tabela gt_expenses.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna metric na tabela gt_expenses:', err.message);
  }

  // Migração: novas colunas de faturamento automático na tabela gt_invoices
  try {
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS due_date TIMESTAMP');
    await pool.query("ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS invoice_type VARCHAR(50) DEFAULT 'monthly'");
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS is_first_invoice BOOLEAN DEFAULT FALSE');
    // Retroativamente define due_date = created_at + 30 dias para faturas existentes sem vencimento
    await pool.query('UPDATE gt_invoices SET due_date = created_at + INTERVAL \'30 days\' WHERE due_date IS NULL');
    console.log('[MasterDB] Colunas de faturamento automático verificadas na tabela gt_invoices.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de faturamento automático:', err.message);
  }
})();
import util from 'util';
import jwt from 'jsonwebtoken';

const execPromise = util.promisify(exec);
const router = express.Router();

// Helper to convert DB objects (id, camelCase etc.) to Convex-compatible format (_id, timestamps)
function toConvex(row, prefix = '') {
  if (!row) return null;
  const result = {};
  for (const key of Object.keys(row)) {
    const val = row[key];
    
    let targetKey = key;
    if (key === 'id') {
      targetKey = '_id';
    } else {
      targetKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase());
    }

    if (val instanceof Date) {
      result[targetKey] = val.getTime();
    } else {
      result[targetKey] = val;
    }
  }
  return result;
}

// Helper: detect stops dynamically from points history
function detectStops(points) {
  const stops = [];
  let stopStartPoint = null;
  let stopEndPoint = null;
  const MIN_STOP_DURATION_MS = 3 * 60 * 1000; // 3 minutos

  for (let i = 0; i < points.length; i++) {
    const p = points[i];
    const isStationary = p.speed <= 2 || !p.ignition;
    
    if (isStationary) {
      if (!stopStartPoint) {
        stopStartPoint = p;
      }
      stopEndPoint = p;
    } else {
      if (stopStartPoint && stopEndPoint) {
        const duration = stopEndPoint.timestamp.getTime() - stopStartPoint.timestamp.getTime();
        if (duration >= MIN_STOP_DURATION_MS) {
          stops.push({
            lat: stopStartPoint.latitude,
            lng: stopStartPoint.longitude,
            startTime: stopStartPoint.timestamp.getTime(),
            endTime: stopEndPoint.timestamp.getTime(),
            durationString: formatDuration(duration)
          });
        }
      }
      stopStartPoint = null;
      stopEndPoint = null;
    }
  }

  // Se terminou o dia/periodo estacionado
  if (stopStartPoint && stopEndPoint) {
    const duration = stopEndPoint.timestamp.getTime() - stopStartPoint.timestamp.getTime();
    if (duration >= MIN_STOP_DURATION_MS) {
      stops.push({
        lat: stopStartPoint.latitude,
        lng: stopStartPoint.longitude,
        startTime: stopStartPoint.timestamp.getTime(),
        endTime: stopEndPoint.timestamp.getTime(),
        durationString: formatDuration(duration)
      });
    }
  }

  return stops;
}

function formatDuration(ms) {
  const mins = Math.round(ms / 60000);
  if (mins < 60) return `${mins} min`;
  const hours = Math.floor(mins / 60);
  const remainingMins = mins % 60;
  return remainingMins > 0 ? `${hours}h ${remainingMins}m` : `${hours}h`;
}

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';

// Helper: decodifica e verifica o JWT próprio (assinado com JWT_SECRET)
async function getUserEmailFromRequest(req) {
  // Se a requisição vem do painel administrativo (FlowOS Admin), ignora qualquer restrição de cliente
  const flavor = req.headers['x-app-flavor'];
  if (flavor === 'flowos') {
    return 'admin@flowos.com';
  }

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return null;
  }
  const token = authHeader.substring(7);
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    if (payload.sub) {
      // Busca o e-mail atual do banco de dados usando o ID do usuário
      const res = await pool.query('SELECT email FROM auth_users WHERE id = $1 LIMIT 1', [payload.sub]);
      if (res.rows.length > 0) {
        return res.rows[0].email;
      }
    }
    return payload.email || null;
  } catch (e) {
    console.error('[Convex Emu] Falha ao verificar JWT:', e.message);
    return null;
  }
}

// Resolve o organization_slug do usuário GrillFlow a partir do JWT
// Retorna { email, orgSlug, role } ou null se não autenticado
async function getGrillUserFromRequest(req) {
  const flavor = req.headers['x-app-flavor'];

  // Admin FlowOS tem acesso a tudo sem org
  if (flavor === 'flowos') {
    return { email: 'admin@flowos.com', orgSlug: null, role: 'admin' };
  }

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;

  const token = authHeader.substring(7);
  let email = null;
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    email = payload.email;
  } catch (e) {
    console.error('[Grill Emu] Falha ao verificar JWT:', e.message);
    return null;
  }

  if (!email) return null;

  if (email === 'admin@flowos.com') {
    try {
      const orgRes = await grillPool.query('SELECT slug FROM organizations LIMIT 1');
      const fallbackSlug = orgRes.rows[0]?.slug || null;
      return { email, orgSlug: fallbackSlug, role: 'admin' };
    } catch (e) {
      return { email, orgSlug: null, role: 'admin' };
    }
  }

  try {
    const result = await grillPool.query(
      'SELECT organization_slug, role FROM grill_users WHERE email = $1 LIMIT 1',
      [email]
    );
    if (result.rows.length === 0) return { email, orgSlug: null, role: null };
    return { email, orgSlug: result.rows[0].organization_slug, role: result.rows[0].role };
  } catch (err) {
    console.error('[Grill Emu] Erro ao buscar grill_user:', err.message);
    return null;
  }
}

// Extrai o flavor do app a partir do JWT (campo 'app')
function getAppFlavorFromRequest(req) {
  const flavor = req.headers['x-app-flavor'];
  if (flavor) {
    if (flavor === 'barber') return 'barberflow';
    return flavor;
  }
  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.substring(7);
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    return payload.app || null;
  } catch { return null; }
}

// Helper: verifica se o usuário é admin do rastreador (tracker_admin ou flowos_admin)
// Usa a coluna `role` do banco — mais seguro do que checar o email por texto
async function isTrackerAdmin(email) {
  if (!email) return false;
  if (email === 'admin@flowos.com') return true; // conta de sistema sempre é admin
  try {
    const res = await pool.query('SELECT role FROM auth_users WHERE email = $1 LIMIT 1', [email]);
    if (res.rows.length > 0) {
      const role = res.rows[0].role;
      return role === 'tracker_admin' || role === 'flowos_admin';
    }
  } catch (e) {
    console.error('[Convex Emu] Erro ao verificar role do usuário:', e.message);
  }
  return false;
}

// Resolve o organization_id do usuário BarberFlow a partir do JWT
// Retorna { email, orgId, orgSlug, role } ou null se não autenticado
async function getBarberUserFromRequest(req) {
  const flavor = req.headers['x-app-flavor'];

  // Admin FlowOS tem acesso a tudo sem org
  if (flavor === 'flowos') {
    return { email: 'admin@flowos.com', orgId: null, orgSlug: null, role: 'admin' };
  }

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;

  const token = authHeader.substring(7);
  let email = null;
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    email = payload.email;
  } catch (e) {
    console.error('[Barber Emu] Falha ao verificar JWT:', e.message);
    return null;
  }

  if (!email) return null;

  // flowos_admin: busca a primeira organização do BarberFlow
  if (email === 'admin@flowos.com') {
    try {
      const orgRes = await barberPool.query('SELECT id, slug FROM organizations LIMIT 1');
      const fallbackOrg = orgRes.rows[0] || null;
      return { email, orgId: fallbackOrg?.id || null, orgSlug: fallbackOrg?.slug || null, role: 'admin' };
    } catch (e) {
      return { email, orgId: null, orgSlug: null, role: 'admin' };
    }
  }

  // Verifica o role do token para tratar admins de barbearia
  const token2 = authHeader.substring(7);
  let tokenRole = null;
  try {
    const payload2 = jwt.verify(token2, JWT_SECRET);
    tokenRole = payload2.role;
  } catch (_) {}

  // barber_admin: busca a organização direto, sem depender da tabela users do db_barberflow
  if (tokenRole === 'barber_admin' || tokenRole === 'flowos_admin') {
    try {
      // Tenta encontrar organização pelo email do usuário em auth_users (via organization_slug)
      // Primeiro verifica se tem organizacao no barberflow
      const orgRes = await barberPool.query('SELECT id, slug, name FROM organizations LIMIT 1');
      const org = orgRes.rows[0] || null;
      return { email, orgId: org?.id || null, orgSlug: org?.slug || null, orgName: org?.name || null, role: tokenRole };
    } catch (e) {
      return { email, orgId: null, orgSlug: null, role: tokenRole };
    }
  }

  try {
    const result = await barberPool.query(
      'SELECT id, organization_id, role FROM users WHERE email = $1 LIMIT 1',
      [email]
    );
    if (result.rows.length === 0) return { email, orgId: null, orgSlug: null, role: null };
    const row = result.rows[0];
    const orgId = row.organization_id;
    if (!orgId) return { email, orgId: null, orgSlug: null, role: row.role };
    const orgRes = await barberPool.query('SELECT id, slug, name FROM organizations WHERE id = $1 LIMIT 1', [orgId]);
    const org = orgRes.rows[0] || null;
    return { email, orgId: orgId, orgSlug: org?.slug || null, orgName: org?.name || null, role: row.role };
  } catch (err) {
    console.error('[Barber Emu] Erro ao buscar barber_user:', err.message);
    return null;
  }
}

// Coleta estatísticas em tempo real da VPS via comandos nativos do Linux
async function getVpsMetrics() {
  const metrics = {
    uptime: '',
    cpu: { usedPercent: 0 },
    memory: { totalMb: 0, usedMb: 0, freeMb: 0, swapTotalMb: 0, swapUsedMb: 0 },
    disk: { size: '', used: '', avail: '', usePercent: 0 },
    pm2: [],
    tcpConnections: 0,
    timestamp: Date.now()
  };

  try {
    // 1. Uptime
    const { stdout: uptimeOut } = await execPromise('uptime');
    metrics.uptime = uptimeOut.trim();

    // 2. Uso de CPU
    const { stdout: cpuOut } = await execPromise("top -bn1 | grep 'Cpu(s)'");
    const idleMatch = cpuOut.match(/(\d+\.?\d*)\s*id/);
    if (idleMatch) {
      metrics.cpu.usedPercent = Math.max(0, 100 - parseFloat(idleMatch[1]));
    }

    // 3. Uso de Memória (free -m)
    const { stdout: memOut } = await execPromise('free -m');
    const lines = memOut.split('\n');
    const memInfo = lines[1].split(/\s+/);
    if (memInfo.length >= 4) {
      metrics.memory.totalMb = parseInt(memInfo[1]);
      metrics.memory.usedMb = parseInt(memInfo[2]);
      metrics.memory.freeMb = parseInt(memInfo[3]);
    }
    if (lines[2]) {
      const swapInfo = lines[2].split(/\s+/);
      if (swapInfo.length >= 3) {
        metrics.memory.swapTotalMb = parseInt(swapInfo[1]);
        metrics.memory.swapUsedMb = parseInt(swapInfo[2]);
      }
    }

    // 4. Espaço em Disco (df -h /)
    const { stdout: diskOut } = await execPromise('df -h /');
    const diskLines = diskOut.trim().split('\n');
    if (diskLines[1]) {
      const diskInfo = diskLines[1].split(/\s+/);
      if (diskInfo.length >= 5) {
        metrics.disk.size = diskInfo[1];
        metrics.disk.used = diskInfo[2];
        metrics.disk.avail = diskInfo[3];
        metrics.disk.usePercent = parseInt(diskInfo[4].replace('%', ''));
      }
    }

    // 5. Conexões TCP ativas na porta 5000 do J16
    const { stdout: tcpOut } = await execPromise('ss -t -a state established | grep :5000 | wc -l');
    metrics.tcpConnections = parseInt(tcpOut.trim()) || 0;

    // 6. Processos PM2 ativos
    try {
      const { stdout: pm2Out } = await execPromise('pm2 jlist');
      const pm2Data = JSON.parse(pm2Out);
      metrics.pm2 = pm2Data.map(p => ({
        name: p.name,
        status: p.pm2_env.status,
        uptime: Math.round((Date.now() - p.pm2_env.pm_uptime) / 1000),
        restarts: p.pm2_env.restart_time,
        memory: Math.round(p.monit.memory / (1024 * 1024)), // MB
        cpu: p.monit.cpu
      }));
    } catch (_) {
      // Ignora erro se PM2 não estiver configurado
    }
  } catch (e) {
    console.error('[VPS Metrics] Erro ao buscar métricas:', e.message);
  }

  return metrics;
}

// ── 1. ROTA DE QUERIES ────────────────────────────────────────────────────────
router.post('/query', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Query: ${path}`, args);

  try {
    let value = null;

    if (path === 'system:getVpsMetrics') {
      value = await getVpsMetrics();
    }
    else if (path === 'gt_billing:getSubscription') {
      const email = await getUserEmailFromRequest(req);
      if (!email) {
        return res.status(401).json({ status: 'error', errorMessage: 'Não autenticado' });
      }
      const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length === 0) {
        value = null;
      } else {
        const clientId = clientRes.rows[0].id;
        const subRes = await pool.query(
          "SELECT * FROM gt_subscriptions WHERE client_id = $1 AND status = 'active' ORDER BY expires_at DESC LIMIT 1",
          [clientId]
        );
        const sub = subRes.rows.length > 0 ? toConvex(subRes.rows[0]) : null;

        // Calcula status de inadimplência baseado na fatura mais antiga pendente/vencida
        const overdueRes = await pool.query(
          `SELECT due_date, invoice_type FROM gt_invoices
           WHERE client_id = $1 AND status = 'pending'
           ORDER BY due_date ASC LIMIT 1`,
          [clientId]
        );

        let isBlocked = false;
        let daysOverdue = 0;
        let hasPendingInvoice = overdueRes.rows.length > 0;
        let pendingDueDate = null;

        if (hasPendingInvoice && overdueRes.rows[0].due_date) {
          const dueDate = new Date(overdueRes.rows[0].due_date);
          const now = new Date();
          const diffMs = now.getTime() - dueDate.getTime();
          daysOverdue = Math.floor(diffMs / (1000 * 60 * 60 * 24));
          isBlocked = daysOverdue >= 3;
          pendingDueDate = dueDate.getTime();
        }

        // Verifica se é o primeiro acesso (nunca pagou nenhuma fatura)
        const paidRes = await pool.query(
          "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1",
          [clientId]
        );
        const isFirstAccess = paidRes.rows.length === 0;

        // Verifica se tem fatura de instalação pendente
        const firstInvRes = await pool.query(
          "SELECT id FROM gt_invoices WHERE client_id = $1 AND is_first_invoice = TRUE LIMIT 1",
          [clientId]
        );
        const hasInstallationInvoice = firstInvRes.rows.length > 0;

        if (isFirstAccess) {
          isBlocked = true;
        }

        value = sub ? {
          ...sub,
          isBlocked,
          daysOverdue,
          hasPendingInvoice,
          pendingDueDate,
          isFirstAccess,
          hasInstallationInvoice
        } : {
          _id: null,
          status: 'inactive',
          isBlocked,
          daysOverdue,
          hasPendingInvoice,
          pendingDueDate,
          isFirstAccess,
          hasInstallationInvoice
        };
      }
    }
    else if (path === 'gt_billing:checkOverdueStatus') {
      // Query leve para checar se o app deve ser bloqueado (chamado na abertura do app)
      const email = await getUserEmailFromRequest(req);
      if (!email) {
        return res.json({ status: 'success', value: { isBlocked: false, daysOverdue: 0, hasPendingInvoice: false, isFirstAccess: false, hasInstallationInvoice: false } });
      }
      const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length === 0) {
        value = { isBlocked: false, daysOverdue: 0, hasPendingInvoice: false, isFirstAccess: false, hasInstallationInvoice: false };
      } else {
        const clientId = clientRes.rows[0].id;
        const overdueRes = await pool.query(
          `SELECT due_date FROM gt_invoices
           WHERE client_id = $1 AND status = 'pending'
           ORDER BY due_date ASC LIMIT 1`,
          [clientId]
        );
        let isBlocked = false;
        let daysOverdue = 0;
        const hasPendingInvoice = overdueRes.rows.length > 0;
        let pendingDueDate = null;
        if (hasPendingInvoice && overdueRes.rows[0].due_date) {
          const dueDate = new Date(overdueRes.rows[0].due_date);
          const now = new Date();
          const diffMs = now.getTime() - dueDate.getTime();
          daysOverdue = Math.floor(diffMs / (1000 * 60 * 60 * 24));
          isBlocked = daysOverdue >= 3;
          pendingDueDate = dueDate.getTime();
        }

        // Verifica se é o primeiro acesso (nunca pagou nenhuma fatura)
        const paidRes = await pool.query(
          "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1",
          [clientId]
        );
        const isFirstAccess = paidRes.rows.length === 0;

        // Verifica se tem fatura de instalação pendente
        const firstInvRes = await pool.query(
          "SELECT id FROM gt_invoices WHERE client_id = $1 AND is_first_invoice = TRUE LIMIT 1",
          [clientId]
        );
        const hasInstallationInvoice = firstInvRes.rows.length > 0;

        // Se for primeiro acesso (nunca pagou nenhuma fatura), bloqueia imediatamente
        if (isFirstAccess) {
          isBlocked = true;
        }

        value = { isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice };
      }
    }
    else if (path === 'gt_billing:getInvoices') {
      const email = await getUserEmailFromRequest(req);
      if (!email) {
        return res.status(401).json({ status: 'error', errorMessage: 'Não autenticado' });
      }
      const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length === 0) {
        value = [];
      } else {
        const clientId = clientRes.rows[0].id;
        const invRes = await pool.query(
          "SELECT * FROM gt_invoices WHERE client_id = $1 ORDER BY due_date DESC NULLS LAST, created_at DESC",
          [clientId]
        );
        value = invRes.rows.map(row => toConvex(row));
      }
    }
    else if (path === 'gt_billing:listAllInvoices') {
      try {
        const invRes = await pool.query(
          `SELECT i.*, c.name as "clientName", c.email as "clientEmail", s.plan as "planName"
           FROM gt_invoices i
           LEFT JOIN gt_clients c ON i.client_id = c.id
           LEFT JOIN gt_subscriptions s ON i.subscription_id = s.id
           ORDER BY i.created_at DESC`
        );
        value = invRes.rows.map(row => toConvex(row));
      } catch (e) {
        console.error('[Convex Emu] Erro ao buscar todas as invoices:', e.message);
        value = [];
      }
    }
    else if (path === 'system:getConfigByEcosystem') {
      const ecosystem = args.ecosystem;
      const host = req.headers.host || '167.172.136.42:4000';
      const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
      const baseUrl = `${protocol}://${host}`;

      try {
        const result = await pool.query(
          'SELECT * FROM ecosystem_configs WHERE ecosystem = $1 LIMIT 1',
          [ecosystem]
        );
        if (result.rows.length > 0) {
          const row = result.rows[0];
          value = {
            _id: row.ecosystem,
            ecosystem: row.ecosystem,
            convexUrl: row.convex_url || baseUrl,
            googleMapsKey: row.google_maps_key || "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
            logoUrl: row.logo_url,
            videoUrl: row.video_url,
            primaryColor: row.primary_color || null,
            monthlyPrice: row.monthly_price != null ? parseFloat(row.monthly_price) : null,
            setupFee: row.setup_fee != null ? parseFloat(row.setup_fee) : null,
            marginPercent: row.margin_percent != null ? parseFloat(row.margin_percent) : null,
            updatedAt: row.updated_at.getTime()
          };
        } else {
          value = {
            _id: ecosystem,
            ecosystem: ecosystem,
            convexUrl: baseUrl,
            googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
            logoUrl: null,
            videoUrl: null,
            primaryColor: null,
            updatedAt: Date.now()
          };
        }
      } catch (e) {
        console.error('[Convex Emu] Erro ao buscar config:', e.message);
        value = {
          _id: ecosystem,
          ecosystem: ecosystem,
          convexUrl: baseUrl,
          googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
          logoUrl: null,
          videoUrl: null,
          primaryColor: null,
          updatedAt: Date.now()
        };
      }
    } 
    else if (path === 'gt_tasks:list') {
      let result;
      if (args.productId) {
        result = await pool.query('SELECT * FROM gt_tasks WHERE product_id = $1 ORDER BY created_at ASC', [args.productId]);
      } else {
        result = await pool.query('SELECT * FROM gt_tasks ORDER BY created_at ASC');
      }
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_expenses:list') {
      let result;
      if (args.productId) {
        result = await pool.query('SELECT * FROM gt_expenses WHERE product_id = $1 ORDER BY date DESC, created_at DESC', [args.productId]);
      } else {
        result = await pool.query('SELECT * FROM gt_expenses ORDER BY date DESC, created_at DESC');
      }
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_clients:list') {
      const result = await pool.query('SELECT * FROM gt_clients ORDER BY created_at DESC');
      value = result.rows.map(row => toConvex(row));
    } 
    else if (path === 'gt_clients:get') {
      const result = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [args.id]);
      value = toConvex(result.rows[0]);
    } 
    else if (path === 'gt_commands:get') {
      const result = await pool.query('SELECT * FROM gt_commands WHERE id = $1', [args.id]);
      value = result.rows.length > 0 ? toConvex(result.rows[0]) : null;
    } 
    else if (path === 'gt_vehicles:list') {
      const email = await getUserEmailFromRequest(req) || 'admin@flowos.com';
      let result;
      
      if (email === 'admin@flowos.com' || email.includes('admin')) {
        result = await pool.query('SELECT * FROM gt_vehicles ORDER BY created_at DESC');
      } else {
        // Multi-tenant: Busca apenas veículos do cliente autenticado
        const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          result = await pool.query('SELECT * FROM gt_vehicles WHERE client_id = $1 ORDER BY created_at DESC', [clientId]);
        } else {
          result = { rows: [] };
        }
      }

      const enriched = [];
      for (const row of result.rows) {
        const vehicle = toConvex(row);
        if (row.client_id) {
          const clientRes = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [row.client_id]);
          vehicle.client = toConvex(clientRes.rows[0]);
        } else {
          vehicle.client = null;
        }
        enriched.push(vehicle);
      }
      value = enriched;
    } 
    else if (path === 'gt_trackers:list') {
      const email = await getUserEmailFromRequest(req) || 'admin@flowos.com';
      let result;

      const isAdmin = await isTrackerAdmin(email);
      console.log(`[TrackingProvider] gt_trackers:list — email: ${email}, isAdmin: ${isAdmin}`);

      if (isAdmin) {
        result = await pool.query('SELECT * FROM gt_trackers ORDER BY created_at DESC');
      } else {
        // Multi-tenant: Busca apenas rastreadores dos veículos do cliente autenticado
        const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          result = await pool.query(
            `SELECT t.* FROM gt_trackers t
             INNER JOIN gt_vehicles v ON t.vehicle_id = v.id
             WHERE v.client_id = $1
             ORDER BY t.created_at DESC`,
            [clientId]
          );
        } else {
          result = { rows: [] };
        }
      }

      const enriched = [];
      for (const row of result.rows) {
        const tracker = toConvex(row);
        if (row.vehicle_id) {
          const vehicleRes = await pool.query('SELECT * FROM gt_vehicles WHERE id = $1', [row.vehicle_id]);
          const vehicle = toConvex(vehicleRes.rows[0]);
          if (vehicle && vehicleRes.rows[0].client_id) {
            const clientRes = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [vehicleRes.rows[0].client_id]);
            vehicle.client = toConvex(clientRes.rows[0]);
          }
          tracker.vehicle = vehicle;
        } else {
          tracker.vehicle = null;
        }
        enriched.push(tracker);
      }
      value = enriched;
    }
    else if (path === 'gt_alerts:list') {
      const email = await getUserEmailFromRequest(req) || 'admin@flowos.com';
      let result;

      const isAdmin = await isTrackerAdmin(email);

      if (isAdmin) {
        result = await pool.query('SELECT * FROM gt_alerts ORDER BY created_at DESC LIMIT 100');
      } else {
        const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          result = await pool.query(
            `SELECT a.* FROM gt_alerts a
             INNER JOIN gt_vehicles v ON a.vehicle_id = v.id
             WHERE v.client_id = $1
             ORDER BY a.created_at DESC LIMIT 50`,
            [clientId]
          );
        } else {
          result = { rows: [] };
        }
      }
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_trips:listByVehicle') {
      const limitDate = new Date();
      limitDate.setDate(limitDate.getDate() - 7);
      const result = await pool.query(
        'SELECT * FROM gt_trips WHERE vehicle_id = $1 AND start_time >= $2 ORDER BY start_time DESC',
        [args.vehicleId, limitDate]
      );
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_trips:getTripRoute') {
      const tripRes = await pool.query(
        'SELECT vehicle_id, start_time, end_time FROM gt_trips WHERE id = $1 LIMIT 1',
        [args.tripId]
      );
      if (tripRes.rows.length === 0) {
        value = { route: [] };
      } else {
        const trip = tripRes.rows[0];
        const endTime = trip.end_time || new Date();
        const historyRes = await pool.query(
          `SELECT latitude, longitude, speed, timestamp 
           FROM gt_history_readable 
           WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
           ORDER BY timestamp ASC`,
          [trip.vehicle_id, trip.start_time, endTime]
        );
        value = {
          route: historyRes.rows.map(row => toConvex(row))
        };
      }
    }
    else if (path === 'gt_history:getVehicleHistory') {
      const { vehicleId, timestampRange } = args;
      if (!vehicleId || !timestampRange) {
        value = [];
      } else {
        const limitDate = new Date();
        limitDate.setDate(limitDate.getDate() - 7);
        let start = new Date(timestampRange.start);
        if (start < limitDate) {
          start = limitDate;
        }
        const end = new Date(timestampRange.end);
        const historyRes = await pool.query(
          `SELECT latitude, longitude, speed, timestamp 
           FROM gt_history_readable 
           WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
           ORDER BY timestamp ASC`,
          [vehicleId, start, end]
        );
        value = historyRes.rows.map(row => toConvex(row));
      }
    }
    else if (path === 'gt_history:getVehicleStops') {
      const { vehicleId, timestampRange } = args;
      if (!vehicleId || !timestampRange) {
        value = [];
      } else {
        const limitDate = new Date();
        limitDate.setDate(limitDate.getDate() - 7);
        let start = new Date(timestampRange.start);
        if (start < limitDate) {
          start = limitDate;
        }
        const end = new Date(timestampRange.end);
        const historyRes = await pool.query(
          `SELECT latitude, longitude, speed, ignition, timestamp 
           FROM gt_history_readable 
           WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
           ORDER BY timestamp ASC`,
          [vehicleId, start, end]
        );
        
        const points = historyRes.rows.map(row => ({
          latitude: parseFloat(row.latitude),
          longitude: parseFloat(row.longitude),
          speed: parseFloat(row.speed),
          ignition: row.ignition,
          timestamp: row.timestamp
        }));
        
        value = detectStops(points);
      }
    }
    else if (path === 'api:getUserContext') {
      const appFlavor = getAppFlavorFromRequest(req);
      const email = await getUserEmailFromRequest(req) || 'admin@flowos.com';
      console.log(`[Convex Emu] Context requested for: ${email} (flavor: ${appFlavor})`);

      // BarberFlow: busca contexto no db_barberflow
      if (appFlavor === 'barberflow') {
        const barberUser = await getBarberUserFromRequest(req);
        if (!barberUser) {
          value = { user: null, organization: null };
        } else if (barberUser.orgId) {
          const orgRes = await barberPool.query('SELECT * FROM organizations WHERE id = $1 LIMIT 1', [barberUser.orgId]);
          const org = orgRes.rows[0] || null;
          const userRes = await barberPool.query('SELECT * FROM users WHERE email = $1 LIMIT 1', [barberUser.email]);
          const u = userRes.rows[0] || null;
          value = {
            user: u ? {
              _id: u.id,
              name: u.name,
              email: u.email,
              role: u.role,
              needsPasswordChange: u.needs_password_change || false
            } : { _id: null, name: barberUser.email, email: barberUser.email, role: barberUser.role, needsPasswordChange: false },
            organization: org ? { _id: org.id, name: org.name, slug: org.slug } : null
          };
        } else {
          value = {
            user: { _id: null, name: barberUser.email, email: barberUser.email, role: barberUser.role, needsPasswordChange: false },
            organization: null
          };
        }
      } else if (await isTrackerAdmin(email)) {
        const authUserRes = await pool.query('SELECT username, photo_url FROM auth_users WHERE email = $1 LIMIT 1', [email]);
        const dbUsername = authUserRes.rows.length > 0 ? authUserRes.rows[0].username : '';
        const dbPhotoUrl = authUserRes.rows.length > 0 ? authUserRes.rows[0].photo_url : null;
        value = {
          user: {
            _id: "00000000-0000-0000-0000-000000000000",
            name: dbUsername || "System Admin",
            email: email,
            role: "Admin",
            photoUrl: dbPhotoUrl,
            needsPasswordChange: false
          },
          organization: {
            _id: "00000000-0000-0000-0000-000000000001",
            name: "FlowOS Corporation",
            slug: "flowos"
          }
        };
      } else {
        const clientRes = await pool.query('SELECT * FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const client = clientRes.rows[0];
          const authUserRes = await pool.query('SELECT username FROM auth_users WHERE email = $1 LIMIT 1', [email]);
          const username = authUserRes.rows.length > 0 ? authUserRes.rows[0].username : '';
          value = {
            user: {
              _id: client.id,
              name: client.name,
              email: client.email,
              phone: client.phone || '',
              username: username || '',
              role: "Client",
              photoUrl: client.photo_url || null,
              needsPasswordChange: false
            },
            organization: {
              _id: "client_org_id",
              name: client.name,
              slug: client.id
            }
          };
        } else {
          value = {
            user: {
              _id: "fallback_client_id",
              name: "Client",
              email: email,
              role: "Client",
              needsPasswordChange: false
            },
            organization: null
          };
        }
      }
    }

    // ── BARBER FLOW QUERIES ───────────────────────────────────────────────────
    else if (path === 'api:getMembers') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) {
        value = [];
      } else {
        const result = await barberPool.query(
          'SELECT * FROM members WHERE organization_id = $1 ORDER BY created_at DESC',
          [barberUser.orgId]
        );
        value = result.rows.map(r => ({
          _id: r.id,
          name: r.name,
          email: r.email,
          phone: r.phone,
          role: r.role,
          username: r.username,
          needsPasswordChange: r.needs_password_change,
          organizationId: r.organization_id,
          commissionPercentage: r.commission_percentage,
          createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
        }));
      }
    }
    else if (path === 'api:getServices') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) {
        value = [];
      } else {
        const result = await barberPool.query(
          'SELECT * FROM services WHERE organization_id = $1 ORDER BY created_at DESC',
          [barberUser.orgId]
        );
        value = result.rows.map(r => ({
          _id: r.id,
          name: r.name,
          description: r.description,
          priceCents: r.price_cents,
          durationMinutes: r.duration_minutes,
          active: r.active,
          categoryId: r.category_id,
          assignedBarbers: r.assigned_barbers || [],
          photoUrl: r.photo_url,
          organizationId: r.organization_id,
          createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
        }));
      }
    }
    else if (path === 'api:getCategories') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) {
        value = [];
      } else {
        const result = await barberPool.query(
          'SELECT * FROM categories WHERE organization_id = $1 ORDER BY name ASC',
          [barberUser.orgId]
        );
        value = result.rows.map(r => ({
          _id: r.id,
          name: r.name,
          organizationId: r.organization_id
        }));
      }
    }
    else if (path === 'api:getAppointments') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) {
        value = [];
      } else {
        const result = await barberPool.query(
          'SELECT * FROM appointments WHERE organization_id = $1 ORDER BY created_at DESC',
          [barberUser.orgId]
        );
        value = result.rows.map(r => ({
          _id: r.id,
          customerName: r.customer_name,
          service: r.service,
          time: r.time,
          barber: r.barber,
          date: r.date,
          organizationId: r.organization_id,
          _creationTime: r.created_at ? new Date(r.created_at).getTime() : 0
        }));
      }
    }
    else if (path === 'api:getTransactions') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) {
        value = [];
      } else {
        const result = await barberPool.query(
          'SELECT * FROM transactions WHERE organization_id = $1 ORDER BY date DESC, created_at DESC',
          [barberUser.orgId]
        );
        value = result.rows.map(r => ({
          _id: r.id,
          title: r.title,
          type: r.type,
          amountCents: r.amount_cents,
          date: r.date ? new Date(r.date).getTime() : 0,
          memberId: r.member_id,
          category: r.category,
          referenceMonth: r.reference_month,
          paymentDate: r.payment_date ? new Date(r.payment_date).getTime() : null,
          observations: r.observations,
          organizationId: r.organization_id,
          createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
        }));
      }
    }

    // ── GRILL FLOW QUERIES ────────────────────────────────────────────────────
    else if (path === 'grill:getUserContext') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser) {
        return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      }

      if (grillUser.role === 'admin' && !grillUser.orgSlug) {
        value = {
          user: { email: grillUser.email, role: 'admin' },
          organization: null
        };
      } else if (!grillUser.orgSlug) {
        // Usuário Firebase existe mas ainda não tem org no GrillFlow
        value = { user: { email: grillUser.email, role: null }, organization: null };
      } else {
        const orgRes = await grillPool.query(
          'SELECT id, name, slug FROM organizations WHERE slug = $1 LIMIT 1',
          [grillUser.orgSlug]
        );
        const org = orgRes.rows[0] || null;
        value = {
          user: { email: grillUser.email, role: grillUser.role },
          organization: org ? { _id: org.id, name: org.name, slug: org.slug } : null
        };
      }
    }
    else if (path === 'grill:getTables') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        'SELECT * FROM grill_tables WHERE organization_slug = $1 ORDER BY table_number ASC',
        [grillUser.orgSlug]
      );
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getActiveOrders') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        `SELECT o.* FROM grill_orders o
         INNER JOIN grill_tables t ON t.id = o.table_id
         WHERE t.organization_slug = $1
           AND o.status IN ('preparando', 'entregue')
         ORDER BY o.created_at ASC`,
        [grillUser.orgSlug]
      );
      // Inclui tableNumber no retorno para facilitar o agrupamento no Flutter
      const enriched = [];
      for (const row of result.rows) {
        const order = toConvex(row);
        const tableRes = await grillPool.query('SELECT table_number FROM grill_tables WHERE id = $1', [row.table_id]);
        order.tableNumber = tableRes.rows[0]?.table_number ?? null;
        enriched.push(order);
      }
      value = enriched;
    }
    else if (path === 'grill:getMenuItems') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const { categoria } = args || {};
      let query, params;
      if (categoria && categoria !== 'Todos') {
        query = 'SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND categoria = $2 AND ativo = true ORDER BY nome ASC';
        params = [grillUser.orgSlug, categoria];
      } else {
        query = 'SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true ORDER BY categoria, nome ASC';
        params = [grillUser.orgSlug];
      }
      const result = await grillPool.query(query, params);
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getMenuCategories') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      
      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_menu_categories (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          nome VARCHAR(255) NOT NULL,
          ativo BOOLEAN DEFAULT true,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        )
      `);

      const { rows } = await grillPool.query(
        'SELECT * FROM grill_menu_categories WHERE organization_slug = $1 AND ativo = true ORDER BY nome ASC',
        [grillUser.orgSlug]
      );

      if (rows.length === 0) {
        // Se estiver vazia, migra as categorias existentes nos produtos para a nova tabela
        const distinctRes = await grillPool.query(
          'SELECT DISTINCT categoria FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true ORDER BY categoria ASC',
          [grillUser.orgSlug]
        );
        for (const r of distinctRes.rows) {
          if (r.categoria) {
            await grillPool.query(
              'INSERT INTO grill_menu_categories (organization_slug, nome) VALUES ($1, $2)',
              [grillUser.orgSlug, r.categoria]
            );
          }
        }
        
        const retry = await grillPool.query(
          'SELECT * FROM grill_menu_categories WHERE organization_slug = $1 AND ativo = true ORDER BY nome ASC',
          [grillUser.orgSlug]
        );
        value = retry.rows.map(r => ({ _id: r.id, nome: r.nome }));
      } else {
        value = rows.map(r => ({ _id: r.id, nome: r.nome }));
      }
    }
    else if (path === 'grill:createMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { nome } = args;
      await grillPool.query(
        'INSERT INTO grill_menu_categories (organization_slug, nome) VALUES ($1, $2)',
        [grillUser.orgSlug, nome]
      );
      value = null;
    }
    else if (path === 'grill:updateMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { id, nome } = args;
      
      // Buscar nome antigo para atualizar os produtos
      const catRes = await grillPool.query('SELECT nome FROM grill_menu_categories WHERE id = $1 AND organization_slug = $2', [id, grillUser.orgSlug]);
      if (catRes.rows.length > 0) {
         const oldName = catRes.rows[0].nome;
         await grillPool.query('UPDATE grill_menu_categories SET nome = $1, updated_at = NOW() WHERE id = $2', [nome, id]);
         // Update items that had the old category name
         await grillPool.query('UPDATE grill_menu_items SET categoria = $1, updated_at = NOW() WHERE categoria = $2 AND organization_slug = $3', [nome, oldName, grillUser.orgSlug]);
      }
      value = null;
    }
    else if (path === 'grill:removeMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { id } = args;
      await grillPool.query('DELETE FROM grill_menu_categories WHERE id = $1 AND organization_slug = $2', [id, grillUser.orgSlug]);
      value = null;
    }
    else if (path === 'grill:listOrganizations') {
      const { rows } = await grillPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
      value = rows.map(r => ({
        _id: r.id,
        name: r.name,
        slug: r.slug,
        created_at: r.created_at
      }));
    }
    else if (path === 'grill:getStrategicData') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: null });

      const result = await grillPool.query(
        `SELECT o.items, o.created_at
         FROM grill_orders o
         INNER JOIN grill_tables t ON t.id = o.table_id
         WHERE t.organization_slug = $1
           AND DATE(o.created_at AT TIME ZONE 'America/Sao_Paulo') = CURRENT_DATE`,
        [grillUser.orgSlug]
      );

      let totalRevenue = 0;
      let totalItems = 0;
      const salesByHour = Array(24).fill(0);
      let categoryCarnes = 0;
      let categoryBebidas = 0;
      let categoryExtras = 0;

      for (const row of result.rows) {
        let orderTotal = 0;
        const items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
        
        for (const item of items) {
          const lineTotal = item.preco * item.qtd;
          orderTotal += lineTotal;
          totalItems += item.qtd;

          const nomeUpper = item.nome.toUpperCase();
          if (nomeUpper.includes("CERVEJA") || nomeUpper.includes("ÁGUA") || nomeUpper.includes("AGUA") || nomeUpper.includes("SUCO") || nomeUpper.includes("REFRI") || nomeUpper.includes("COCA") || nomeUpper.includes("GUARANÁ")) {
            categoryBebidas += lineTotal;
          } else if (nomeUpper.includes("PICANHA") || nomeUpper.includes("MAMINHA") || nomeUpper.includes("ALCATRA") || nomeUpper.includes("FRALDINHA") || nomeUpper.includes("CARNE") || nomeUpper.includes("COSTELA") || nomeUpper.includes("CHURRASCO") || nomeUpper.includes("CONTRA FILÉ") || nomeUpper.includes("BIFE")) {
            categoryCarnes += lineTotal;
          } else {
            categoryExtras += lineTotal;
          }
        }
        totalRevenue += orderTotal;

        const orderDate = new Date(row.created_at);
        const hour = orderDate.getHours();
        salesByHour[hour] += orderTotal;
      }

      const totalOrders = result.rows.length;
      const ticketMedio = totalOrders > 0 ? totalRevenue / totalOrders : 0;

      value = {
        totalRevenue,
        ticketMedio,
        customersServed: totalOrders,
        salesByHour,
        categories: {
          carnes: categoryCarnes,
          bebidas: categoryBebidas,
          extras: categoryExtras,
        }
      };
    }
    else if (path === 'grill:getEmployees') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        'SELECT * FROM grill_employees WHERE organization_slug = $1 ORDER BY nome ASC',
        [grillUser.orgSlug]
      );
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getFinanceData') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: null });
      
      const { rows } = await grillPool.query(
        `SELECT type, amount, date, description, category, id 
         FROM grill_transactions 
         WHERE organization_slug = $1 
         ORDER BY date DESC`,
        [grillUser.orgSlug]
      );
      
      let totalRevenue = 0;
      let totalExpenses = 0;
      
      const today = new Date();
      const startOfMonth = new Date(today.getFullYear(), today.getMonth(), 1);
      
      const weekData = [0, 0, 0, 0, 0, 0, 0]; // Sun to Sat revenue
      const weekExpensesData = [0, 0, 0, 0, 0, 0, 0]; // Sun to Sat expenses
      const startOfWeek = new Date(today);
      startOfWeek.setDate(today.getDate() - today.getDay());
      startOfWeek.setHours(0, 0, 0, 0);

      const recentTransactions = [];

      for (const r of rows) {
        const txDate = new Date(r.date);
        recentTransactions.push({
           _id: r.id,
           type: r.type,
           amount: r.amount,
           description: r.description,
           category: r.category,
           date: txDate.getTime(),
        });

        if (txDate >= startOfMonth) {
           if (r.type === 'income') totalRevenue += r.amount;
           else if (r.type === 'expense') totalExpenses += r.amount;
        }

        if (txDate >= startOfWeek) {
           const day = txDate.getDay(); // 0 is Sunday
           // FlChart wants Mon(0)-Sun(6). Let's convert Sun=0..Sat=6 to Mon=0..Sun=6
           let convertedDay = day - 1;
           if (convertedDay < 0) convertedDay = 6;
           
           if (r.type === 'income') weekData[convertedDay] += r.amount;
           else if (r.type === 'expense') weekExpensesData[convertedDay] += r.amount;
        }
      }

      const balance = totalRevenue - totalExpenses;
      
      value = {
         balance,
         totalRevenue,
         totalExpenses,
         recentTransactions: recentTransactions.slice(0, 10),
         chart: {
            income: weekData,
            expenses: weekExpensesData
         }
      };
    }

    else if (path === 'grill:getCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });

      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_caixas (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          status VARCHAR(50) NOT NULL,
          opened_by VARCHAR(255),
          opened_at TIMESTAMP,
          closed_at TIMESTAMP,
          initial_balance DECIMAL(10,2) DEFAULT 0,
          current_balance DECIMAL(10,2) DEFAULT 0
        )
      `);

      // Busca o caixa aberto atual
      const { rows } = await grillPool.query(
        'SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = $2 ORDER BY opened_at DESC LIMIT 1',
        [grillUser.orgSlug, 'aberto']
      );

      value = rows.length > 0 ? rows[0] : null;
    }

    return res.json({ status: 'success', value });

  } catch (err) {
    console.error(`[Convex Emu Error] Query ${path}:`, err.message);
    return res.json({ status: 'error', errorMessage: err.message });
  }
});

// ── 2. ROTA DE MUTATIONS ──────────────────────────────────────────────────────
router.post('/mutation', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Mutation: ${path}`, args);

  try {
    let value = null;

    if (path === 'system:updateEcosystemVisuals') {
      const { ecosystem, logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent } = args;
      await pool.query(
        `INSERT INTO ecosystem_configs (ecosystem, logo_url, video_url, primary_color, monthly_price, setup_fee, margin_percent, updated_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
         ON CONFLICT (ecosystem) 
         DO UPDATE SET logo_url = $2, video_url = $3, primary_color = $4, monthly_price = $5, setup_fee = $6, margin_percent = $7, updated_at = NOW()`,
        [
          ecosystem,
          logoUrl || null,
          videoUrl || null,
          primaryColor || null,
          monthlyPrice != null ? parseFloat(monthlyPrice) : 0.0,
          setupFee != null ? parseFloat(setupFee) : 0.0,
          marginPercent != null ? parseFloat(marginPercent) : 0.0
        ]
      );
      value = true;
    }
    else if (path === 'gt_billing:createPayment') {
      const email = await getUserEmailFromRequest(req);
      if (!email) {
        return res.status(401).json({ status: 'error', errorMessage: 'Não autenticado' });
      }
      const clientRes = await pool.query('SELECT * FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length === 0) {
        throw new Error('Cliente não encontrado.');
      }
      const client = clientRes.rows[0];

      // Determina se é fatura de instalação (primeiro acesso) ou mensalidade normal
      const { invoiceType = 'monthly', existingInvoiceId } = args;

      if (existingInvoiceId) {
        // Busca a fatura específica pendente do cliente
        const invoiceRes = await pool.query(
          "SELECT * FROM gt_invoices WHERE id = $1 AND client_id = $2 LIMIT 1",
          [existingInvoiceId, client.id]
        );

        if (invoiceRes.rows.length === 0) {
          throw new Error('Fatura específica não encontrada.');
        }

        const invoice = invoiceRes.rows[0];

        // Se já tiver dados do Mercado Pago recentes (últimos 30 minutos), reutiliza
        if (invoice.qr_code && invoice.qr_code_base64 && invoice.updated_at && (new Date() - new Date(invoice.updated_at) < 30 * 60 * 1000)) {
          value = toConvex(invoice);
        } else {
          // Caso contrário, gera um novo Pix do Mercado Pago para esta fatura existente
          const description = (invoice.is_first_invoice || invoice.invoice_type === 'installation')
            ? 'Taxa de Instalação + 1ª Mensalidade - Sentinela GPS'
            : 'Mensalidade Sentinela GPS';

          const paymentData = await createPixPayment(parseFloat(invoice.amount), description, client.email, client.name);

          const updateRes = await pool.query(
            `UPDATE gt_invoices 
             SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
             WHERE id = $5 RETURNING *`,
            [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, invoice.id]
          );

          value = toConvex(updateRes.rows[0]);
        }
      } else {
        const isFirstInvoice = invoiceType === 'installation';

        // Busca fatura pendente existente gerada nos últimos 30 minutos para evitar duplicidade de PIX
        const existingRes = await pool.query(
          "SELECT * FROM gt_invoices WHERE client_id = $1 AND status = 'pending' AND created_at > NOW() - INTERVAL '30 minutes' LIMIT 1",
          [client.id]
        );

        if (existingRes.rows.length > 0) {
          value = toConvex(existingRes.rows[0]);
        } else {
          // R$90 para instalação (taxa R$50 + mensalidade R$40), R$40 para mensalidade normal
          const amount = isFirstInvoice ? 90.00 : 40.00;
          const description = isFirstInvoice
            ? 'Taxa de Instalação + 1ª Mensalidade - Sentinela GPS'
            : 'Mensalidade Sentinela GPS';

          // Vencimento: agora + 5 dias para dar prazo de pagamento
          const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);
          
          const paymentData = await createPixPayment(amount, description, client.email, client.name);
          
          const insertRes = await pool.query(
            `INSERT INTO gt_invoices (
              id, client_id, amount, status, payment_method, payment_id, qr_code, qr_code_base64,
              mp_account_used, invoice_type, is_first_invoice, due_date, created_at, updated_at
            ) VALUES (
              uuid_generate_v4(), $1, $2, 'pending', 'pix', $3, $4, $5, $6, $7, $8, $9, NOW(), NOW()
            ) RETURNING *`,
            [
              client.id, amount,
              paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed,
              isFirstInvoice ? 'installation' : 'monthly',
              isFirstInvoice,
              dueDate
            ]
          );
          
          value = toConvex(insertRes.rows[0]);
        }
      }
    }
    else if (path === 'gt_billing:markAsPaid') {
      const { invoiceId } = args;
      if (!invoiceId) {
        return res.status(400).json({ status: 'error', errorMessage: 'ID da fatura é obrigatório' });
      }

      const client = await pool.connect();
      try {
        await client.query('BEGIN');

        // 1. Busca a fatura
        const invoiceRes = await client.query('SELECT * FROM gt_invoices WHERE id = $1 LIMIT 1', [invoiceId]);
        if (invoiceRes.rows.length === 0) {
          await client.query('ROLLBACK');
          return res.status(404).json({ status: 'error', errorMessage: 'Fatura não encontrada' });
        }
        const invoice = invoiceRes.rows[0];

        if (invoice.status === 'paid') {
          await client.query('ROLLBACK');
          value = true;
          return;
        }

        // 2. Atualiza o status da fatura
        await client.query(
          `UPDATE gt_invoices 
           SET status = 'paid', paid_at = NOW(), updated_at = NOW() 
           WHERE id = $1`,
          [invoiceId]
        );

        // 3. Busca/Cria a assinatura do cliente
        const subRes = await client.query(
          `SELECT * FROM gt_subscriptions 
           WHERE client_id = $1 
           ORDER BY expires_at DESC LIMIT 1`,
          [invoice.client_id]
        );

        let subscriptionId;
        const now = new Date();

        if (subRes.rows.length > 0) {
          const currentSub = subRes.rows[0];
          let newExpiresAt;

          if (invoice.is_first_invoice || invoice.invoice_type === 'installation') {
            newExpiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
          } else if (currentSub.status === 'active' && new Date(currentSub.expires_at) > now) {
            newExpiresAt = new Date(new Date(currentSub.expires_at).getTime() + 30 * 24 * 60 * 60 * 1000);
          } else {
            newExpiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
          }

          await client.query(
            `UPDATE gt_subscriptions 
             SET status = 'active', expires_at = $1, updated_at = NOW() 
             WHERE id = $2`,
            [newExpiresAt, currentSub.id]
          );
          subscriptionId = currentSub.id;
        } else {
          const expiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
          const newSubRes = await client.query(
            `INSERT INTO gt_subscriptions (
              id, client_id, plan, status, price_monthly, starts_at, expires_at, created_at, updated_at
            ) VALUES (
              uuid_generate_v4(), $1, 'Premium', 'active', 40.00, $2, $3, NOW(), NOW()
            ) RETURNING id`,
            [invoice.client_id, now, expiresAt]
          );
          subscriptionId = newSubRes.rows[0].id;
        }

        // 4. Vincula assinatura à fatura
        await client.query(
          'UPDATE gt_invoices SET subscription_id = $1 WHERE id = $2',
          [subscriptionId, invoiceId]
        );

        // 5. Ativa o cliente
        await client.query(
          "UPDATE gt_clients SET status = 'active', updated_at = NOW() WHERE id = $1",
          [invoice.client_id]
        );

        await client.query('COMMIT');

        // 6. Gera automaticamente a próxima fatura mensal (sem gerar PIX ainda, só registra)
        try {
          await generateNextMonthlyInvoice(invoice.client_id);
        } catch (genErr) {
          console.error('[Billing] Erro ao gerar próxima fatura mensal após markAsPaid:', genErr.message);
        }

        value = true;
      } catch (e) {
        await client.query('ROLLBACK');
        console.error('[Convex Emu] Erro ao marcar fatura como paga manualmente:', e.message);
        throw e;
      } finally {
        client.release();
      }
    }
    else if (path === 'gt_billing:deleteInvoice') {
      const { invoiceId } = args;
      if (!invoiceId) {
        return res.status(400).json({ status: 'error', errorMessage: 'ID da fatura é obrigatório' });
      }

      try {
        await pool.query('DELETE FROM gt_invoices WHERE id = $1', [invoiceId]);
        value = true;
      } catch (e) {
        console.error('[Convex Emu] Erro ao deletar fatura:', e.message);
        throw e;
      }
    }
    else if (path === 'gt_clients:create') {
      const result = await pool.query(
        `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, token_identifier, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, $6, NOW(), NOW())
         RETURNING id`,
        [args.name, args.document, args.email, args.phone, args.notes || '', args.tokenIdentifier || null]
      );
      const newClientId = result.rows[0].id;
      value = newClientId;
      // Gera automaticamente a fatura de instalação (R$90) para o novo cliente
      try {
        await generateFirstInstallationInvoice(newClientId);
        console.log(`[Billing] Fatura de instalação gerada para novo cliente ${newClientId}`);
      } catch (genErr) {
        console.error('[Billing] Erro ao gerar fatura de instalação para novo cliente:', genErr.message);
      }
    } 
    else if (path === 'api:createOrganization') {
      const appFlavor = getAppFlavorFromRequest(req);
      const email = await getUserEmailFromRequest(req) || args.email;
      if (!email) {
        throw new Error("User email is required to create workspace");
      }

      // BarberFlow: cria organização no db_barberflow
      if (appFlavor === 'barberflow') {
        const { name, slug } = args;
        const orgSlug = slug || name.toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-]/g, '');
        // Verifica se organização já existe para este usuário
        const existingUser = await barberPool.query('SELECT organization_id FROM users WHERE email = $1 LIMIT 1', [email]);
        if (existingUser.rows[0]?.organization_id) {
          value = existingUser.rows[0].organization_id;
        } else {
          // Cria organização
          const orgResult = await barberPool.query(
            `INSERT INTO organizations (id, name, slug, ecosystem, created_at)
             VALUES (uuid_generate_v4(), $1, $2, 'barber_flow', NOW())
             ON CONFLICT (slug) DO UPDATE SET name = $1
             RETURNING id`,
            [name, orgSlug]
          );
          const orgId = orgResult.rows[0].id;
          // Vincula o usuário à organização
          await barberPool.query(
            'UPDATE users SET organization_id = $1 WHERE email = $2',
            [orgId, email]
          );
          value = orgId;
        }
      } else {
        // Sentinela GPS (fallback padrão)
        const check = await pool.query('SELECT id FROM gt_clients WHERE email = $1', [email]);
        if (check.rows.length > 0) {
          value = check.rows[0].id;
        } else {
          const result = await pool.query(
            `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
             VALUES (uuid_generate_v4(), $1, '', $2, '', 'active', '', NOW(), NOW())
             RETURNING id`,
            [args.name, email]
          );
          const newClientId = result.rows[0].id;
          value = newClientId;
          // Gera automaticamente a fatura de instalação (R$90) para o novo usuário
          try {
            await generateFirstInstallationInvoice(newClientId);
            console.log(`[Billing] Fatura de instalação automática gerada para ${email}`);
          } catch (genErr) {
            console.error('[Billing] Erro ao gerar fatura de instalação para createOrganization:', genErr.message);
          }
        }
      }
    }

    else if (path === 'gt_tasks:create') {
      const result = await pool.query(
        `INSERT INTO gt_tasks (id, title, description, status, priority, parent_id, product_id, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW(), NOW())
         RETURNING id`,
        [args.title, args.description || '', args.status || 'todo', args.priority || 'medium', args.parentId || null, args.productId || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'gt_expenses:create') {
      const result = await pool.query(
        `INSERT INTO gt_expenses (id, description, amount, is_recurring, category, date, notes, product_id, quantity, metric, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, NOW(), NOW())
         RETURNING id`,
        [args.description, args.amount, args.is_recurring || false, args.category, args.date || new Date().toISOString(), args.notes || '', args.productId || null, args.quantity || 1, args.metric || 'cac']
      );
      value = result.rows[0].id;
    }
    else if (path === 'gt_expenses:update') {
      await pool.query(
        `UPDATE gt_expenses 
         SET description = $1, amount = $2, is_recurring = $3, category = $4, quantity = $5, metric = $6, updated_at = NOW()
         WHERE id = $7`,
        [args.description, args.amount, args.is_recurring || false, args.category, args.quantity || 1, args.metric || 'cac', args.id]
      );
      value = args.id;
    }
    else if (path === 'gt_expenses:remove') {
      await pool.query('DELETE FROM gt_expenses WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_tasks:updateStatus') {
      await pool.query(
        `UPDATE gt_tasks SET status = $1, updated_at = NOW() WHERE id = $2`,
        [args.status, args.id]
      );
      value = true;
    }
    else if (path === 'gt_tasks:remove') {
      await pool.query('DELETE FROM gt_tasks WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_vehicles:create') {
      const result = await pool.query(
        `INSERT INTO gt_vehicles (id, plate, brand, model, year, vehicle_type, status, tracking_status, client_id, color, image_url, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'active', 'offline', $6, $7, $8, NOW(), NOW())
         RETURNING id`,
        [args.plate, args.brand, args.model, args.year, args.vehicleType, args.clientId, args.color || '', args.imageUrl || null]
      );
      value = result.rows[0].id;

      // Se passou trackerId, faz o vínculo
      if (args.trackerId) {
        await pool.query(
          `UPDATE gt_trackers SET vehicle_id = $1, updated_at = NOW() WHERE id = $2`,
          [value, args.trackerId]
        );
      }
    } 
    else if (path === 'gt_vehicles:updateByClient') {
      await pool.query(
        `UPDATE gt_vehicles 
         SET plate = $1, brand = $2, model = $3, year = $4, color = $5, image_url = $6, updated_at = NOW()
         WHERE id = $7`,
        [args.plate, args.brand, args.model, args.year, args.color, args.imageUrl || null, args.id]
      );
      value = true;
    } 
    else if (path === 'gt_trackers:create') {
      const result = await pool.query(
        `INSERT INTO gt_trackers (id, imei, model, manufacturer, sim_card, sim_operator, status, vehicle_id, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'offline', $6, NOW(), NOW())
         RETURNING id`,
        [args.imei, args.model, args.manufacturer || '', args.simCard || '', args.simOperator || '', args.vehicleId || null]
      );
      value = result.rows[0].id;
    } 
    else if (path === 'gt_trackers:unlinkVehicle') {
      await pool.query(
        `UPDATE gt_trackers SET vehicle_id = NULL, updated_at = NOW() WHERE id = $1`,
        [args.id]
      );
      value = true;
    } 
    else if (path === 'gt_alerts:acknowledge') {
      const email = await getUserEmailFromRequest(req);
      if (!email) return res.status(401).json({ status: 'error', errorMessage: 'Não autenticado.' });
      
      const { id } = args;
      await pool.query(
        `UPDATE gt_alerts 
         SET acknowledged = true, acknowledged_at = NOW() 
         WHERE id = $1`,
        [id]
      );
      value = true;
    }
    else if (path === 'gt_clients:remove') {
      // Limpa os veículos associados ao cliente para evitar violações de chave estrangeira
      await pool.query(
        `UPDATE gt_vehicles SET client_id = NULL, updated_at = NOW() WHERE client_id = $1`,
        [args.id]
      );
      await pool.query('DELETE FROM gt_clients WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_trackers:remove') {
      // Limpa histórico, alertas, comandos e viagens vinculados ao rastreador antes de deletar
      await pool.query('DELETE FROM gt_commands WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_history WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_trips WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_alerts WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_trackers WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_commands:send') {
      // ── Anti-duplicata: cancela comandos pendentes do mesmo tipo para este tracker
      // Evita enviar block_engine duas vezes seguidas por cliques acidentais duplos
      if (args.commandType === 'block_engine' || args.commandType === 'unblock_engine') {
        await pool.query(
          `UPDATE gt_commands
           SET status = 'cancelled', error_message = 'Substituído por novo comando'
           WHERE tracker_id = $1
             AND command_type = $2
             AND status = 'pending'`,
          [args.trackerId, args.commandType]
        );
      }

      // Insere o novo comando como pendente
      const result = await pool.query(
        `INSERT INTO gt_commands (id, tracker_id, command_type, payload, notes, status, sent_at, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'pending', NOW(), NOW())
         RETURNING id`,
        [args.trackerId, args.commandType, args.payload || '', args.notes || '']
      );
      value = result.rows[0].id;

      // ── Envio imediato via Traccar: despacha o comando agora sem polling ──────
      // Substitui o antigo /internal/send-pending/:imei (polling de 5s do server.js)
      // Agora o comando vai direto para a API REST do Traccar → rastreador.
      try {
        const trackerRes = await pool.query('SELECT imei FROM gt_trackers WHERE id = $1', [args.trackerId]);
        if (trackerRes.rows.length > 0) {
          const imei = trackerRes.rows[0].imei;
          const HTTP_PORT = process.env.HTTP_PORT || '4000';
          // Fire-and-forget: não bloqueia a resposta da mutation
          fetch(`http://127.0.0.1:${HTTP_PORT}/internal/traccar-send-command/${imei}`, { method: 'POST' })
            .catch(err => console.warn(`[Convex Emu] Aviso: falha no envio via Traccar para ${imei}:`, err.message));
        }
      } catch (err) {
        // Não propaga o erro — o comando permanece 'pending' e será reenviado
        console.warn('[Convex Emu] Aviso: não foi possível acionar envio via Traccar:', err.message);
      }
    }
    else if (path === 'system:restartVpsService') {
      try {
        const { stdout } = await execPromise('pm2 restart server');
        value = { success: true, stdout };
      } catch (err) {
        value = { success: false, error: err.message };
      }
    }

    // ── BARBER FLOW MUTATIONS ─────────────────────────────────────────────────
    else if (path === 'api:createMember') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { name, email, phone, role, username, photoUrl, commissionPercentage } = args;
      const commission = commissionPercentage !== undefined ? commissionPercentage : 50;
      // Cria o membro na tabela members do db_barberflow
      const result = await barberPool.query(
        `INSERT INTO members (id, organization_id, name, email, phone, role, username, photo_url, commission_percentage, needs_password_change, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, true, NOW())
         RETURNING id`,
        [barberUser.orgId, name, email || null, phone || null, role || 'barbeiro', username || null, photoUrl || null, commission]
      );
      const memberId = result.rows[0].id;
      // Se tem email, cria também na tabela users (para login)
      if (email) {
        await barberPool.query(
          `INSERT INTO users (id, name, email, role, organization_id, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, true, NOW())
           ON CONFLICT (email) DO UPDATE SET name = $1, organization_id = $4`,
          [name, email, role === 'barbeiro' ? 'Employee' : 'Manager', barberUser.orgId]
        );
        
        // Também cria acesso na tabela central de auth (para o login unificado)
        const orgRes = await pool.query('SELECT slug FROM organizations WHERE id = $1 LIMIT 1', [barberUser.orgId]);
        if (orgRes.rows.length > 0) {
          const orgSlug = orgRes.rows[0].slug;
          const userSlug = email.split('@')[0];
          const bcrypt = (await import('bcrypt')).default;
          const passwordHash = await bcrypt.hash('123456', 12);
          const roleInAuth = role === 'barbeiro' ? 'barber' : 'barber_admin';
          
          await pool.query(
            `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
             VALUES ($1, $2, $3, $4, 'barberflow', $5, $6, true, true)
             ON CONFLICT (email) DO NOTHING`,
            [userSlug, email, passwordHash, roleInAuth, orgSlug, barberUser.email || 'system']
          );
        }
      }
      value = memberId;
    }
    else if (path === 'api:deleteMember') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { id } = args;
      await barberPool.query(
        'DELETE FROM members WHERE id = $1 AND organization_id = $2',
        [id, barberUser.orgId]
      );
      value = { success: true };
    }
    else if (path === 'api:updateMember') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { id, name, email, phone, role, photoUrl, commissionPercentage } = args;
      
      if (commissionPercentage !== undefined) {
        await barberPool.query(
          `UPDATE members 
           SET name = $1, email = $2, phone = $3, role = $4, photo_url = $5, commission_percentage = $6
           WHERE id = $7 AND organization_id = $8`,
          [name, email || null, phone || null, role, photoUrl || null, commissionPercentage, id, barberUser.orgId]
        );
      } else {
        await barberPool.query(
          `UPDATE members 
           SET name = $1, email = $2, phone = $3, role = $4, photo_url = $5
           WHERE id = $6 AND organization_id = $7`,
          [name, email || null, phone || null, role, photoUrl || null, id, barberUser.orgId]
        );
      }
      value = { success: true };
    }
    else if (path === 'api:updateProfile') {
      const email = await getUserEmailFromRequest(req);
      if (!email) return res.json({ status: 'error', errorMessage: 'Não autenticado.' });
      const { name, email: newEmail, phone, username, photoUrl } = args;
      const appFlavor = getAppFlavorFromRequest(req);

      try {
        // 1. Atualizar auth_users (todos usam auth_users)
        await pool.query(
          'UPDATE auth_users SET email = $1, username = $2, photo_url = $3, updated_at = NOW() WHERE email = $4',
          [newEmail || email, username || null, photoUrl || null, email]
        );

        // 2. Atualizar tabela específica do flavor
        if (appFlavor === 'tracker') {
          await pool.query(
            'UPDATE gt_clients SET name = $1, email = $2, phone = $3, photo_url = $4, updated_at = NOW() WHERE email = $5',
            [name, newEmail || email, phone || null, photoUrl || null, email]
          );
        } else if (appFlavor === 'barberflow') {
          const barberUser = await getBarberUserFromRequest(req);
          const orgId = barberUser?.orgId || null;

          const userCheck = await barberPool.query('SELECT id FROM users WHERE email = $1 LIMIT 1', [email]);
          if (userCheck.rows.length > 0) {
            await barberPool.query(
              'UPDATE users SET name = $1, email = $2 WHERE email = $3',
              [name, newEmail || email, email]
            );
          } else {
            await barberPool.query(
              `INSERT INTO users (id, name, email, role, organization_id, needs_password_change, created_at)
               VALUES (uuid_generate_v4(), $1, $2, $3, $4, false, NOW())`,
              [name, newEmail || email, barberUser?.role === 'barber_admin' ? 'Admin' : 'Employee', orgId]
            );
          }

          await barberPool.query(
            'UPDATE members SET name = $1, email = $2, phone = $3, photo_url = $4 WHERE email = $5',
            [name, newEmail || email, phone || null, photoUrl || null, email]
          );
        }
        value = { success: true };
      } catch (err) {
        let msg = err.message;
        if (msg.includes('auth_users_email_key') || msg.includes('gt_clients_email_key') || msg.includes('users_email_key')) {
          msg = 'Este e-mail já está sendo utilizado por outro usuário.';
        } else if (msg.includes('auth_users_username_key')) {
          msg = 'Este nome de usuário já está em uso. Por favor, escolha outro.';
        } else if (msg.includes('gt_clients_document_key')) {
          msg = 'Este CPF/CNPJ já está cadastrado.';
        }
        return res.json({ status: 'error', errorMessage: msg });
      }
    }
    else if (path === 'api:createService') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { name, description, priceCents, durationMinutes, categoryId, assignedBarbers, photoUrl } = args;
      const result = await barberPool.query(
        `INSERT INTO services (id, organization_id, name, description, price_cents, duration_minutes, active, category_id, assigned_barbers, photo_url, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, $7, $8, NOW())
         RETURNING id`,
        [barberUser.orgId, name, description || null, priceCents || 0, durationMinutes || null, categoryId || null, assignedBarbers || [], photoUrl || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'api:updateService') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { id, name, description, priceCents, durationMinutes, categoryId, assignedBarbers, photoUrl } = args;
      await barberPool.query(
        `UPDATE services 
         SET name = $1, description = $2, price_cents = $3, duration_minutes = $4, category_id = $5, assigned_barbers = $6, photo_url = $7
         WHERE id = $8 AND organization_id = $9`,
        [name, description || null, priceCents || 0, durationMinutes || null, categoryId || null, assignedBarbers || [], photoUrl || null, id, barberUser.orgId]
      );
      value = { success: true };
    }
    else if (path === 'api:deleteService') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { id } = args;
      await barberPool.query(
        `DELETE FROM services WHERE id = $1 AND organization_id = $2`,
        [id, barberUser.orgId]
      );
      value = { success: true };
    }
    else if (path === 'api:createCategory') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { name } = args;
      const result = await barberPool.query(
        `INSERT INTO categories (id, organization_id, name)
         VALUES (uuid_generate_v4(), $1, $2)
         RETURNING id`,
        [barberUser.orgId, name]
      );
      value = result.rows[0].id;
    }
    else if (path === 'api:createAppointment') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { customerName, service, time, barber, date } = args;
      const result = await barberPool.query(
        `INSERT INTO appointments (id, organization_id, customer_name, service, time, barber, date, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW())
         RETURNING id`,
        [barberUser.orgId, customerName, service, time, barber || null, date || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'api:cancelAppointment') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { id } = args;
      await barberPool.query(
        `DELETE FROM appointments WHERE id = $1 AND organization_id = $2`,
        [id, barberUser.orgId]
      );
      value = true;
    }
    else if (path === 'api:createExpense') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser?.orgId) return res.json({ status: 'error', errorMessage: 'Não autenticado ou sem organização.' });
      const { title, amountCents, category, memberId, referenceMonth, observations, paymentDate } = args;
      const result = await barberPool.query(
        `INSERT INTO transactions (id, organization_id, title, type, amount_cents, date, member_id, category, reference_month, payment_date, observations, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'expense', $3, NOW(), $4, $5, $6, $7, $8, NOW())
         RETURNING id`,
        [barberUser.orgId, title, amountCents || 0, memberId || null, category || null, referenceMonth || null, paymentDate || null, observations || null]
      );
      value = result.rows[0].id;
    }

    // ── GRILL FLOW MUTATIONS ──────────────────────────────────────────────────
    else if (path === 'grill:openTable') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, waiterName } = args;
      // Upsert: atualiza se já existe, cria se não existe
      const result = await grillPool.query(
        `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, waiter_name, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, $3, NOW(), NOW())
         ON CONFLICT (organization_slug, table_number)
         DO UPDATE SET status = 'ocupada', waiter_name = COALESCE($3, grill_tables.waiter_name), updated_at = NOW()
         RETURNING id`,
        [grillUser.orgSlug, tableNumber, waiterName || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:closeTable') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber } = args;
      // Marca pedidos ativos como 'pago'
      await grillPool.query(
        `UPDATE grill_orders SET status = 'pago'
         WHERE table_id = (SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1)
           AND status IN ('preparando', 'entregue')`,
        [grillUser.orgSlug, tableNumber]
      );
      // Libera a mesa
      await grillPool.query(
        `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
         WHERE organization_slug = $1 AND table_number = $2`,
        [grillUser.orgSlug, tableNumber]
      );
      // Libera também as mesas que foram agrupadas a esta
      await grillPool.query(
        `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
         WHERE organization_slug = $1 AND status::text = $2`,
        [grillUser.orgSlug, 'agrupada_' + tableNumber]
      );
      value = true;
    }
    else if (path === 'grill:mergeTables') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { sourceTableNumber, targetTableNumber } = args;

      // Ensure target table exists (upsert)
      const targetRes = await grillPool.query(
        `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, NOW(), NOW())
         ON CONFLICT (organization_slug, table_number)
         DO UPDATE SET status = 'ocupada', updated_at = NOW()
         RETURNING id`,
        [grillUser.orgSlug, targetTableNumber]
      );
      const targetId = targetRes.rows[0].id;

      // Get source table id and total
      const sourceRes = await grillPool.query(
        'SELECT id, current_total FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, sourceTableNumber]
      );
      if (sourceRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa origem não encontrada' });
      const sourceId = sourceRes.rows[0].id;
      const sourceTotal = Number(sourceRes.rows[0].current_total) || 0;

      // Transfer orders to target
      await grillPool.query(
        `UPDATE grill_orders SET table_id = $1 WHERE table_id = $2 AND status IN ('preparando', 'entregue')`,
        [targetId, sourceId]
      );

      // Add total to target
      await grillPool.query(
        `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
        [sourceTotal, targetId]
      );

      // Marca a mesa de origem como agrupada
      await grillPool.query(
        `UPDATE grill_tables SET status = $1, current_total = 0, waiter_name = NULL, updated_at = NOW() WHERE id = $2`,
        ['agrupada_' + targetTableNumber, sourceId]
      );

      value = true;
    }
    else if (path === 'grill:placeOrder') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, items } = args;
      // Busca o id da mesa
      const tableRes = await grillPool.query(
        'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, tableNumber]
      );
      if (tableRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa não encontrada' });
      const tableId = tableRes.rows[0].id;
      // Insere o pedido
      const orderRes = await grillPool.query(
        `INSERT INTO grill_orders (id, table_id, items, status, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'preparando', NOW())
         RETURNING id`,
        [tableId, JSON.stringify(items)]
      );
      // Atualiza o total da mesa
      const total = items.reduce((sum, i) => sum + (i.preco * i.qtd), 0);
      await grillPool.query(
        `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
        [total, tableId]
      );
      value = orderRes.rows[0].id;
    }
    else if (path === 'grill:removeOrderItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, itemName, itemPrice } = args;
      
      const tableRes = await grillPool.query(
        'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, tableNumber]
      );
      if (tableRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa não encontrada' });
      const tableId = tableRes.rows[0].id;

      const ordersRes = await grillPool.query(
        `SELECT id, items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue') ORDER BY created_at DESC`,
        [tableId]
      );

      let itemRemoved = false;
      for (const row of ordersRes.rows) {
        let items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
        let foundIndex = items.findIndex(i => i.nome === itemName);
        
        if (foundIndex !== -1) {
          if (items[foundIndex].qtd > 1) {
            items[foundIndex].qtd -= 1;
          } else {
            items.splice(foundIndex, 1);
          }
          
          await grillPool.query(
            'UPDATE grill_orders SET items = $1 WHERE id = $2',
            [JSON.stringify(items), row.id]
          );
          itemRemoved = true;
          break;
        }
      }

      if (itemRemoved) {
        await grillPool.query(
          `UPDATE grill_tables SET current_total = GREATEST(current_total - $1, 0), updated_at = NOW() WHERE id = $2`,
          [itemPrice, tableId]
        );
      }
      value = true;
    }
    else if (path === 'grill:createMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { nome, descricao, preco, categoria, imageUrl } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_menu_items (id, organization_slug, nome, descricao, preco, categoria, image_url, ativo, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, true, NOW(), NOW())
         RETURNING id`,
        [grillUser.orgSlug, nome, descricao || null, preco, categoria, imageUrl || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:updateMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { id, nome, descricao, preco, categoria, imageUrl } = args;
      await grillPool.query(
        `UPDATE grill_menu_items SET nome = $1, descricao = $2, preco = $3, categoria = $4, image_url = $5, updated_at = NOW()
         WHERE id = $6 AND organization_slug = $7`,
        [nome, descricao || null, preco, categoria, imageUrl || null, id, grillUser.orgSlug]
      );
      value = id;
    }
    else if (path === 'grill:removeMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        'DELETE FROM grill_menu_items WHERE id = $1 AND organization_slug = $2',
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:createEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { nome, cargo, avatarUrl, corCargo } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_employees (id, organization_slug, nome, cargo, ativo, avatar_url, cor_cargo, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, true, $4, $5, NOW(), NOW())
         RETURNING id`,
        [grillUser.orgSlug, nome, cargo, avatarUrl || null, corCargo || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:editEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { id, nome, cargo, avatarUrl, corCargo } = args;
      await grillPool.query(
        `UPDATE grill_employees SET nome = $1, cargo = $2, avatar_url = $3, cor_cargo = $4, updated_at = NOW()
         WHERE id = $5 AND organization_slug = $6`,
        [nome, cargo, avatarUrl || null, corCargo || null, id, grillUser.orgSlug]
      );
      value = id;
    }
    else if (path === 'grill:removeEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        'DELETE FROM grill_employees WHERE id = $1 AND organization_slug = $2',
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:toggleEmployeeStatus') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        `UPDATE grill_employees SET ativo = NOT ativo, updated_at = NOW()
         WHERE id = $1 AND organization_slug = $2`,
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:createUser') {
      // Criação de usuário GrillFlow vinculado a uma org — uso admin
      const { email, organizationSlug, role, firebaseUid } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, NOW(), NOW())
         ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = $4, firebase_uid = COALESCE($2, grill_users.firebase_uid), updated_at = NOW()
         RETURNING id`,
        [email, firebaseUid || null, organizationSlug, role || 'employee']
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:createOrganization') {
      // Criação de organização restaurante — uso admin
      const { name, slug } = args;
      const result = await grillPool.query(
        `INSERT INTO organizations (id, name, slug, ecosystem, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'grill_flow', NOW())
         ON CONFLICT (slug) DO UPDATE SET name = $1
         RETURNING id`,
        [name, slug]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:removeOrganization') {
      const { id } = args;
      const orgResult = await grillPool.query('DELETE FROM organizations WHERE id = $1 RETURNING slug', [id]);
      if (orgResult.rows.length > 0) {
        const slug = orgResult.rows[0].slug;
        // As tabelas de grill utilizam organization_slug como referência
        await grillPool.query('DELETE FROM grill_tables WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_users WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_menu_items WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_employees WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_transactions WHERE organization_slug = $1', [slug]);
      }
      value = true;
    }
    else if (path === 'grill:addTransaction') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { type, amount, description, category } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_transactions (id, organization_slug, type, amount, description, category, date)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW())
         RETURNING id`,
        [grillUser.orgSlug, type, amount, description, category || null]
      );
      value = result.rows[0].id;
    }

    else if (path === 'grill:abrirCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { openedBy, initialBalance } = args;

      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_caixas (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          status VARCHAR(50) NOT NULL,
          opened_by VARCHAR(255),
          opened_at TIMESTAMP,
          closed_at TIMESTAMP,
          initial_balance DECIMAL(10,2) DEFAULT 0,
          current_balance DECIMAL(10,2) DEFAULT 0
        )
      `);

      const result = await grillPool.query(
        `INSERT INTO grill_caixas (id, organization_slug, status, opened_by, opened_at, initial_balance, current_balance)
         VALUES (uuid_generate_v4(), $1, 'aberto', $2, NOW(), $3, $3)
         RETURNING *`,
        [grillUser.orgSlug, openedBy, initialBalance || 0]
      );
      value = result.rows[0];
    }
    else if (path === 'grill:fecharCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      
      const { id } = args;
      await grillPool.query(
        `UPDATE grill_caixas SET status = 'fechado', closed_at = NOW() WHERE id = $1 AND organization_slug = $2`,
        [id, grillUser.orgSlug]
      );
      value = true;
    }

    return res.json({ status: 'success', value });

  } catch (err) {
    console.error(`[Convex Emu Error] Mutation ${path}:`, err.message);
    return res.json({ status: 'error', errorMessage: err.message });
  }
});

// ── 3. ROTA DE ACTIONS ────────────────────────────────────────────────────────
router.post('/action', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Action: ${path}`, args);
  
  if (path === 'adminAuth:createEmployeeAccount') {
    try {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) {
        return res.json({ status: 'error', errorMessage: 'Não autenticado ou organização não associada.' });
      }

      const { name, username, password } = args;
      if (!username || !password) {
        return res.json({ status: 'error', errorMessage: 'Usuário e senha são obrigatórios.' });
      }

      // 1. Gera o e-mail correspondente: username@orgSlug.com
      const email = `${username.toLowerCase().trim()}@${grillUser.orgSlug.toLowerCase()}.com`;

      // 2. Hash da senha usando bcrypt
      const bcrypt = (await import('bcrypt')).default;
      const BCRYPT_ROUNDS = 12;
      const passwordHash = await bcrypt.hash(password, BCRYPT_ROUNDS);

      // 3. Define a role correspondente no auth_users
      const roleInAuth = 'grill_garcom';

      // Checa se o email ou username já existe no auth_users
      const userExists = await pool.query(
        'SELECT id FROM auth_users WHERE email = $1 OR username = $2 LIMIT 1',
        [email, username.toLowerCase().trim()]
      );
      if (userExists.rows.length > 0) {
        return res.json({ status: 'error', errorMessage: 'Este usuário ou e-mail já está em uso.' });
      }

      const insertedAuth = await pool.query(
        `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
         VALUES ($1, $2, $3, $4, 'grillflow', $5, $6, true, true)
         RETURNING id`,
        [
          username.toLowerCase().trim(),
          email,
          passwordHash,
          roleInAuth,
          grillUser.orgSlug,
          grillUser.email
        ]
      );
      const authUserId = insertedAuth.rows[0].id;

      // 4. Insere na tabela grill_users (db_grillflow)
      await grillPool.query(
        `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, 'employee', NOW(), NOW())
         ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = 'employee', updated_at = NOW()`,
        [email, authUserId.toString(), grillUser.orgSlug]
      );

      console.log(`[Convex Emu] Employee Account created: ${username} / ${email} (Auth ID: ${authUserId})`);
      return res.json({ status: 'success', value: { uid: authUserId.toString() } });

    } catch (e) {
      console.error('[Convex Emu Error] createEmployeeAccount:', e.message);
      return res.json({ status: 'error', errorMessage: e.message });
    }
  }
  if (path === 'adminAuth:changeEmployeePassword') {
    try {
      const authHeader = req.headers['authorization'];
      if (!authHeader || !authHeader.startsWith('Bearer ')) {
        return res.json({ status: 'error', errorMessage: 'Não autenticado.' });
      }
      const token = authHeader.substring(7);
      let userId;
      try {
        const payload = jwt.verify(token, JWT_SECRET);
        userId = payload.sub;
      } catch (e) {
        return res.json({ status: 'error', errorMessage: 'Token inválido ou expirado.' });
      }

      const { newPassword } = args;
      if (!newPassword) {
        return res.json({ status: 'error', errorMessage: 'Nova senha é obrigatória.' });
      }

      const bcrypt = (await import('bcrypt')).default;
      const BCRYPT_ROUNDS = 12;
      const passwordHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);

      await pool.query(
        'UPDATE auth_users SET password_hash = $1, needs_password_change = false WHERE id = $2',
        [passwordHash, userId]
      );

      console.log(`[Convex Emu] Password changed successfully for user ID: ${userId}`);
      return res.json({ status: 'success', value: {} });
    } catch (e) {
      console.error('[Convex Emu Error] changeEmployeePassword:', e.message);
      return res.json({ status: 'error', errorMessage: e.message });
    }
  }

  return res.json({ status: 'success', value: {} });
});

export default router;
