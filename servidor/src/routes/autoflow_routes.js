// ============================================================
// autoflow_routes.js — AutoFlow (gestão de revenda de veículos)
// Emulação estilo Convex (path-based) sobre PostgreSQL (db_autoflow)
// ============================================================
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { autoPool } from '../db_auto.js';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, JWT_SECRET, getBaseUrl } from './convex_emu_core.js';
import { sendEmail } from '../email.js';
import { createInfinityPayCharge, getInfinityPayChargeStatus } from '../infinitypay.js';
import { autoflowLocalRole } from '../lib/autoflow_user_link.js';

// ── Bootstrap de schema (idempotente, mesmo padrão do fit_*/gt_*) ─────────────
(async () => {
  try {
    await autoPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');

    await autoPool.query(`
      CREATE TABLE IF NOT EXISTS auto_agencies (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        name VARCHAR(255) NOT NULL,
        slug VARCHAR(100) UNIQUE NOT NULL,
        owner_name VARCHAR(255),
        phone VARCHAR(20),
        whatsapp VARCHAR(20),
        description TEXT,
        logo_url VARCHAR(512),
        primary_color VARCHAR(7) DEFAULT '#0EA5E9',
        secondary_color VARCHAR(7),
        address VARCHAR(255),
        email VARCHAR(255),
        instagram VARCHAR(255),
        status VARCHAR(20) DEFAULT 'active',
        created_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_users (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        token_identifier VARCHAR(512) UNIQUE,
        name VARCHAR(255) NOT NULL,
        email VARCHAR(255) UNIQUE NOT NULL,
        role VARCHAR(50) DEFAULT 'employee',
        agency_id UUID REFERENCES auto_agencies(id) ON DELETE SET NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_users_agency ON auto_users(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicles (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        name VARCHAR(255) NOT NULL,
        vehicle_type VARCHAR(20) DEFAULT 'car',
        plate_or_chassis VARCHAR(50),
        source_type VARCHAR(50),
        source_name VARCHAR(255),
        purchase_date DATE,
        sale_date DATE,
        fipe_value NUMERIC(12,2),
        fipe_brand_code VARCHAR(20),
        fipe_model_code VARCHAR(20),
        fipe_year_code VARCHAR(20),
        sale_price NUMERIC(12,2),
        status VARCHAR(20) DEFAULT 'stock',
        notes TEXT,
        photo_storage_id VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_vehicles_agency ON auto_vehicles(agency_id);
      CREATE INDEX IF NOT EXISTS idx_auto_vehicles_agency_status ON auto_vehicles(agency_id, status);

      CREATE TABLE IF NOT EXISTS auto_vehicle_cost_items (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        vehicle_id UUID NOT NULL REFERENCES auto_vehicles(id) ON DELETE CASCADE,
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        category VARCHAR(50),
        description VARCHAR(255),
        amount NUMERIC(12,2) NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_cost_items_vehicle ON auto_vehicle_cost_items(vehicle_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_model_photos (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        vehicle_type VARCHAR(20) NOT NULL,
        fipe_brand_code VARCHAR(20) NOT NULL,
        fipe_model_code VARCHAR(20) NOT NULL,
        display_name VARCHAR(255),
        photo_storage_id VARCHAR(255),
        uploaded_by_agency_id UUID,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (vehicle_type, fipe_brand_code, fipe_model_code)
      );

      CREATE TABLE IF NOT EXISTS auto_clients (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        name VARCHAR(255) NOT NULL,
        email VARCHAR(255),
        phone VARCHAR(20),
        cpf VARCHAR(14),
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_clients_agency ON auto_clients(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_sales (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        vehicle_id UUID NOT NULL REFERENCES auto_vehicles(id),
        client_id UUID NOT NULL REFERENCES auto_clients(id),
        total_amount NUMERIC(12,2) NOT NULL,
        down_payment NUMERIC(12,2) DEFAULT 0,
        installment_count INT NOT NULL DEFAULT 1,
        first_due_date DATE NOT NULL,
        status VARCHAR(20) DEFAULT 'active',
        notes TEXT,
        sale_date DATE DEFAULT CURRENT_DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_sales_agency ON auto_vehicle_sales(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_installments (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        sale_id UUID NOT NULL REFERENCES auto_vehicle_sales(id) ON DELETE CASCADE,
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        vehicle_id UUID NOT NULL,
        client_id UUID NOT NULL,
        installment_number INT NOT NULL,
        due_date DATE NOT NULL,
        expected_amount NUMERIC(12,2) NOT NULL,
        paid_amount NUMERIC(12,2) DEFAULT 0,
        status VARCHAR(20) DEFAULT 'pending',
        payment_method VARCHAR(30),
        paid_at TIMESTAMPTZ,
        payment_proof_storage_id VARCHAR(255),
        due_reminder_sent_for VARCHAR(20),
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_installments_agency_due ON auto_vehicle_installments(agency_id, due_date);
      CREATE INDEX IF NOT EXISTS idx_auto_installments_due ON auto_vehicle_installments(due_date);
      CREATE INDEX IF NOT EXISTS idx_auto_installments_sale ON auto_vehicle_installments(sale_id);

      CREATE TABLE IF NOT EXISTS auto_invitations (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        email VARCHAR(255) NOT NULL,
        token VARCHAR(255) UNIQUE NOT NULL,
        role VARCHAR(50) DEFAULT 'employee',
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        status VARCHAR(20) DEFAULT 'pending',
        expires_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_notifications (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        user_email VARCHAR(255) NOT NULL,
        agency_id UUID,
        title VARCHAR(255) NOT NULL,
        message TEXT,
        type VARCHAR(20) DEFAULT 'info',
        status VARCHAR(20) DEFAULT 'unread',
        link VARCHAR(512),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_notifications_email ON auto_notifications(user_email);

      CREATE TABLE IF NOT EXISTS auto_infinitypay_accounts (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID UNIQUE NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        status VARCHAR(20) DEFAULT 'disconnected',
        handle VARCHAR(255),
        api_key VARCHAR(255),
        due_reminders_enabled BOOLEAN DEFAULT true,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_payment_charges (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        installment_id UUID REFERENCES auto_vehicle_installments(id) ON DELETE CASCADE,
        amount NUMERIC(12,2) NOT NULL,
        currency VARCHAR(3) DEFAULT 'BRL',
        status VARCHAR(20) DEFAULT 'created',
        provider_invoice_slug VARCHAR(255),
        checkout_url VARCHAR(512),
        receipt_url VARCHAR(512),
        capture_method VARCHAR(20),
        paid_amount NUMERIC(12,2),
        paid_at TIMESTAMPTZ,
        expires_at TIMESTAMPTZ,
        raw_last_event JSONB,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_charges_installment ON auto_payment_charges(installment_id);

      CREATE TABLE IF NOT EXISTS auto_payment_webhook_events (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        provider VARCHAR(30) DEFAULT 'infinitypay',
        event_id VARCHAR(255) UNIQUE,
        received_at TIMESTAMPTZ DEFAULT NOW(),
        processed_at TIMESTAMPTZ,
        status VARCHAR(20) DEFAULT 'received',
        raw JSONB
      );
    `);

    console.log('[AutoFlow] Schema verificado/criado em db_autoflow.');
  } catch (err) {
    console.error('[AutoFlow] Erro ao garantir schema:', err.message);
  }
})();

// ── Helpers ────────────────────────────────────────────────────────────────

function autoRow(row) {
  return toConvex(row);
}

async function resolveAgencyBySlug(slug) {
  if (!slug) return null;
  const res = await autoPool.query(
    'SELECT * FROM auto_agencies WHERE slug = $1 LIMIT 1',
    [slug.toLowerCase().trim()]
  );
  return res.rows[0] || null;
}

// Resolve o usuário AutoFlow autenticado a partir do JWT compartilhado do FlowOS,
// sincronizando com auth_users/user_app_access (mesmo padrão de getFitflowUser).
async function getAutoflowUser(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;

  const orgSlugFromHeader = req.headers['x-org-slug'] || null;

  let result = await autoPool.query('SELECT * FROM auto_users WHERE email = $1 LIMIT 1', [email]);
  let user = result.rows[0];

  if (!user) {
    try {
      const authUserRes = await pool.query('SELECT id FROM auth_users WHERE email = $1 LIMIT 1', [email]);
      const authUser = authUserRes.rows[0];
      if (authUser) {
        const accessRes = await pool.query(
          "SELECT role, organization_slug FROM user_app_access WHERE user_id = $1 AND app = 'autoflow' LIMIT 1",
          [authUser.id]
        );
        const access = accessRes.rows[0];
        if (access && access.organization_slug) {
          let agency = await resolveAgencyBySlug(access.organization_slug);
          if (agency) {
            const insertRes = await autoPool.query(
              `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
               VALUES ($1, $2, $3, $4, $5) RETURNING *`,
              [authUser.id.toString(), email.split('@')[0], email, autoflowLocalRole(access.role), agency.id]
            );
            user = insertRes.rows[0];
          }
        }
      }
    } catch (err) {
      console.error('[AutoFlow] Erro ao sincronizar usuário global:', err.message);
    }
  }

  // Fallback: admin global do FlowOS (admin@flowos.com) sem revenda vinculada ainda —
  // associa automaticamente à primeira revenda para não travar ações administrativas.
  if (email === 'admin@flowos.com' && (!user || !user.agency_id)) {
    const agencyRes = await autoPool.query('SELECT id FROM auto_agencies ORDER BY created_at ASC LIMIT 1');
    const fallbackAgencyId = agencyRes.rows[0]?.id || null;
    if (!user) {
      user = { id: 'flowos-admin', name: 'FlowOS Admin', email, agency_id: fallbackAgencyId, role: 'admin' };
    } else if (!user.agency_id && fallbackAgencyId) {
      user.agency_id = fallbackAgencyId;
    }
  }

  if (!user) return null;

  if (user.agency_id && orgSlugFromHeader && orgSlugFromHeader !== 'autoflow') {
    const agencyRes = await autoPool.query('SELECT slug, status FROM auto_agencies WHERE id = $1 LIMIT 1', [user.agency_id]);
    const agency = agencyRes.rows[0];
    if (!agency || agency.status === 'inactive' || agency.slug !== orgSlugFromHeader) {
      return null;
    }
  }

  return user;
}

function requireAgency(user) {
  if (!user || !user.agency_id) {
    const err = new Error('Não autorizado.');
    err.statusCode = 401;
    throw err;
  }
  return user.agency_id;
}

function requireAdmin(user) {
  const agencyId = requireAgency(user);
  if (user.role !== 'admin') {
    const err = new Error('Apenas administradores da revenda podem executar esta ação.');
    err.statusCode = 403;
    throw err;
  }
  return agencyId;
}

// Gera o cronograma de parcelas de uma venda (datas mensais a partir de first_due_date).
function buildInstallmentDates(firstDueDate, count) {
  const dates = [];
  const base = new Date(`${firstDueDate}T00:00:00Z`);
  for (let i = 0; i < count; i++) {
    const d = new Date(Date.UTC(base.getUTCFullYear(), base.getUTCMonth() + i, base.getUTCDate()));
    dates.push(d.toISOString().slice(0, 10));
  }
  return dates;
}

// ── FIPE (fetch direto à API pública, sem SDK — mesmo padrão do mercadopago.js) ──
const FIPE_API_BASE = 'https://fipe.parallelum.com.br/api/v2';
const FIPE_TYPE_PATH = { car: 'cars', motorcycle: 'motorcycles', truck: 'trucks' };

async function fipeFetch(path) {
  const headers = process.env.FIPE_API_TOKEN ? { 'X-Subscription-Token': process.env.FIPE_API_TOKEN } : {};
  const response = await fetch(`${FIPE_API_BASE}${path}`, { headers });
  if (!response.ok) {
    throw new Error(`Erro na API FIPE: ${response.status}`);
  }
  return response.json();
}

// ── Queries ────────────────────────────────────────────────────────────────

export const autoflowQueries = {
  'api:getUserContext': async (req, args) => {
    const user = await getAutoflowUser(req);
    if (!user) return { isAuthenticated: false };
    return {
      isAuthenticated: true,
      user: { _id: user.id, email: user.email, name: user.name, role: user.role, agencyId: user.agency_id },
    };
  },

  // Prefixo 'autoflow:' pra não colidir com 'auth:me' do FitFlow (mesmo
  // motivo do 'autoflow:login' acima).
  'autoflow:me': async (req, args) => {
    const user = await getAutoflowUser(req);
    if (!user) return null;
    return { _id: user.id, email: user.email, name: user.name, role: user.role, agencyId: user.agency_id };
  },

  'agencies:getMine': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT * FROM auto_agencies WHERE id = $1', [agencyId]);
    return autoRow(res.rows[0]);
  },

  'vehicles:list': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { status, vehicleType } = args || {};
    const conditions = ['agency_id = $1'];
    const params = [agencyId];
    if (status) { params.push(status); conditions.push(`status = $${params.length}`); }
    if (vehicleType) { params.push(vehicleType); conditions.push(`vehicle_type = $${params.length}`); }
    const res = await autoPool.query(
      `SELECT * FROM auto_vehicles WHERE ${conditions.join(' AND ')} ORDER BY created_at DESC`,
      params
    );
    return res.rows.map(autoRow);
  },

  'vehicles:get': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT * FROM auto_vehicles WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return autoRow(res.rows[0]);
  },

  'vehicleCosts:listByVehicle': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query(
      'SELECT * FROM auto_vehicle_cost_items WHERE vehicle_id = $1 AND agency_id = $2 ORDER BY created_at DESC',
      [args.vehicleId, agencyId]
    );
    return res.rows.map(autoRow);
  },

  'vehicleModelPhotos:get': async (req, args) => {
    const { vehicleType, fipeBrandCode, fipeModelCode } = args;
    const res = await autoPool.query(
      'SELECT * FROM auto_vehicle_model_photos WHERE vehicle_type = $1 AND fipe_brand_code = $2 AND fipe_model_code = $3',
      [vehicleType, fipeBrandCode, fipeModelCode]
    );
    return autoRow(res.rows[0]);
  },

  'clients:list': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT * FROM auto_clients WHERE agency_id = $1 ORDER BY name ASC', [agencyId]);
    return res.rows.map(autoRow);
  },

  'clients:get': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT * FROM auto_clients WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return autoRow(res.rows[0]);
  },

  'vehicleSales:list': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query(
      `SELECT s.*, v.name AS vehicle_name, c.name AS client_name
       FROM auto_vehicle_sales s
       JOIN auto_vehicles v ON v.id = s.vehicle_id
       JOIN auto_clients c ON c.id = s.client_id
       WHERE s.agency_id = $1 ORDER BY s.created_at DESC`,
      [agencyId]
    );
    return res.rows.map(autoRow);
  },

  'vehicleSales:get': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT * FROM auto_vehicle_sales WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return autoRow(res.rows[0]);
  },

  'vehicleInstallments:listBySale': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query(
      'SELECT * FROM auto_vehicle_installments WHERE sale_id = $1 AND agency_id = $2 ORDER BY installment_number ASC',
      [args.saleId, agencyId]
    );
    return res.rows.map(autoRow);
  },

  'vehicleInstallments:list': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { status } = args || {};
    const conditions = ['i.agency_id = $1'];
    const params = [agencyId];
    if (status) { params.push(status); conditions.push(`i.status = $${params.length}`); }
    const res = await autoPool.query(
      `SELECT i.*, c.name AS client_name, v.name AS vehicle_name
       FROM auto_vehicle_installments i
       JOIN auto_clients c ON c.id = i.client_id
       JOIN auto_vehicles v ON v.id = i.vehicle_id
       WHERE ${conditions.join(' AND ')}
       ORDER BY i.due_date ASC`,
      params
    );
    return res.rows.map(autoRow);
  },

  'finance:getDashboard': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);

    const [stockRes, soldRes, receivablesRes, agingRes, cashFlowRes] = await Promise.all([
      autoPool.query(
        `SELECT COUNT(*)::int AS count, COALESCE(SUM(fipe_value), 0) AS total_value
         FROM auto_vehicles WHERE agency_id = $1 AND status = 'stock'`,
        [agencyId]
      ),
      autoPool.query(
        `SELECT COUNT(*)::int AS count, COALESCE(SUM(sale_price), 0) AS total_value
         FROM auto_vehicles WHERE agency_id = $1 AND status = 'sold'`,
        [agencyId]
      ),
      autoPool.query(
        `SELECT COALESCE(SUM(expected_amount - paid_amount), 0) AS receivable
         FROM auto_vehicle_installments WHERE agency_id = $1 AND status IN ('pending', 'overdue')`,
        [agencyId]
      ),
      autoPool.query(
        `SELECT
           COALESCE(SUM(CASE WHEN due_date < CURRENT_DATE THEN expected_amount - paid_amount ELSE 0 END), 0) AS overdue,
           COALESCE(SUM(CASE WHEN due_date >= CURRENT_DATE AND due_date < CURRENT_DATE + INTERVAL '30 days' THEN expected_amount - paid_amount ELSE 0 END), 0) AS due_30d,
           COALESCE(SUM(CASE WHEN due_date >= CURRENT_DATE + INTERVAL '30 days' THEN expected_amount - paid_amount ELSE 0 END), 0) AS due_later
         FROM auto_vehicle_installments WHERE agency_id = $1 AND status IN ('pending', 'overdue')`,
        [agencyId]
      ),
      autoPool.query(
        `SELECT to_char(date_trunc('month', paid_at), 'YYYY-MM') AS month, COALESCE(SUM(paid_amount), 0) AS total
         FROM auto_vehicle_installments
         WHERE agency_id = $1 AND status = 'paid' AND paid_at >= NOW() - INTERVAL '6 months'
         GROUP BY 1 ORDER BY 1 ASC`,
        [agencyId]
      ),
    ]);

    return {
      stock: { count: stockRes.rows[0].count, totalValue: Number(stockRes.rows[0].total_value) },
      sold: { count: soldRes.rows[0].count, totalValue: Number(soldRes.rows[0].total_value) },
      receivable: Number(receivablesRes.rows[0].receivable),
      aging: {
        overdue: Number(agingRes.rows[0].overdue),
        due30d: Number(agingRes.rows[0].due_30d),
        dueLater: Number(agingRes.rows[0].due_later),
      },
      cashFlow: cashFlowRes.rows.map((r) => ({ month: r.month, total: Number(r.total) })),
    };
  },

  // Prefixo 'autoflow:' pra não colidir com 'notifications:list' do FitFlow.
  'autoflow:notifications': async (req, args) => {
    const user = await getAutoflowUser(req);
    if (!user) return [];
    const res = await autoPool.query(
      'SELECT * FROM auto_notifications WHERE user_email = $1 ORDER BY created_at DESC LIMIT 50',
      [user.email]
    );
    return res.rows.map(autoRow);
  },

  'infinityPay:getAccount': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query('SELECT id, agency_id, status, handle, due_reminders_enabled, created_at, updated_at FROM auto_infinitypay_accounts WHERE agency_id = $1', [agencyId]);
    return autoRow(res.rows[0]);
  },
};

// ── Mutations ──────────────────────────────────────────────────────────────

export const autoflowMutations = {
  // Nome namespaced de propósito: chaves genéricas como 'auth:login' já são
  // usadas pelo FitFlow em fitflow_routes.js, e como mutationHandlers em
  // convex_emu.js espalha ...autoflowMutations depois de ...fitflowMutations,
  // uma chave repetida aqui sobrescreveria o handler do FitFlow (e quebraria
  // o login/sessão de todos os apps que passam por ele) — ver incidente de
  // 2026-09-24. Toda rota específica do AutoFlow que colidiria com um nome
  // genérico usa o prefixo 'autoflow:' em vez disso.
  'autoflow:login': async (req, args) => {
    const { email, password } = args;
    const normalizedEmail = String(email || '').toLowerCase().trim();
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isAutoflowMain = !subdomain || subdomain === 'autoflow';

    const authRes = await pool.query('SELECT * FROM auth_users WHERE email = $1 LIMIT 1', [normalizedEmail]);
    if (authRes.rows.length === 0) throw new Error('Usuário ou senha incorretos.');
    const authUser = authRes.rows[0];

    const passwordOk = await bcrypt.compare(password, authUser.password_hash);
    if (!passwordOk) throw new Error('Usuário ou senha incorretos.');

    let agency = null;
    if (!isAutoflowMain) {
      agency = await resolveAgencyBySlug(subdomain);
      if (!agency) throw new Error('Revenda não encontrada.');
    }

    let localRes = await autoPool.query(
      agency ? 'SELECT * FROM auto_users WHERE email = $1 AND agency_id = $2' : 'SELECT * FROM auto_users WHERE email = $1',
      agency ? [normalizedEmail, agency.id] : [normalizedEmail]
    );
    let localUser = localRes.rows[0];

    if (!localUser) {
      if (authUser.role === 'flowos_admin') {
        const insertRes = await autoPool.query(
          `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
           VALUES ($1, $2, $3, 'admin', $4) RETURNING *`,
          [authUser.id.toString(), authUser.username || normalizedEmail.split('@')[0], normalizedEmail, agency?.id || null]
        );
        localUser = insertRes.rows[0];
      } else {
        throw new Error('Sua conta não possui permissão para acessar o AutoFlow.');
      }
    }

    const token = jwt.sign(
      { sub: authUser.id, email: authUser.email, role: authUser.role, app: 'autoflow' },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: { _id: localUser.id, email: localUser.email, name: localUser.name, role: localUser.role, agencyId: localUser.agency_id },
    };
  },

  // Cria uma nova revenda (agência) e seu usuário administrador.
  'auth:registerAgencyOwner': async (req, args) => {
    const { name, email, phone, password, agencyName, subdomain } = args;
    const normalizedEmail = String(email).toLowerCase().trim();
    const normalizedSlug = String(subdomain).toLowerCase().trim();

    const existingAuth = await pool.query('SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1', [normalizedEmail]);
    if (existingAuth.rows.length > 0) throw new Error('Este e-mail já está cadastrado.');

    const existingAgency = await resolveAgencyBySlug(normalizedSlug);
    if (existingAgency) throw new Error('Este subdomínio já está em uso.');

    const agencyRes = await autoPool.query(
      `INSERT INTO auto_agencies (name, slug, owner_name, phone, status)
       VALUES ($1, $2, $3, $4, 'active') RETURNING *`,
      [agencyName, normalizedSlug, name, phone]
    );
    const agency = agencyRes.rows[0];

    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, active, created_at, updated_at)
       VALUES ($1, $2, $3, 'autoflow_admin', 'autoflow', true, NOW(), NOW()) RETURNING id`,
      [normalizedEmail.split('@')[0], normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    const userRes = await autoPool.query(
      `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
       VALUES ($1, $2, $3, 'admin', $4) RETURNING *`,
      [authId.toString(), name, normalizedEmail, agency.id]
    );
    const localUser = userRes.rows[0];

    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'autoflow', 'auto_admin', $2, NOW())`,
      [authId, normalizedSlug]
    );

    const token = jwt.sign(
      { sub: authId, email: normalizedEmail, role: 'autoflow_admin', app: 'autoflow' },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: { _id: localUser.id, email: localUser.email, name: localUser.name, role: 'admin', agencyId: agency.id },
    };
  },

  'agencies:update': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAdmin(user);
    const fields = ['name', 'ownerName', 'phone', 'whatsapp', 'description', 'logoUrl', 'primaryColor', 'secondaryColor', 'address', 'email', 'instagram'];
    const columnMap = { ownerName: 'owner_name', logoUrl: 'logo_url', primaryColor: 'primary_color', secondaryColor: 'secondary_color' };
    const sets = [];
    const params = [];
    for (const field of fields) {
      if (args[field] !== undefined) {
        params.push(args[field]);
        sets.push(`${columnMap[field] || field} = $${params.length}`);
      }
    }
    if (sets.length === 0) return { updated: false };
    params.push(agencyId);
    await autoPool.query(`UPDATE auto_agencies SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
    return { updated: true };
  },

  'vehicles:create': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { name, vehicleType, plateOrChassis, sourceType, sourceName, purchaseDate, fipeValue, fipeBrandCode, fipeModelCode, fipeYearCode, notes, photoStorageId } = args;
    if (!name) throw new Error('Nome do veículo é obrigatório.');
    const res = await autoPool.query(
      `INSERT INTO auto_vehicles (agency_id, name, vehicle_type, plate_or_chassis, source_type, source_name, purchase_date, fipe_value, fipe_brand_code, fipe_model_code, fipe_year_code, notes, photo_storage_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
      [agencyId, name, vehicleType || 'car', plateOrChassis || null, sourceType || null, sourceName || null, purchaseDate || null, fipeValue || null, fipeBrandCode || null, fipeModelCode || null, fipeYearCode || null, notes || null, photoStorageId || null]
    );
    return autoRow(res.rows[0]);
  },

  'vehicles:update': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { id, ...updates } = args;
    const columnMap = {
      vehicleType: 'vehicle_type', plateOrChassis: 'plate_or_chassis', sourceType: 'source_type', sourceName: 'source_name',
      purchaseDate: 'purchase_date', saleDate: 'sale_date', fipeValue: 'fipe_value', fipeBrandCode: 'fipe_brand_code',
      fipeModelCode: 'fipe_model_code', fipeYearCode: 'fipe_year_code', salePrice: 'sale_price', photoStorageId: 'photo_storage_id',
    };
    const sets = [];
    const params = [];
    for (const [key, value] of Object.entries(updates)) {
      params.push(value);
      sets.push(`${columnMap[key] || key} = $${params.length}`);
    }
    if (sets.length === 0) return { updated: false };
    sets.push('updated_at = NOW()');
    params.push(id, agencyId);
    const res = await autoPool.query(
      `UPDATE auto_vehicles SET ${sets.join(', ')} WHERE id = $${params.length - 1} AND agency_id = $${params.length} RETURNING *`,
      params
    );
    return autoRow(res.rows[0]);
  },

  'vehicles:remove': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    await autoPool.query('DELETE FROM auto_vehicles WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return { removed: true };
  },

  'vehicleCosts:add': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { vehicleId, category, description, amount } = args;
    const res = await autoPool.query(
      `INSERT INTO auto_vehicle_cost_items (vehicle_id, agency_id, category, description, amount)
       VALUES ($1,$2,$3,$4,$5) RETURNING *`,
      [vehicleId, agencyId, category || null, description || null, amount]
    );
    return autoRow(res.rows[0]);
  },

  'vehicleCosts:remove': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    await autoPool.query('DELETE FROM auto_vehicle_cost_items WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return { removed: true };
  },

  'vehicleModelPhotos:upsert': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { vehicleType, fipeBrandCode, fipeModelCode, displayName, photoStorageId } = args;
    const res = await autoPool.query(
      `INSERT INTO auto_vehicle_model_photos (vehicle_type, fipe_brand_code, fipe_model_code, display_name, photo_storage_id, uploaded_by_agency_id, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6, NOW())
       ON CONFLICT (vehicle_type, fipe_brand_code, fipe_model_code)
       DO UPDATE SET display_name = EXCLUDED.display_name, photo_storage_id = EXCLUDED.photo_storage_id, updated_at = NOW()
       RETURNING *`,
      [vehicleType, fipeBrandCode, fipeModelCode, displayName || null, photoStorageId || null, agencyId]
    );
    return autoRow(res.rows[0]);
  },

  'clients:create': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { name, email, phone, cpf, notes } = args;
    if (!name) throw new Error('Nome do cliente é obrigatório.');
    const res = await autoPool.query(
      `INSERT INTO auto_clients (agency_id, name, email, phone, cpf, notes) VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [agencyId, name, email || null, phone || null, cpf || null, notes || null]
    );
    return autoRow(res.rows[0]);
  },

  'clients:update': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { id, ...updates } = args;
    const sets = [];
    const params = [];
    for (const [key, value] of Object.entries(updates)) {
      params.push(value);
      sets.push(`${key} = $${params.length}`);
    }
    if (sets.length === 0) return { updated: false };
    sets.push('updated_at = NOW()');
    params.push(id, agencyId);
    const res = await autoPool.query(
      `UPDATE auto_clients SET ${sets.join(', ')} WHERE id = $${params.length - 1} AND agency_id = $${params.length} RETURNING *`,
      params
    );
    return autoRow(res.rows[0]);
  },

  'clients:remove': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    await autoPool.query('DELETE FROM auto_clients WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return { removed: true };
  },

  // Cria a venda parcelada e gera o cronograma de parcelas automaticamente.
  'vehicleSales:create': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { vehicleId, clientId, totalAmount, downPayment, installmentCount, firstDueDate, notes } = args;

    const vehicleRes = await autoPool.query('SELECT * FROM auto_vehicles WHERE id = $1 AND agency_id = $2', [vehicleId, agencyId]);
    const vehicle = vehicleRes.rows[0];
    if (!vehicle) throw new Error('Veículo não encontrado.');
    if (vehicle.status === 'sold') throw new Error('Este veículo já foi vendido.');

    const financedAmount = Number(totalAmount) - Number(downPayment || 0);
    const count = Math.max(1, parseInt(installmentCount || 1));

    const client = await autoPool.query('SELECT id FROM auto_clients WHERE id = $1 AND agency_id = $2', [clientId, agencyId]);
    if (!client.rows[0]) throw new Error('Cliente não encontrado.');

    const saleRes = await autoPool.query(
      `INSERT INTO auto_vehicle_sales (agency_id, vehicle_id, client_id, total_amount, down_payment, installment_count, first_due_date, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [agencyId, vehicleId, clientId, totalAmount, downPayment || 0, count, firstDueDate, notes || null]
    );
    const sale = saleRes.rows[0];

    const dates = buildInstallmentDates(firstDueDate, count);
    const baseAmount = Math.floor((financedAmount / count) * 100) / 100;
    const rounding = Number((financedAmount - baseAmount * count).toFixed(2));

    for (let i = 0; i < count; i++) {
      const amount = i === count - 1 ? Number((baseAmount + rounding).toFixed(2)) : baseAmount;
      await autoPool.query(
        `INSERT INTO auto_vehicle_installments (sale_id, agency_id, vehicle_id, client_id, installment_number, due_date, expected_amount)
         VALUES ($1,$2,$3,$4,$5,$6,$7)`,
        [sale.id, agencyId, vehicleId, clientId, i + 1, dates[i], amount]
      );
    }

    await autoPool.query(
      `UPDATE auto_vehicles SET status = 'sold', sale_price = $1, sale_date = CURRENT_DATE, updated_at = NOW() WHERE id = $2`,
      [totalAmount, vehicleId]
    );

    return autoRow(sale);
  },

  'vehicleSales:cancel': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAdmin(user);
    const saleRes = await autoPool.query('SELECT * FROM auto_vehicle_sales WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    const sale = saleRes.rows[0];
    if (!sale) throw new Error('Venda não encontrada.');

    await autoPool.query(`UPDATE auto_vehicle_sales SET status = 'cancelled', updated_at = NOW() WHERE id = $1`, [sale.id]);
    await autoPool.query(`UPDATE auto_vehicle_installments SET status = 'cancelled', updated_at = NOW() WHERE sale_id = $1 AND status = 'pending'`, [sale.id]);
    await autoPool.query(`UPDATE auto_vehicles SET status = 'stock', sale_price = NULL, sale_date = NULL, updated_at = NOW() WHERE id = $1`, [sale.vehicle_id]);

    return { cancelled: true };
  },

  'vehicleInstallments:markPaid': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { id, paidAmount, paymentMethod, paymentProofStorageId } = args;
    const res = await autoPool.query(
      `UPDATE auto_vehicle_installments
       SET status = 'paid', paid_amount = $1, payment_method = $2, payment_proof_storage_id = $3, paid_at = NOW(), updated_at = NOW()
       WHERE id = $4 AND agency_id = $5 RETURNING *`,
      [paidAmount, paymentMethod || null, paymentProofStorageId || null, id, agencyId]
    );
    return autoRow(res.rows[0]);
  },

  'vehicleInstallments:updateDueDate': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query(
      `UPDATE auto_vehicle_installments SET due_date = $1, updated_at = NOW() WHERE id = $2 AND agency_id = $3 RETURNING *`,
      [args.dueDate, args.id, agencyId]
    );
    return autoRow(res.rows[0]);
  },

  'notifications:markAllRead': async (req, args) => {
    const user = await getAutoflowUser(req);
    if (!user) return { updated: 0 };
    const res = await autoPool.query(
      `UPDATE auto_notifications SET status = 'read' WHERE user_email = $1 AND status = 'unread'`,
      [user.email]
    );
    return { updated: res.rowCount };
  },

  'invitations:create': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAdmin(user);
    const token = jwt.sign({ email: args.email, agencyId }, JWT_SECRET, { expiresIn: '7d' });
    const res = await autoPool.query(
      `INSERT INTO auto_invitations (email, token, role, agency_id, expires_at)
       VALUES ($1,$2,$3,$4, NOW() + INTERVAL '7 days') RETURNING *`,
      [args.email, token, args.role || 'employee', agencyId]
    );
    return autoRow(res.rows[0]);
  },

  'infinityPay:connectAccount': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAdmin(user);
    const { handle, apiKey } = args;
    const res = await autoPool.query(
      `INSERT INTO auto_infinitypay_accounts (agency_id, status, handle, api_key, updated_at)
       VALUES ($1, 'connected', $2, $3, NOW())
       ON CONFLICT (agency_id) DO UPDATE SET status = 'connected', handle = EXCLUDED.handle, api_key = EXCLUDED.api_key, updated_at = NOW()
       RETURNING id, agency_id, status, handle, due_reminders_enabled, created_at, updated_at`,
      [agencyId, handle, apiKey]
    );
    return autoRow(res.rows[0]);
  },

  'infinityPay:disconnectAccount': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAdmin(user);
    await autoPool.query(`UPDATE auto_infinitypay_accounts SET status = 'disconnected', updated_at = NOW() WHERE agency_id = $1`, [agencyId]);
    return { disconnected: true };
  },
};

// ── Actions (efeitos externos: FIPE, InfinityPay) ─────────────────────────

export const autoflowActions = {
  'fipe:fetchBrands': async (req, args) => {
    const path = FIPE_TYPE_PATH[args.vehicleType] || 'cars';
    return fipeFetch(`/${path}/brands`);
  },

  'fipe:fetchModels': async (req, args) => {
    const path = FIPE_TYPE_PATH[args.vehicleType] || 'cars';
    return fipeFetch(`/${path}/brands/${args.brandCode}/models`);
  },

  'fipe:fetchYears': async (req, args) => {
    const path = FIPE_TYPE_PATH[args.vehicleType] || 'cars';
    return fipeFetch(`/${path}/brands/${args.brandCode}/models/${args.modelCode}/years`);
  },

  'fipe:fetchDetail': async (req, args) => {
    const path = FIPE_TYPE_PATH[args.vehicleType] || 'cars';
    return fipeFetch(`/${path}/brands/${args.brandCode}/models/${args.modelCode}/years/${args.yearCode}`);
  },

  'infinityPay:createCharge': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const { installmentId } = args;

    const installmentRes = await autoPool.query('SELECT * FROM auto_vehicle_installments WHERE id = $1 AND agency_id = $2', [installmentId, agencyId]);
    const installment = installmentRes.rows[0];
    if (!installment) throw new Error('Parcela não encontrada.');

    const accountRes = await autoPool.query('SELECT * FROM auto_infinitypay_accounts WHERE agency_id = $1', [agencyId]);
    const account = accountRes.rows[0];
    if (!account || account.status !== 'connected') throw new Error('Conta InfinityPay não conectada.');

    const amountDue = Number(installment.expected_amount) - Number(installment.paid_amount || 0);
    const charge = await createInfinityPayCharge({
      apiKey: account.api_key,
      handle: account.handle,
      amountCents: Math.round(amountDue * 100),
      description: `Parcela ${installment.installment_number} - AutoFlow`,
      externalReference: installment.id,
    });

    const res = await autoPool.query(
      `INSERT INTO auto_payment_charges (agency_id, installment_id, amount, status, provider_invoice_slug, checkout_url, capture_method)
       VALUES ($1,$2,$3,'created',$4,$5,'pix') RETURNING *`,
      [agencyId, installmentId, amountDue, charge.slug || charge.id || null, charge.url || charge.checkout_url || null]
    );

    return autoRow(res.rows[0]);
  },
};

// ── Cron: lembrete diário de parcelas a vencer (10/5/3/1 dias) + atrasadas ────
export async function runAutoflowInstallmentReminders() {
  const windows = [10, 5, 3, 1];
  let sent = 0;

  for (const days of windows) {
    const label = `d-${days}`;
    const res = await autoPool.query(
      `SELECT i.*, c.name AS client_name, c.email AS client_email, v.name AS vehicle_name
       FROM auto_vehicle_installments i
       JOIN auto_clients c ON c.id = i.client_id
       JOIN auto_vehicles v ON v.id = i.vehicle_id
       WHERE i.agency_id IS NOT NULL AND i.status = 'pending'
         AND i.due_date = CURRENT_DATE + $1::int
         AND (i.due_reminder_sent_for IS NULL OR i.due_reminder_sent_for != $2)`,
      [days, label]
    );

    for (const row of res.rows) {
      if (!row.client_email) continue;
      try {
        await sendEmail({
          to: row.client_email,
          subject: `Parcela do veículo ${row.vehicle_name} vence em ${days} dia(s)`,
          html: `<p>Olá ${row.client_name},</p><p>A parcela ${row.installment_number} do seu veículo (${row.vehicle_name}) no valor de R$ ${Number(row.expected_amount).toFixed(2)} vence em ${days} dia(s), no dia ${row.due_date}.</p>`,
        });
        await autoPool.query('UPDATE auto_vehicle_installments SET due_reminder_sent_for = $1 WHERE id = $2', [label, row.id]);
        sent++;
      } catch (err) {
        console.error('[AutoFlow Reminders] Erro ao enviar e-mail:', err.message);
      }
    }
  }

  await autoPool.query(
    `UPDATE auto_vehicle_installments SET status = 'overdue', updated_at = NOW()
     WHERE status = 'pending' AND due_date < CURRENT_DATE`
  );

  return { sent };
}
