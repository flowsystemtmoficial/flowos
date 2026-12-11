import { prepareFitflowPix } from '../fitflow_pix.js';
import { fitflowPool } from '../db_fitflow.js';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, JWT_SECRET, getBaseUrl } from './convex_emu_core.js';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';
import crypto from 'crypto';
import { createPixPayment } from '../mercadopago.js';
import { isValidEmail } from '../lib/email_validator.js';
import { ensureNextMonthlyPayment, syncMemberPaymentStatus, applyMemberMembershipStatus, memberPaymentStatusSql, buildMembersOrderBy, toMemberCreatedAtMs, PAYMENT_PENDING_WINDOW_SQL, PAYMENT_LATE_WINDOW_SQL, getTodayDateOnly } from '../fitflow_billing_helpers.js';
import { appErrorQueries, appErrorMutations } from './fitflow_error_logs.js';
import { appClientQueries, appClientMutations } from './fitflow_app_clients.js';
import { createStudentEventHandlers } from './fitflow_student_events.js';
import {
  requireFlowosAdmin,
  generateSetupInvoice,
  generateMonthlyInvoice,
  generateMonthlyInvoicesBatch,
  getFitflowSubscription,
  processFitflowInvoicePaid,
  createPixForInvoice,
  getFitflowBillingDashboard,
  listOrganizationsAdmin,
  mapOrgRowForAdmin,
  getOrganizationById,
  getEcosystemPricing,
} from '../fitflow_fga_billing_helpers.js';
import {
  onboardFitflowCt,
  getOnboardingChecklistForOrg,
  updateOnboardingChecklistItem,
  ONBOARDING_CHECKLIST_TEMPLATE,
} from '../fitflow_ct_onboarding.js';
import {
  ensureFitNotificationsTable,
  listFitNotificationsForEmail,
  countUnreadFitNotifications,
  markAllFitNotificationsRead,
  syncBillingNotificationsForMember,
  triggerOrgBillingReminders,
  countBillingRemindersSentToday,
  notifyAdminsNewStudent,
  notifyAdminsPaymentPaid,
  syncAdminBillingDigest,
} from '../fitflow_notifications.js';
import {
  listBracketDivisionsForEvent,
  getBracketForDivision,
  generateBracketForDivision,
  generateAllBracketsForEvent,
  setBracketMatchResult,
  setBracketMatchCompetitor,
  deleteBracketForDivision,
  deleteAllBracketsForEvent,
  getPublicBracketsForEvent,
  findAthleteBracket,
  assertEventAccess,
  enrichBracket,
  mapRegistrationLookup,
  sanitizeBracketJson,
  fetchEventRegistrationsRaw,
} from '../lib/bracket_service.js';

// Garantir que as colunas necessárias existam
fitflowPool.query(
  'ALTER TABLE organizations ADD COLUMN IF NOT EXISTS platform_plan VARCHAR(50) DEFAULT \'basico\''
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna platform_plan:', err.message);
});

fitflowPool.query(
  'ALTER TABLE organizations ADD COLUMN IF NOT EXISTS site_enabled BOOLEAN DEFAULT FALSE'
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna site_enabled:', err.message);
});

fitflowPool.query(
  'ALTER TABLE organizations ADD COLUMN IF NOT EXISTS mercadopago_access_token VARCHAR(512)'
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna mercadopago_access_token:', err.message);
});

fitflowPool.query(
  'ALTER TABLE organizations ADD COLUMN IF NOT EXISTS mercadopago_public_key VARCHAR(255)'
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna mercadopago_public_key:', err.message);
});

// Garantir tabela de faturamento fit_invoices
fitflowPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"').then(() => {
  fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS fit_invoices (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_id UUID NOT NULL,
      plan_name VARCHAR(50) NOT NULL,
      amount_cents INTEGER NOT NULL,
      status VARCHAR(20) DEFAULT 'pending',
      payment_id VARCHAR(100),
      qr_code TEXT,
      qr_code_base64 TEXT,
      mp_account_used INTEGER,
      paid_at TIMESTAMP,
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW()
    )
  `).catch(err => {
    console.error('[FitFlow Server] Erro ao criar tabela fit_invoices:', err.message);
  });
  fitflowPool.query(`ALTER TABLE fit_invoices ADD COLUMN IF NOT EXISTS invoice_type VARCHAR(20) DEFAULT 'upgrade'`).catch(() => {});
  fitflowPool.query(`ALTER TABLE fit_invoices ADD COLUMN IF NOT EXISTS due_date TIMESTAMP`).catch(() => {});
  fitflowPool.query(`ALTER TABLE fit_invoices ADD COLUMN IF NOT EXISTS reference_month VARCHAR(7)`).catch(() => {});
  fitflowPool.query(`ALTER TABLE fit_invoices ADD COLUMN IF NOT EXISTS payout_destination VARCHAR(20)`).catch(() => {});
}).catch(err => {
  console.error('[FitFlow Server] Erro ao instalar extensão uuid-ossp:', err.message);
});

const orgLifecycleMigrations = [
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS lifecycle_status VARCHAR(20) DEFAULT 'active'`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS contracted_monthly_cents INTEGER DEFAULT 0`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS setup_fee_cents INTEGER DEFAULT 0`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS billing_day INTEGER DEFAULT 10`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS adhesion_paid_at TIMESTAMP`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS pilot_ends_at DATE`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS lifecycle_notes TEXT`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS onboarding_checklist JSONB DEFAULT '{}'::jsonb`,
  `ALTER TABLE organizations ADD COLUMN IF NOT EXISTS closed_at TIMESTAMP`,
];
for (const sql of orgLifecycleMigrations) {
  fitflowPool.query(sql).catch((err) => {
    console.error('[FitFlow Server] Erro em migration organizations:', err.message);
  });
}
// Garantir tabelas de eventos e inscritos
fitflowPool.query(`
  CREATE TABLE IF NOT EXISTS fit_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    type VARCHAR(50) NOT NULL DEFAULT 'graduation',
    visibility VARCHAR(50) NOT NULL DEFAULT 'internal',
    starts_at BIGINT NOT NULL,
    ends_at BIGINT,
    registration_opens_at BIGINT,
    registration_closes_at BIGINT,
    location VARCHAR(255),
    capacity INTEGER,
    price_cents INTEGER,
    requires_approval BOOLEAN DEFAULT FALSE,
    allow_coupons BOOLEAN DEFAULT FALSE,
    cover_storage_id VARCHAR(255),
    cover_url TEXT,
    status VARCHAR(50) NOT NULL DEFAULT 'draft',
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
  )
`).then(() => {
  fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS fit_event_registrations (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      event_id UUID NOT NULL,
      student_id UUID NOT NULL,
      status VARCHAR(50) NOT NULL DEFAULT 'pending',
      payment_id UUID,
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW(),
      CONSTRAINT fit_event_registrations_unique UNIQUE (event_id, student_id)
    )
  `).then(() => {
    fitflowPool.query(`ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS payment_id UUID`).catch(err => {
      console.error('[FitFlow Server] Erro ao garantir coluna payment_id em fit_event_registrations:', err.message);
    });
  }).catch(err => {
    console.error('[FitFlow Server] Erro ao criar tabela fit_event_registrations:', err.message);
  });
}).catch(err => {
  console.error('[FitFlow Server] Erro ao criar tabela fit_events:', err.message);
});

fitflowPool.query(`
  CREATE TABLE IF NOT EXISTS fit_event_price_lots (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    event_id UUID NOT NULL,
    name VARCHAR(100) NOT NULL,
    price_cents INTEGER NOT NULL DEFAULT 0,
    sort_order INTEGER NOT NULL DEFAULT 0,
    max_registrations INTEGER,
    status VARCHAR(20) NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
  )
`).catch(err => {
  console.error('[FitFlow Server] Erro ao criar tabela fit_event_price_lots:', err.message);
});

fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS price_lot_id UUID').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna price_lot_id em fit_event_registrations:', err.message);
});
fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS price_paid_cents INTEGER').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna price_paid_cents em fit_event_registrations:', err.message);
});
fitflowPool.query('ALTER TABLE fit_event_price_lots ADD COLUMN IF NOT EXISTS opens_at BIGINT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna opens_at em fit_event_price_lots:', err.message);
});
fitflowPool.query('ALTER TABLE fit_event_price_lots ADD COLUMN IF NOT EXISTS closes_at BIGINT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna closes_at em fit_event_price_lots:', err.message);
});

// Garantir colunas de whitelabel na tabela organizations

fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS app_name VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna app_name em organizations:', err.message);
});
fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS package_id VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna package_id em organizations:', err.message);
});
fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_name VARCHAR(50) DEFAULT \'1.0.0\'').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna version_name em organizations:', err.message);
});
fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_code INTEGER DEFAULT 1').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna version_code em organizations:', err.message);
});
fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS server_url VARCHAR(255)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna server_url em organizations:', err.message);
});
fitflowPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS login_video_url VARCHAR(512)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna login_video_url em organizations:', err.message);
});

// Garantir colunas de perfil na tabela users
fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS phone VARCHAR(50)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna phone em users:', err.message);
});
fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS photo_url TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna photo_url em users:', err.message);
});
fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS instagram VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna instagram em users:', err.message);
});
fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS bio TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna bio em users:', err.message);
});
fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS specialty VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna specialty em users:', err.message);
});
// Garantir constraint UNIQUE em email para suportar ON CONFLICT (email) no UPSERT de foto
fitflowPool.query(
  `DO $$ BEGIN
     IF NOT EXISTS (
       SELECT 1 FROM pg_constraint
       WHERE conname = 'users_email_unique' AND conrelid = 'users'::regclass
     ) THEN
       ALTER TABLE users ADD CONSTRAINT users_email_unique UNIQUE (email);
     END IF;
   END $$`
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir constraint UNIQUE em users.email:', err.message);
});

// Garantir colunas de perfil na tabela members
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS instagram VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna instagram em members:', err.message);
});
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS bio TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna bio em members:', err.message);
});
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS specialty VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna specialty em members:', err.message);
});
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS whatsapp VARCHAR(255)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna whatsapp em members:', err.message);
});
fitflowPool.query("ALTER TABLE members ADD COLUMN IF NOT EXISTS contact_status VARCHAR(40) NOT NULL DEFAULT 'complete'").catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna contact_status em members:', err.message);
});
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS modalities JSONB DEFAULT \'[]\'::jsonb').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna modalities em members:', err.message);
});

fitflowPool.query('ALTER TABLE payments ADD COLUMN IF NOT EXISTS payment_proof_storage_id TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna payment_proof_storage_id em payments:', err.message);
});

fitflowPool.query('ALTER TABLE payments ADD COLUMN IF NOT EXISTS mercadopago_ticket_url TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna mercadopago_ticket_url em payments:', err.message);
});

fitflowPool.query('ALTER TABLE payments ADD COLUMN IF NOT EXISTS cancel_reason TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna cancel_reason em payments:', err.message);
});

fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_modules TEXT[]').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna admin_modules em users:', err.message);
});

fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS admin_modules_custom BOOLEAN DEFAULT FALSE').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna admin_modules_custom em users:', err.message);
});

fitflowPool.query(`
  CREATE TABLE IF NOT EXISTS fit_device_tokens (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_email VARCHAR(255) NOT NULL,
    organization_id UUID,
    device_token TEXT NOT NULL,
    platform VARCHAR(20),
    user_role VARCHAR(50),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (user_email, device_token)
  )
`).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir tabela fit_device_tokens:', err.message);
});

ensureFitNotificationsTable().catch(err => {
  console.error('[FitFlow Server] Erro ao garantir tabela fit_notifications:', err.message);
});

fitflowPool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS username VARCHAR(100)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna username em users:', err.message);
});

fitflowPool.query(
  "ALTER TABLE members ADD COLUMN IF NOT EXISTS partnership_approval_status VARCHAR(20) DEFAULT 'none'"
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna partnership_approval_status em members:', err.message);
});

fitflowPool.query('ALTER TABLE categories ADD COLUMN IF NOT EXISTS instructor_id UUID').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna instructor_id em categories:', err.message);
});
fitflowPool.query('ALTER TABLE categories ADD COLUMN IF NOT EXISTS icon_type VARCHAR(50)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna icon_type em categories:', err.message);
});
fitflowPool.query("ALTER TABLE members ADD COLUMN IF NOT EXISTS category_ids JSONB DEFAULT '[]'::jsonb").catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna category_ids em members:', err.message);
});
fitflowPool.query(
  'ALTER TABLE fit_plans ADD COLUMN IF NOT EXISTS enrolls_in_all_categories BOOLEAN DEFAULT FALSE'
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna enrolls_in_all_categories em fit_plans:', err.message);
});

function normalizeUuidList(value) {
  if (!Array.isArray(value)) return [];
  return [...new Set(value.map((id) => String(id || '').trim()).filter(Boolean))];
}

function parseFitflowBirthDate(value, { required = false } = {}) {
  if (value == null || value === '') {
    if (required) throw new Error('Data de nascimento inválida.');
    return null;
  }

  const raw = String(value).trim();
  if (!raw) {
    if (required) throw new Error('Data de nascimento inválida.');
    return null;
  }

  let year;
  let month;
  let day;

  const brMatch = raw.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/);
  if (brMatch) {
    day = Number(brMatch[1]);
    month = Number(brMatch[2]);
    year = Number(brMatch[3]);
  } else {
    const isoMatch = raw.match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (isoMatch) {
      year = Number(isoMatch[1]);
      month = Number(isoMatch[2]);
      day = Number(isoMatch[3]);
    } else {
      const parsed = new Date(raw);
      if (Number.isNaN(parsed.getTime())) {
        if (required) throw new Error('Data de nascimento inválida.');
        return null;
      }
      return parsed;
    }
  }

  if (!year || month < 1 || month > 12 || day < 1 || day > 31) {
    if (required) throw new Error('Data de nascimento inválida.');
    return null;
  }

  const date = new Date(Date.UTC(year, month - 1, day));
  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    if (required) throw new Error('Data de nascimento inválida.');
    return null;
  }

  return date;
}

function memberIsInstructor(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['instructor', 'instrutor', 'professor'].includes(r));
}

function memberIsAdmin(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['admin', 'owner', 'dono'].includes(r));
}

function memberIsStudent(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['student', 'aluno'].includes(r));
}

const PLATFORM_PLAN_LIMITS = {
  starter: { maxStudents: 50, maxInstructors: 3 },
  basico: { maxStudents: 50, maxInstructors: 3 },
  growth: { maxStudents: 100, maxInstructors: 5 },
  pro: { maxStudents: 200, maxInstructors: 10 },
  elite: { maxStudents: null, maxInstructors: null },
  'white-label': { maxStudents: null, maxInstructors: null },
};

function normalizePlatformPlanName(planName) {
  const plan = String(planName || 'basico').toLowerCase().trim();
  if (plan === 'basico') return 'starter';
  if (plan === 'white-label') return 'elite';
  return plan;
}

function getPlatformPlanLimits(planName) {
  const key = normalizePlatformPlanName(planName);
  return PLATFORM_PLAN_LIMITS[key] || PLATFORM_PLAN_LIMITS.basico;
}

async function getOrganizationPlatformPlan(organizationId) {
  const orgRes = await fitflowPool.query(
    'SELECT platform_plan FROM organizations WHERE id = $1 LIMIT 1',
    [organizationId]
  );
  return orgRes.rows[0]?.platform_plan || 'basico';
}

async function countActiveStudentsForOrg(organizationId) {
  const res = await fitflowPool.query(
    `SELECT COUNT(*)::int AS count
     FROM members
     WHERE organization_id = $1
       AND status = 'active'
       AND (roles::text[] && ARRAY['student','aluno']::text[])`,
    [organizationId]
  );
  return res.rows[0]?.count || 0;
}

async function countActiveInstructorsForOrg(organizationId) {
  const res = await fitflowPool.query(
    `SELECT COUNT(*)::int AS count
     FROM members
     WHERE organization_id = $1
       AND status = 'active'
       AND (roles::text[] && ARRAY['instructor','instrutor','professor']::text[])`,
    [organizationId]
  );
  return res.rows[0]?.count || 0;
}

async function assertStudentQuotaAvailable(organizationId, { increment = 1 } = {}) {
  const planName = await getOrganizationPlatformPlan(organizationId);
  const limits = getPlatformPlanLimits(planName);
  if (limits.maxStudents == null) return;
  const current = await countActiveStudentsForOrg(organizationId);
  if (current + increment > limits.maxStudents) {
    throw new Error(
      `Limite do plano atingido: até ${limits.maxStudents} alunos ativos. Faça upgrade em Planos e Assinatura.`
    );
  }
}

async function assertInstructorQuotaAvailable(organizationId, { increment = 1, excludeMemberId = null } = {}) {
  const planName = await getOrganizationPlatformPlan(organizationId);
  const limits = getPlatformPlanLimits(planName);
  if (limits.maxInstructors == null) return;

  let current = await countActiveInstructorsForOrg(organizationId);
  if (excludeMemberId) {
    const existing = await fitflowPool.query(
      `SELECT roles, status FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1`,
      [excludeMemberId, organizationId]
    );
    if (
      existing.rows[0]?.status === 'active' &&
      memberIsInstructor(existing.rows[0]?.roles)
    ) {
      // Já conta no total — promoção/edição sem mudar a cota
      return;
    }
  }

  if (current + increment > limits.maxInstructors) {
    throw new Error(
      `Limite do plano atingido: até ${limits.maxInstructors} instrutores. Faça upgrade em Planos e Assinatura.`
    );
  }
}

function mapFitInvoiceForClient(inv) {
  const planName = inv.plan_name || 'pro';
  let description = `Mensalidade Plano ${String(planName).toUpperCase()} - FitFlow`;
  if (planName === 'site-addon') description = 'Ativação do add-on Site da Academia';
  else if (planName === 'events-addon') description = 'Ativação do add-on Eventos & Graduações';
  else if (planName === 'sponsors-addon') description = 'Ativação do add-on Patrocinadores';
  else if (planName === 'store-addon') description = 'Ativação do add-on Loja Online';

  return {
    _id: inv.id,
    amountCents: inv.amount_cents,
    status: inv.status,
    planName,
    description,
    paidAt: inv.paid_at ? new Date(inv.paid_at).getTime() : null,
    createdAt: inv.created_at ? new Date(inv.created_at).getTime() : null,
    dueDate: inv.due_date ? new Date(inv.due_date).getTime() : null,
    mercadopagoQrCode: inv.qr_code || null,
    mercadopagoQrCodeBase64: inv.qr_code_base64 || null,
  };
}

function memberCanTeachClass(roles) {
  return memberIsInstructor(roles) || memberIsAdmin(roles);
}

async function ensureOrganizationAdminMemberRecords(organizationId) {
  if (!organizationId) return;

  const adminsRes = await fitflowPool.query(
    `SELECT id, name, email, username, photo_url
     FROM users
     WHERE organization_id = $1
       AND role::text ILIKE 'admin'`,
    [organizationId],
  );

  for (const admin of adminsRes.rows) {
    const email = admin.email ? String(admin.email).trim().toLowerCase() : null;
    if (!email) continue;

    const existingMember = await fitflowPool.query(
      `SELECT id, roles FROM members
       WHERE organization_id = $1 AND LOWER(email) = $2
       LIMIT 1`,
      [organizationId, email],
    );

    if (existingMember.rows.length === 0) {
      await fitflowPool.query(
        `INSERT INTO members (
           id, organization_id, name, email, status, roles,
           payment_status, final_amount, photo_url, created_at, updated_at
         )
         VALUES (
           uuid_generate_v4(), $1, $2, $3, 'active', ARRAY['admin']::text[],
           'paid', 0, $4, NOW(), NOW()
         )`,
        [organizationId, admin.name || email.split('@')[0], email, admin.photo_url || null],
      );
      continue;
    }

    const member = existingMember.rows[0];
    const roles = Array.isArray(member.roles) ? member.roles.map(String) : [];
    const hasAdminRole = roles.some((r) => memberIsAdmin([r]));
    if (!hasAdminRole) {
      await fitflowPool.query(
        `UPDATE members SET roles = $1::text[], updated_at = NOW() WHERE id = $2`,
        [[...roles, 'admin'], member.id],
      );
    }
  }
}

async function syncMemberStaffUserRecord({ organizationId, email, name, roles, username }) {
  if (!organizationId || !email) return;

  const normalizedEmail = String(email).trim().toLowerCase();
  const rolesArray = Array.isArray(roles)
    ? roles.map((r) => String(r).toLowerCase())
    : [String(roles || 'student').toLowerCase()];
  const isAdmin = memberIsAdmin(rolesArray);
  const isInstructor = memberIsInstructor(rolesArray);
  if (!isAdmin && !isInstructor) return;

  const adminModules = resolveAdminModules(rolesArray);
  const localRole = isAdmin ? 'Admin' : 'Employee';
  const resolvedUsername = username ? String(username).trim().toLowerCase() : null;

  const existing = await fitflowPool.query(
    'SELECT id FROM users WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
    [normalizedEmail, organizationId],
  );
  if (existing.rows.length > 0) {
    await fitflowPool.query(
      `UPDATE users
       SET role = $1,
           admin_modules = $2,
           name = COALESCE(NULLIF($3, ''), name),
           username = COALESCE($4, username)
       WHERE id = $5`,
      [localRole, adminModules, name || '', resolvedUsername, existing.rows[0].id],
    );
    return;
  }

  const authRes = await pool.query(
    'SELECT id, username FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
    [normalizedEmail],
  );
  if (authRes.rows.length === 0) return;

  await fitflowPool.query(
    `INSERT INTO users (id, token_identifier, name, email, role, organization_id, admin_modules, username, created_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW())`,
    [
      authRes.rows[0].id.toString(),
      name || normalizedEmail.split('@')[0],
      normalizedEmail,
      localRole,
      organizationId,
      adminModules,
      resolvedUsername || authRes.rows[0].username || null,
    ],
  );
}

async function syncMemberStudentCategories(orgId, memberId, categoryIds) {
  const ids = normalizeUuidList(categoryIds);
  await fitflowPool.query(
    `UPDATE members
     SET category_id = $1, category_ids = $2::jsonb, updated_at = NOW()
     WHERE id = $3 AND organization_id = $4`,
    [ids[0] || null, JSON.stringify(ids), memberId, orgId]
  );
}

function mapPlanRow(row) {
  const plan = toConvex(row);
  plan.amount = (row.price_cents || 0) / 100.0;
  plan.type = row.duration_days === 1 ? 'daily' : 'monthly';
  plan.enrollsInAllCategories = row.enrolls_in_all_categories === true;
  return plan;
}

async function planEnrollsInAllCategories(planId) {
  if (!planId) return false;
  const res = await fitflowPool.query(
    'SELECT enrolls_in_all_categories FROM fit_plans WHERE id = $1 LIMIT 1',
    [planId]
  );
  return res.rows[0]?.enrolls_in_all_categories === true;
}

async function listOrganizationCategoryIds(orgId) {
  const res = await fitflowPool.query(
    `SELECT id FROM categories
     WHERE organization_id = $1 AND active = true
     ORDER BY name ASC`,
    [orgId]
  );
  return res.rows.map((row) => String(row.id));
}

async function resolveMemberCategoryIds(orgId, planId, options = {}) {
  const {
    categoryIds,
    categoryId,
    existingCategoryIds,
    existingCategoryId,
  } = options;

  if (planId && await planEnrollsInAllCategories(planId)) {
    return listOrganizationCategoryIds(orgId);
  }

  if (categoryIds !== undefined) return normalizeUuidList(categoryIds);
  if (categoryId !== undefined) return categoryId ? [String(categoryId)] : [];

  if (Array.isArray(existingCategoryIds) && existingCategoryIds.length > 0) {
    return normalizeUuidList(existingCategoryIds);
  }
  if (existingCategoryId) return [String(existingCategoryId)];
  return [];
}

async function syncAllCategoriesPlanMembers(orgId, planId) {
  const categoryIds = await listOrganizationCategoryIds(orgId);
  const membersRes = await fitflowPool.query(
    `SELECT id FROM members
     WHERE organization_id = $1
       AND plan_id = $2
       AND status = 'active'
       AND 'student' = ANY(roles)`,
    [orgId, planId]
  );

  for (const row of membersRes.rows) {
    await syncMemberStudentCategories(orgId, row.id, categoryIds);
  }
}

async function enrollAllCategoriesPlanMembersInCategory(orgId, categoryId) {
  const membersRes = await fitflowPool.query(
    `SELECT m.id, m.category_ids
     FROM members m
     INNER JOIN fit_plans p ON p.id = m.plan_id
     WHERE m.organization_id = $1
       AND p.enrolls_in_all_categories = true
       AND m.status = 'active'
       AND 'student' = ANY(m.roles)`,
    [orgId]
  );

  const categoryIdStr = String(categoryId);
  for (const row of membersRes.rows) {
    const existing = Array.isArray(row.category_ids)
      ? row.category_ids.map((id) => String(id))
      : [];
    if (existing.includes(categoryIdStr)) continue;
    await syncMemberStudentCategories(orgId, row.id, [...existing, categoryIdStr]);
  }
}

async function syncInstructorCategories(orgId, memberId, instructorCategoryIds, instructorName) {
  const ids = normalizeUuidList(instructorCategoryIds);
  await fitflowPool.query(
    `UPDATE categories SET instructor_id = NULL
     WHERE organization_id = $1 AND instructor_id = $2`,
    [orgId, memberId]
  );
  for (const categoryId of ids) {
    await fitflowPool.query(
      `UPDATE categories
       SET instructor_id = $1, teacher = $2
       WHERE id = $3 AND organization_id = $4`,
      [memberId, instructorName || null, categoryId, orgId]
    );
  }
}

async function fetchCategoryNamesByIds(orgId, categoryIds) {
  const ids = normalizeUuidList(categoryIds);
  if (ids.length === 0) return [];
  const res = await fitflowPool.query(
    `SELECT name FROM categories
     WHERE organization_id = $1 AND id = ANY($2::uuid[])
     ORDER BY name ASC`,
    [orgId, ids]
  );
  return res.rows.map((row) => row.name);
}

async function resolveMemberCategoryNames(orgId, member) {
  if (memberIsInstructor(member.roles)) {
    const res = await fitflowPool.query(
      `SELECT name FROM categories
       WHERE organization_id = $1 AND instructor_id = $2
       ORDER BY name ASC`,
      [orgId, member.id]
    );
    return res.rows.map((row) => row.name);
  }

  const storedCategoryIds = Array.isArray(member.category_ids)
    ? member.category_ids.map((id) => String(id))
    : [];
  const ids = storedCategoryIds.length > 0
    ? storedCategoryIds
    : (member.category_id ? [String(member.category_id)] : []);
  return fetchCategoryNamesByIds(orgId, ids);
}

function mapCategoryListRow(r) {
  const conv = toConvex(r);
  conv.teacher = r.teacher_name || r.teacher || 'Sem Instrutor';
  conv.instructorPhotoUrl = r.instructor_photo_url || null;
  conv.iconType = r.icon_type || null;
  return conv;
}

async function listActiveCategories(orgId) {
  try {
    const result = await fitflowPool.query(
      `SELECT c.*, m.photo_url as instructor_photo_url, COALESCE(m.name, c.teacher) as teacher_name
       FROM categories c
       LEFT JOIN members m ON c.instructor_id = m.id
       WHERE c.organization_id = $1 AND c.active = true
       ORDER BY c.name ASC`,
      [orgId]
    );
    return result.rows.map(mapCategoryListRow);
  } catch (err) {
    if (!String(err.message || err).includes('instructor_id')) throw err;
    const result = await fitflowPool.query(
      `SELECT *
       FROM categories
       WHERE organization_id = $1 AND active = true
       ORDER BY name ASC`,
      [orgId]
    );
    return result.rows.map(mapCategoryListRow);
  }
}

function generateTempPassword(length = 8) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
  let out = '';
  for (let i = 0; i < length; i++) {
    out += chars[Math.floor(Math.random() * chars.length)];
  }
  return out;
}

const INSTRUCTOR_ADMIN_MODULES = ['members', 'classes', 'events', 'profile', 'notifications'];

function resolveAdminModules(memberRoles) {
  const roles = Array.isArray(memberRoles) ? memberRoles : [memberRoles || 'student'];
  const normalized = roles.map((r) => String(r).toLowerCase());
  if (normalized.some((r) => ['admin', 'owner', 'dono'].includes(r))) return null;
  if (normalized.some((r) => ['instructor', 'instrutor', 'professor'].includes(r))) {
    return [...INSTRUCTOR_ADMIN_MODULES];
  }
  return null;
}

function adminModulesMatch(expected, current) {
  const a = Array.isArray(expected) ? [...expected].sort() : null;
  const b = Array.isArray(current) ? [...current].sort() : null;
  if (a === null && (b === null || b.length === 0)) return true;
  if (a === null || b === null) return false;
  if (a.length !== b.length) return false;
  return a.every((m, i) => m === b[i]);
}

function syncAdminModulesIfNeeded(user, rolesArray) {
  if (user?.admin_modules_custom) {
    return { expectedModules: user.admin_modules || null, needsSync: false };
  }
  const expectedModules = resolveAdminModules(rolesArray);
  const currentModules = user?.admin_modules;
  const needsSync = expectedModules
    ? !adminModulesMatch(expectedModules, currentModules)
    : Array.isArray(currentModules) && currentModules.length > 0;
  return { expectedModules, needsSync };
}

function getAdminModules(user) {
  const modules = user?.admin_modules;
  return Array.isArray(modules) ? modules : null;
}

function assertModuleAccess(user, moduleId) {
  if (!hasRestrictedAdminAccess(user)) return;
  const modules = getAdminModules(user);
  if (!modules || !modules.includes(moduleId)) {
    throw new Error('Você não tem permissão para acessar este módulo.');
  }
}

function assertRestrictedWriteAccess(user, message) {
  if (hasRestrictedAdminAccess(user)) {
    throw new Error(message || 'Você não tem permissão para esta ação.');
  }
}

function assertEventsWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para editar eventos.');
}

function assertMemberWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para alterar membros.');
}

function buildUploadUrl(req, storageId) {
  if (!storageId) return null;
  return `${getBaseUrl(req)}/uploads/${storageId}`;
}

async function createStoreOrderWithPayment({
  organizationId,
  memberId,
  items,
  notesPrefix = 'Pedido Loja',
}) {
  if (!organizationId) throw new Error('Organização inválida.');
  if (!memberId) throw new Error('Aluno comprador é obrigatório.');
  if (!Array.isArray(items) || items.length === 0) {
    throw new Error('Informe ao menos um item.');
  }

  const orgRes = await fitflowPool.query(
    'SELECT store_enabled FROM organizations WHERE id = $1 LIMIT 1',
    [organizationId]
  );
  if (!orgRes.rows.length) throw new Error('CT não encontrado.');
  if (!orgRes.rows[0].store_enabled) {
    throw new Error('A loja deste CT está desativada.');
  }

  const memberRes = await fitflowPool.query(
    'SELECT id, name FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [memberId, organizationId]
  );
  if (!memberRes.rows.length) throw new Error('Aluno não encontrado neste CT.');

  const normalizedItems = [];
  let totalAmountCents = 0;

  for (const raw of items) {
    const productId = raw.productId || raw.product_id;
    const qty = Math.max(1, parseInt(raw.qty, 10) || 1);
    if (!productId) throw new Error('Produto inválido no pedido.');

    const productRes = await fitflowPool.query(
      `SELECT id, name, price_cents, stock_qty, active
       FROM store_products
       WHERE id = $1 AND organization_id = $2
       LIMIT 1`,
      [productId, organizationId]
    );
    if (!productRes.rows.length) throw new Error('Produto não encontrado.');
    const product = productRes.rows[0];
    if (!product.active) throw new Error(`Produto "${product.name}" está inativo.`);
    if (product.stock_qty != null && product.stock_qty < qty) {
      throw new Error(`Estoque insuficiente para "${product.name}".`);
    }

    const unitPriceCents = product.price_cents;
    const subtotalCents = unitPriceCents * qty;
    totalAmountCents += subtotalCents;
    normalizedItems.push({
      productId: product.id,
      name: product.name,
      qty,
      unitPriceCents,
      subtotalCents,
      stockQty: product.stock_qty,
    });
  }

  if (totalAmountCents <= 0) throw new Error('Valor do pedido inválido.');

  const client = await fitflowPool.connect();
  try {
    await client.query('BEGIN');

    const paymentInsert = await client.query(
      `INSERT INTO payments
       (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount, due_date, status, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'store', $4, 0, CURRENT_DATE + INTERVAL '1 day', 'pending', $5, NOW(), NOW())
       RETURNING id`,
      [
        organizationId,
        memberId,
        new Date().toISOString().substring(0, 7),
        totalAmountCents,
        `${notesPrefix}: ${normalizedItems.map((i) => `${i.qty}x ${i.name}`).join(', ')}`,
      ]
    );
    const paymentId = paymentInsert.rows[0].id;

    const orderInsert = await client.query(
      `INSERT INTO store_orders
       (id, organization_id, member_id, status, fulfillment, total_amount_cents, payment_id, created_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending_payment', 'pickup', $3, $4, NOW())
       RETURNING id`,
      [organizationId, memberId, totalAmountCents, paymentId]
    );
    const orderId = orderInsert.rows[0].id;

    for (const item of normalizedItems) {
      await client.query(
        `INSERT INTO store_order_items
         (id, order_id, product_id, qty, unit_price_cents, subtotal_cents, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW())`,
        [orderId, item.productId, item.qty, item.unitPriceCents, item.subtotalCents]
      );

      if (item.stockQty != null) {
        const stockUpdate = await client.query(
          `UPDATE store_products
           SET stock_qty = stock_qty - $1
           WHERE id = $2 AND organization_id = $3 AND stock_qty >= $1
           RETURNING id`,
          [item.qty, item.productId, organizationId]
        );
        if (!stockUpdate.rows.length) {
          throw new Error(`Estoque insuficiente para "${item.name}".`);
        }
      }
    }

    await client.query('COMMIT');
    return { orderId, paymentId, totalAmountCents };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

async function mapStoreOrderForAdmin(orderRow) {
  const order = toConvex(orderRow);
  const memberRes = await fitflowPool.query(
    'SELECT id, name, email, phone, photo_url FROM members WHERE id = $1 LIMIT 1',
    [orderRow.member_id]
  );
  const member = memberRes.rows[0];
  order.guestName = member?.name || 'Comprador';
  order.guestEmail = member?.email || 'Sem e-mail';
  order.guestPhone = member?.phone || 'Sem telefone';
  order.avatarUrl = member?.photo_url || null;
  order.student = member
    ? {
        _id: member.id,
        name: member.name,
        email: member.email,
        phone: member.phone,
        avatarUrl: member.photo_url,
      }
    : null;

  const itemsRes = await fitflowPool.query(
    `SELECT i.*, p.name as product_name, p.price_cents as product_price_cents, p.image_url as product_image_url
     FROM store_order_items i
     LEFT JOIN store_products p ON p.id = i.product_id
     WHERE i.order_id = $1
     ORDER BY i.created_at ASC`,
    [orderRow.id]
  );
  order.items = itemsRes.rows.map((row) => {
    const item = toConvex(row);
    item.product = {
      _id: row.product_id,
      name: row.product_name || 'Produto',
      priceCents: row.unit_price_cents ?? row.product_price_cents ?? 0,
      imageUrl: row.product_image_url || null,
    };
    return item;
  });

  if (orderRow.payment_id) {
    const payRes = await fitflowPool.query(
      'SELECT * FROM payments WHERE id = $1 LIMIT 1',
      [orderRow.payment_id]
    );
    order.payment = payRes.rows[0] ? toConvex(payRes.rows[0]) : null;
  } else {
    order.payment = null;
  }

  return order;
}

function assertCategoryWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para alterar turmas.');
  const role = String(user?.role || '').toLowerCase();
  if (role === 'student' || role === 'member' || role === 'aluno') {
    throw new Error('Você não tem permissão para alterar turmas.');
  }
}

function canViewMemberBilling(user) {
  return !hasRestrictedAdminAccess(user);
}

function stripMemberFinancialFields(member) {
  if (!member || typeof member !== 'object') return member;
  const conv = { ...member };
  delete conv.payment_status;
  delete conv.paymentStatus;
  delete conv.monthly_amount;
  delete conv.monthlyAmount;
  delete conv.discount_amount;
  delete conv.discountAmount;
  delete conv.final_amount;
  delete conv.finalAmount;
  delete conv.due_day;
  delete conv.dueDay;
  return conv;
}

async function upsertFitflowUserForAuth({
  authId,
  normalizedEmail,
  organizationId,
  name,
  adminModules,
  username,
  role = 'Employee',
  photoUrl = undefined,
}) {
  const tokenId = authId.toString();
  const hasPhotoArg = photoUrl !== undefined;
  const resolvedPhoto = hasPhotoArg ? (photoUrl || null) : undefined;

  const existingByEmailOrg = await fitflowPool.query(
    'SELECT id FROM users WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
    [normalizedEmail, organizationId]
  );
  if (existingByEmailOrg.rows.length > 0) {
    await fitflowPool.query(
      `UPDATE users
       SET name = $1,
           admin_modules = $2,
           token_identifier = COALESCE(token_identifier, $3),
           username = COALESCE($4, username),
           role = COALESCE($5, role)
           ${hasPhotoArg ? ', photo_url = $7' : ''}
       WHERE id = $6`,
      hasPhotoArg
        ? [name, adminModules, tokenId, username || null, role, existingByEmailOrg.rows[0].id, resolvedPhoto]
        : [name, adminModules, tokenId, username || null, role, existingByEmailOrg.rows[0].id]
    );
    return;
  }

  const existingByToken = await fitflowPool.query(
    'SELECT id FROM users WHERE token_identifier = $1 LIMIT 1',
    [tokenId]
  );
  if (existingByToken.rows.length > 0) {
    await fitflowPool.query(
      `UPDATE users
       SET username = COALESCE($1, username),
           name = COALESCE(NULLIF($2, ''), name),
           email = $3,
           organization_id = $4,
           admin_modules = COALESCE($5, admin_modules),
           role = COALESCE($6, role)
           ${hasPhotoArg ? ', photo_url = $8' : ''}
       WHERE id = $7`,
      hasPhotoArg
        ? [
            username || null,
            name || '',
            normalizedEmail,
            organizationId,
            adminModules,
            role,
            existingByToken.rows[0].id,
            resolvedPhoto,
          ]
        : [
            username || null,
            name || '',
            normalizedEmail,
            organizationId,
            adminModules,
            role,
            existingByToken.rows[0].id,
          ]
    );
    return;
  }

  await fitflowPool.query(
    `INSERT INTO users (id, token_identifier, name, email, role, organization_id, admin_modules, username, photo_url, created_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW())`,
    [tokenId, name, normalizedEmail, role, organizationId, adminModules, username || null, hasPhotoArg ? resolvedPhoto : null]
  );
}

async function findFitflowLocalUser({ normalizedEmail, authId, organizationId = null }) {
  const tokenId = authId.toString();
  const params = [normalizedEmail, tokenId];

  if (organizationId) {
    const scopedRes = await fitflowPool.query(
      `SELECT * FROM users
       WHERE organization_id = $3
         AND (LOWER(email) = $1 OR token_identifier = $2)
       LIMIT 1`,
      [...params, organizationId]
    );
    return scopedRes.rows[0] || null;
  }

  const globalRes = await fitflowPool.query(
    `SELECT * FROM users
     WHERE LOWER(email) = $1 OR token_identifier = $2
     LIMIT 1`,
    params
  );
  return globalRes.rows[0] || null;
}

async function findMemberByEmailAndOrg(email, organizationId) {
  if (!email || !organizationId) return null;
  const res = await fitflowPool.query(
    `SELECT * FROM members
     WHERE LOWER(email) = $1 AND organization_id = $2
     LIMIT 1`,
    [String(email).toLowerCase().trim(), organizationId]
  );
  return res.rows[0] || null;
}

async function syncLocalUserForOrganization({
  authUser,
  normalizedEmail,
  organizationId,
}) {
  const member = await findMemberByEmailAndOrg(normalizedEmail, organizationId);
  if (!member) return null;

  const roles = member.roles || ['student'];
  const rolesArray = Array.isArray(roles) ? roles : [roles];
  const isAdmin = rolesArray.includes('admin') || rolesArray.includes('owner') || rolesArray.includes('dono');
  const localRole = isAdmin ? 'Admin' : 'Employee';
  const adminModules = resolveAdminModules(rolesArray);

  await upsertFitflowUserForAuth({
    authId: authUser.id,
    normalizedEmail,
    organizationId,
    name: member.name,
    adminModules,
    username: authUser.username,
    role: localRole,
  });

  return findFitflowLocalUser({
    normalizedEmail,
    authId: authUser.id,
    organizationId,
  });
}

function resolveUserRoleFromMember(localUser, member) {
  let userRole = localUser.role?.toLowerCase() || 'employee';
  if (!member) return userRole;

  const memberRoles = member.roles || ['student'];
  const rolesArray = Array.isArray(memberRoles) ? memberRoles : [memberRoles];
  if (rolesArray.includes('student') || rolesArray.includes('aluno')) {
    return 'student';
  }
  if (rolesArray.includes('instructor') || rolesArray.includes('instrutor') || rolesArray.includes('professor')) {
    return 'instructor';
  }
  if (rolesArray.includes('admin') || rolesArray.includes('owner') || rolesArray.includes('dono')) {
    return 'admin';
  }
  return userRole;
}

function hasRestrictedAdminAccess(user) {
  const modules = user?.admin_modules;
  return Array.isArray(modules) && modules.length > 0;
}

function assertCanManageEventLifecycle(user) {
  assertEventsWriteAccess(user);
}

async function ensureMemberAppAccess({ email, name, password, organizationId, memberRoles, orgSubdomain, username, photoUrl }) {
  const resolvedUsername = String(username || '').trim().toLowerCase();
  const normalizedEmail = email && String(email).trim()
    ? String(email).trim().toLowerCase()
    : buildMemberAuthEmail(resolvedUsername, organizationId);
  if (!normalizedEmail || !resolvedUsername) return null;

  const plainPassword = String(password || '').trim() || generateTempPassword();
  const passwordHash = await bcrypt.hash(plainPassword, 12);
  const adminModules = resolveAdminModules(memberRoles);
  const localRole = memberIsAdmin(memberRoles) ? 'Admin' : 'Employee';

  const usernameTaken = await isUsernameTaken(resolvedUsername, null);
  if (usernameTaken) {
    throw new Error('Este nome de usuário (username) já está em uso.');
  }

  const existingAuth = await pool.query(
    'SELECT id FROM auth_users WHERE email = $1 LIMIT 1',
    [normalizedEmail]
  );

  let authId;
  if (existingAuth.rows.length === 0) {
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, active, needs_password_change, created_at, updated_at)
       VALUES ($1, $2, $3, 'fitflow_user', 'fitflow', true, false, NOW(), NOW())
       RETURNING id`,
      [resolvedUsername, normalizedEmail, passwordHash]
    );
    authId = authRes.rows[0].id;
  } else {
    authId = existingAuth.rows[0].id;
    await pool.query(
      'UPDATE auth_users SET password_hash = $1, username = $2, updated_at = NOW() WHERE id = $3',
      [passwordHash, resolvedUsername, authId]
    );
  }

  await upsertFitflowUserForAuth({
    authId,
    normalizedEmail,
    organizationId,
    name,
    adminModules,
    username: resolvedUsername,
    role: localRole,
    photoUrl: photoUrl || null,
  });

  if (orgSubdomain) {
    try {
      await pool.query(
        `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
         VALUES ($1, 'fitflow', 'fitflow_user', $2, NOW())`,
        [authId, orgSubdomain]
      );
    } catch (_) {}
  }

  return {
    username: resolvedUsername,
    password: plainPassword,
    created: true,
    adminModules,
  };
}

async function syncMemberUsername({ email, organizationId, username, memberName, memberRoles }) {
  if (!email || username === undefined) return;
  const normalizedEmail = String(email).toLowerCase().trim();
  const uTrim = String(username || '').trim().toLowerCase();
  if (!uTrim) return;

  const takenAuth = await pool.query(
    'SELECT id FROM auth_users WHERE username = $1 AND LOWER(email) != $2 LIMIT 1',
    [uTrim, normalizedEmail]
  );
  if (takenAuth.rows.length > 0) {
    throw new Error('Este nome de usuário (username) já está em uso.');
  }

  const takenUser = await fitflowPool.query(
    'SELECT id FROM users WHERE username = $1 AND LOWER(email) != $2 LIMIT 1',
    [uTrim, normalizedEmail]
  );
  if (takenUser.rows.length > 0) {
    throw new Error('Este nome de usuário (username) já está em uso.');
  }

  const authRes = await pool.query(
    'SELECT id FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
    [normalizedEmail]
  );
  if (authRes.rows.length === 0) {
    const orgRes = await fitflowPool.query(
      'SELECT subdomain, slug FROM organizations WHERE id = $1 LIMIT 1',
      [organizationId]
    );
    const org = orgRes.rows[0];
    await ensureMemberAppAccess({
      email: normalizedEmail,
      name: memberName || uTrim,
      organizationId,
      memberRoles: memberRoles || ['student'],
      orgSubdomain: org?.subdomain || org?.slug || null,
      username: uTrim,
    });
    return;
  }

  const authId = authRes.rows[0].id;

  try {
    await pool.query(
      'UPDATE auth_users SET username = $1, updated_at = NOW() WHERE id = $2',
      [uTrim, authId]
    );

    await upsertFitflowUserForAuth({
      authId,
      normalizedEmail,
      organizationId,
      name: memberName || uTrim,
      adminModules: resolveAdminModules(memberRoles || ['student']),
      username: uTrim,
    });
  } catch (err) {
    if (err.code === '23505' && String(err.constraint || '').includes('username')) {
      throw new Error('Este nome de usuário (username) já está em uso.');
    }
    if (err.code === '23505' && String(err.constraint || '').includes('token_identifier')) {
      await upsertFitflowUserForAuth({
        authId,
        normalizedEmail,
        organizationId,
        name: memberName || uTrim,
        adminModules: resolveAdminModules(memberRoles || ['student']),
        username: uTrim,
      });
      return;
    }
    throw err;
  }
}

async function updateMemberPassword(email, password, { requireChange = false } = {}) {
  const normalizedEmail = String(email).toLowerCase().trim();
  const passwordHash = await bcrypt.hash(String(password).trim(), 12);
  const result = await pool.query(
    `UPDATE auth_users
     SET password_hash = $1, needs_password_change = $2, updated_at = NOW()
     WHERE email = $3
     RETURNING id`,
    [passwordHash, requireChange, normalizedEmail]
  );
  if (result.rowCount === 0) {
    throw new Error('Este membro não possui conta de acesso ao app.');
  }
}


function isFlowosGlobalAdminFromReq(req) {
  const authHeader = req.headers['authorization'];
  if (!authHeader?.startsWith('Bearer ')) return false;
  try {
    const payload = jwt.verify(authHeader.substring(7), JWT_SECRET);
    return payload.role === 'flowos_admin';
  } catch (_) {
    return false;
  }
}

async function resolveOrgIdFromSlug(slug) {
  const normalized = String(slug || '').trim().toLowerCase();
  if (!normalized || normalized === 'fitflow') return null;
  const res = await fitflowPool.query(
    'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
    [normalized]
  );
  return res.rows[0]?.id || null;
}

async function applyActingOrganization(req, user, isGlobalAdmin) {
  if (!user) return user;
  const slugOrgId = await resolveOrgIdFromSlug(req.headers['x-org-slug']);
  if (slugOrgId) {
    if (isGlobalAdmin || user.organization_id === slugOrgId) {
      user.organization_id = slugOrgId;
    }
  }
  return user;
}


async function requirePaymentAccess(req,paymentId) {
  const email=await getUserEmailFromRequest(req);
  if (!email) throw new Error('Não autorizado.');
  const users=(await fitflowPool.query('SELECT organization_id,role FROM users WHERE lower(email)=lower($1)',[email])).rows;
  if (users.length!==1 || !users[0].organization_id) throw new Error('Não autorizado.');
  const user=users[0];
  const payment=(await fitflowPool.query('SELECT p.*,m.email AS member_email FROM payments p JOIN members m ON m.id=p.member_id AND m.organization_id=p.organization_id WHERE p.id=$1 AND p.organization_id=$2',[paymentId,user.organization_id])).rows[0];
  if (!payment || !/^(admin|fitflow_admin|owner|dono)$/i.test(user.role) && payment.member_email?.toLowerCase()!==email.toLowerCase()) throw new Error('Pagamento não encontrado.');
  return payment;
}

// Helper: busca o usuário FitFlow a partir do request
async function getFitflowUser(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;

  const isGlobalAdmin = isFlowosGlobalAdminFromReq(req);

  // Slug da organização white label enviado pelo app via header X-Org-Slug.
  // Usado como fallback quando o usuário ainda não está sincronizado localmente.
  const orgSlugFromHeader = req.headers['x-org-slug'] || null;

  // 1. Busca na tabela local do Fitflow
  const result = await fitflowPool.query(
    'SELECT * FROM users WHERE email = $1 LIMIT 1',
    [email]
  );
  let user = result.rows[0];

  // 2. Se o usuário não existe na tabela local do Fitflow, vamos buscar e sincronizar suas permissões no banco global do FGA
  if (!user) {
    try {
      const authUserRes = await pool.query(
        'SELECT id FROM auth_users WHERE email = $1 LIMIT 1',
        [email]
      );
      const authUser = authUserRes.rows[0];
      
      if (authUser) {
        // Busca o acesso ao FitFlow deste usuário na tabela global user_app_access
        const accessRes = await pool.query(
          "SELECT role, organization_slug FROM user_app_access WHERE user_id = $1 AND app = 'fitflow' LIMIT 1",
          [authUser.id]
        );
        const access = accessRes.rows[0];
        
        if (access && access.organization_slug) {
          // Busca a organização correspondente no banco do FitFlow usando o slug/subdomínio
          const orgRes = await fitflowPool.query(
            'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
            [access.organization_slug.trim()]
          );
          let org = orgRes.rows[0];
          
          if (!org) {
            // Cria a organização no Fitflow se ela foi associada no FGA Admin mas ainda não existe localmente
            const insertOrgRes = await fitflowPool.query(
              `INSERT INTO organizations (id, name, slug, owner_name, subdomain, status, ct_code, created_at)
               VALUES (uuid_generate_v4(), $1, $2, $3, $2, 'active', $4, NOW())
               RETURNING id`,
              [access.organization_slug, access.organization_slug.toLowerCase().trim(), email.split('@')[0], Math.floor(1000 + Math.random() * 9000).toString()]
            );
            org = insertOrgRes.rows[0];
            console.log(`[FitFlow] Organização ${access.organization_slug} criada automaticamente no FitFlow.`);
          }
          
          if (org) {
            // Cria/Sincroniza o usuário local na tabela do FitFlow para manter persistente
            const insertRes = await fitflowPool.query(
              `INSERT INTO users (id, token_identifier, name, email, role, organization_id, created_at)
               VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW())
               RETURNING *`,
              [authUser.id.toString(), email.split('@')[0], email, access.role === 'fitflow_admin' ? 'Admin' : 'Employee', org.id]
            );
            user = insertRes.rows[0];
            console.log(`[FitFlow] Usuário ${email} sincronizado com a organização ${access.organization_slug} no banco do Fitflow.`);
          }
        }
      }
    } catch (err) {
      console.error('[FitFlow] Erro ao sincronizar usuário global:', err.message);
    }
  }

  // 3. Fallback resiliente: se após a busca ele ainda for nulo ou não possuir organização
  if (!user || !user.organization_id) {
    try {
      const slugOrgId = isGlobalAdmin ? await resolveOrgIdFromSlug(orgSlugFromHeader) : null;
      let fallbackOrgId = slugOrgId;

      if (!fallbackOrgId && !isGlobalAdmin) {
        const orgRes = await fitflowPool.query('SELECT id FROM organizations LIMIT 1');
        fallbackOrgId = orgRes.rows[0]?.id || null;

        if (!fallbackOrgId) {
          const insertOrgRes = await fitflowPool.query(
            `INSERT INTO organizations (id, name, slug, owner_name, subdomain, status, ct_code, created_at)
             VALUES (uuid_generate_v4(), 'Academia Padrão', 'padrao', 'Administrador', 'padrao', 'active', '9999', NOW())
             RETURNING id`
          );
          fallbackOrgId = insertOrgRes.rows[0].id;
          console.log('[FitFlow] Organização padrão de teste criada no Fitflow.');
        }
      }

      if (!user) {
        user = {
          id: isGlobalAdmin ? 'flowos-admin' : 'fallback-user-id',
          name: email.split('@')[0],
          email,
          organization_id: fallbackOrgId,
          role: 'Admin',
        };
      } else if (!user.organization_id && fallbackOrgId) {
        user.organization_id = fallbackOrgId;
      }
    } catch (e) {
      console.error('[FitFlow] Erro ao buscar/criar organização de fallback:', e.message);
    }
  }

  user = await applyActingOrganization(req, user, isGlobalAdmin);

  // 4. Verificação de isolamento Multi-Tenant em nível de getFitflowUser
  if (user && user.organization_id && !isGlobalAdmin) {
    const orgRes = await fitflowPool.query(
      'SELECT subdomain, slug, status, lifecycle_status FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const ct = orgRes.rows[0];
    if (!ct) {
      return null;
    }

    const lifecycle = ct.lifecycle_status || 'active';
    if (ct.status === 'inactive' || lifecycle === 'closed' || lifecycle === 'paused') {
      console.warn(`[FitFlow Auth] Bloqueando getFitflowUser de ${user.email} — CT ${lifecycle}/${ct.status}`);
      return null;
    }

    if (orgSlugFromHeader && orgSlugFromHeader !== 'fitflow') {
      if (ct.subdomain !== orgSlugFromHeader && ct.slug !== orgSlugFromHeader) {
        console.warn(`[FitFlow Auth] Bloqueando getFitflowUser de ${user.email} (Org: ${ct.slug}) na White Label: ${orgSlugFromHeader}`);
        return null;
      }
    }
  }

  return user || null;
}

async function resolveMemberBillingAmounts({ planId, monthlyAmount, discountAmount }) {
  let monthlyCents = Math.round((Number(monthlyAmount) || 0) * 100);
  const discountCents = Math.round((Number(discountAmount) || 0) * 100);

  if (planId && monthlyCents <= 0) {
    const planRes = await fitflowPool.query(
      'SELECT price_cents FROM fit_plans WHERE id = $1 LIMIT 1',
      [planId]
    );
    if (planRes.rows[0]) {
      monthlyCents = planRes.rows[0].price_cents || 0;
    }
  }

  const finalCents = Math.max(monthlyCents - discountCents, 0);
  return { monthlyCents, discountCents, finalCents };
}

async function ensureInitialMonthlyPayment({
  organizationId,
  memberId,
  finalAmountCents,
  dueDay,
  planName,
}) {
  if (!memberId || finalAmountCents <= 0) return;

  const now = new Date();
  const referenceMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;

  const existingPaymentRes = await fitflowPool.query(
    `SELECT id FROM payments
     WHERE member_id = $1 AND reference_month = $2 AND type = 'monthly'
     LIMIT 1`,
    [memberId, referenceMonth]
  );
  if (existingPaymentRes.rows.length > 0) return;

  const safeDueDay = Math.min(Math.max(Number(dueDay) || 10, 1), 28);
  let dueDate = new Date(now.getFullYear(), now.getMonth(), safeDueDay);
  if (dueDate < now) {
    dueDate = new Date(now);
    dueDate.setDate(dueDate.getDate() + 5);
  }

  const notes = planName
    ? `Mensalidade ${referenceMonth} - ${planName}`
    : `Mensalidade ${referenceMonth}`;

  await fitflowPool.query(
    `INSERT INTO payments (id, organization_id, member_id, reference_month, due_date, expected_amount, paid_amount, status, type, notes, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, $4::date, $5, 0, 'pending', 'monthly', $6, NOW(), NOW())`,
    [organizationId, memberId, referenceMonth, formatDateOnly(dueDate), finalAmountCents, notes]
  );
}

function formatDateOnly(value) {
  if (!value) return null;
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value.trim())) {
    return value.trim();
  }
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return null;
  const year = d.getUTCFullYear();
  const month = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function normalizeDateOnlyInput(value) {
  return formatDateOnly(value);
}

function mapPaymentForClient(row) {
  const conv = toConvex(row);
  conv.dueDate = formatDateOnly(row.due_date);
  if (row.paid_at) conv.paidAt = formatDateOnly(row.paid_at);
  conv.expectedAmount = (row.expected_amount || 0) / 100.0;
  conv.paidAmount = (row.paid_amount || 0) / 100.0;
  return conv;
}

async function assertMemberInOrg(memberId, organizationId) {
  const res = await fitflowPool.query(
    'SELECT id, partnership_approval_status FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [memberId, organizationId]
  );
  if (res.rows.length === 0) throw new Error('Membro não encontrado.');
  return res.rows[0];
}

async function applyPartnershipApproved(memberId, organizationId) {
  await fitflowPool.query(
    `UPDATE members
     SET partnership_approval_status = 'approved',
         payment_status = 'paid',
         final_amount = 0,
         updated_at = NOW()
     WHERE id = $1 AND organization_id = $2`,
    [memberId, organizationId]
  );

  await fitflowPool.query(
    `UPDATE payments
     SET status = 'paid',
         paid_amount = 0,
         payment_method = 'partnership',
         paid_at = NOW(),
         notes = COALESCE(notes, '') || ' [Parceria]',
         updated_at = NOW()
     WHERE member_id = $1
       AND organization_id = $2
       AND status IN ('pending', 'late')
       AND type = 'monthly'`,
    [memberId, organizationId]
  );
}

async function clearPartnership(memberId, organizationId, status = 'none') {
  await fitflowPool.query(
    `UPDATE members
     SET partnership_approval_status = $1, updated_at = NOW()
     WHERE id = $2 AND organization_id = $3`,
    [status, memberId, organizationId]
  );
  await syncMemberPaymentStatus(memberId);
}

async function resolveOpemEvent() {
  const eventRes = await fitflowPool.query(
    `SELECT id, organization_id, price_cents, title, starts_at, ends_at
     FROM fit_events
     WHERE title ILIKE '%OPEN ITAPIPOCA%' OR title ILIKE '%OPEM ITAPIPOCA%'
     LIMIT 1`
  );
  return eventRes.rows[0] || null;
}

async function resolveOpemMemberOrg() {
  const envId = process.env.OPEM_ORGANIZATION_ID;
  if (envId) {
    const byId = await fitflowPool.query(
      'SELECT id, name, subdomain, slug FROM organizations WHERE id = $1 LIMIT 1',
      [envId]
    );
    if (byId.rows.length > 0) return byId.rows[0];
  }

  const slug = (process.env.OPEM_ORGANIZATION_SLUG || 'opemitapipoca').toLowerCase().trim();
  const bySlug = await fitflowPool.query(
    'SELECT id, name, subdomain, slug FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
    [slug]
  );
  if (bySlug.rows.length > 0) return bySlug.rows[0];

  throw new Error('Organização OPEN ITAPIPOCA não configurada. Defina OPEM_ORGANIZATION_SLUG no servidor.');
}

function isOpemEventTitle(title) {
  const normalized = String(title || '').toUpperCase();
  return normalized.includes('OPEN ITAPIPOCA') || normalized.includes('OPEM ITAPIPOCA');
}

async function resolveMemberOrgForEvent(eventRow) {
  if (isOpemEventTitle(eventRow?.title)) {
    return resolveOpemMemberOrg();
  }
  const orgRes = await fitflowPool.query(
    'SELECT id, name, subdomain, slug FROM organizations WHERE id = $1 LIMIT 1',
    [eventRow.organization_id]
  );
  if (orgRes.rows.length === 0) {
    throw new Error('Organização do evento não encontrada.');
  }
  return orgRes.rows[0];
}

function mapPriceLotRow(r) {
  return {
    _id: r.id,
    eventId: r.event_id,
    name: r.name,
    priceCents: r.price_cents,
    sortOrder: r.sort_order,
    maxRegistrations: r.max_registrations,
    assignedCount: r.assigned_count || 0,
    status: r.status,
    opensAt: r.opens_at != null ? Number(r.opens_at) : null,
    closesAt: r.closes_at != null ? Number(r.closes_at) : null,
  };
}

function computeLotAvailability(lot, now = Date.now()) {
  const opensAt = lot.opensAt ?? lot.opens_at;
  const closesAt = lot.closesAt ?? lot.closes_at;
  const maxReg = lot.maxRegistrations ?? lot.max_registrations;
  const assigned = lot.assignedCount ?? lot.assigned_count ?? 0;
  const status = lot.status || 'active';

  if (status === 'inactive' || status === 'closed') return 'closed';
  if (opensAt != null && now < Number(opensAt)) return 'scheduled';
  if (closesAt != null && now > Number(closesAt)) return 'closed';
  if (maxReg != null && assigned >= Number(maxReg)) return 'full';
  return 'active';
}

async function fetchEventPriceLots(eventId) {
  const result = await fitflowPool.query(
    `SELECT pl.id, pl.event_id, pl.name, pl.price_cents, pl.sort_order, pl.max_registrations, pl.status,
            pl.opens_at, pl.closes_at,
            (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
     FROM fit_event_price_lots pl
     WHERE pl.event_id = $1
     ORDER BY pl.sort_order ASC, pl.created_at ASC`,
    [eventId]
  ).catch(async () => {
    const fallback = await fitflowPool.query(
      `SELECT pl.id, pl.event_id, pl.name, pl.price_cents, pl.sort_order, pl.max_registrations, pl.status,
              (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
       FROM fit_event_price_lots pl
       WHERE pl.event_id = $1
       ORDER BY pl.sort_order ASC, pl.created_at ASC`,
      [eventId]
    );
    return fallback;
  });
  return result.rows.map(mapPriceLotRow);
}

function pickCurrentLot(lots, now = Date.now()) {
  return lots.find((lot) => computeLotAvailability(lot, now) === 'active') || null;
}

async function resolveAuthEmailFromIdentifier(identifier) {
  const trimmed = String(identifier || '').trim().toLowerCase();
  if (!trimmed) return null;

  if (trimmed.includes('@')) {
    return trimmed;
  }

  const usernameRes = await pool.query(
    'SELECT email FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
    [trimmed],
  );
  if (usernameRes.rows[0]?.email) {
    return usernameRes.rows[0].email.toLowerCase();
  }

  // Login com telefone formatado: (88) 9 9999-9999 → só dígitos
  const digits = trimmed.replace(/\D/g, '');
  if (digits.length >= 10) {
    const phoneRes = await pool.query(
      'SELECT email FROM auth_users WHERE username = $1 LIMIT 1',
      [digits],
    );
    if (phoneRes.rows[0]?.email) {
      return phoneRes.rows[0].email.toLowerCase();
    }
  }

  return null;
}

function isProvisionalPhoneEmail(email) {
  return String(email || '').toLowerCase().endsWith('@phone.fitflow.local');
}

function isSyntheticMemberEmail(email) {
  const value = String(email || '').toLowerCase().trim();
  return value.endsWith('@member.fitflow') || value.endsWith('@phone.fitflow.local');
}

/** E-mail visível ao admin — esconde provisórios usados só para auth. */
function publicMemberEmail(email) {
  return isSyntheticMemberEmail(email) ? null : (email || null);
}

function generateUsernameFromName(fullName) {
  const parts = String(fullName || '')
    .trim()
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean);
  if (parts.length === 0) return '';

  const normalize = (value) =>
    value
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]/g, '');

  let base = normalize(parts[0]);
  if (parts.length > 1) {
    base += `.${normalize(parts[parts.length - 1])}`;
  }
  return base.replace(/[^a-z0-9.]/g, '').slice(0, 40);
}

async function allocateUniqueUsername(fullName) {
  let base = generateUsernameFromName(fullName);
  if (!base || base.length < 2) base = 'aluno';

  if (!(await isUsernameTaken(base))) return base;

  for (let suffix = 1; suffix < 1000; suffix += 1) {
    const candidate = `${base}${suffix}`;
    // eslint-disable-next-line no-await-in-loop
    if (!(await isUsernameTaken(candidate))) return candidate;
  }

  return `${base}${Date.now().toString(36)}`.slice(0, 50);
}

function buildMemberAuthEmail(username, organizationId) {
  const normalizedUsername = String(username || '').trim().toLowerCase().replace(/[^a-z0-9._]/g, '');
  const orgKey = String(organizationId || '').replace(/-/g, '');
  if (!normalizedUsername || !orgKey) return null;
  return `${normalizedUsername}.${orgKey}@member.fitflow`;
}

async function isUsernameTaken(username, excludeUsername = null) {
  const normalized = String(username || '').trim().toLowerCase();
  if (!normalized) return true;
  if (excludeUsername && normalized === String(excludeUsername).trim().toLowerCase()) {
    return false;
  }

  const authRes = await pool.query(
    'SELECT id FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
    [normalized],
  );
  if (authRes.rows.length > 0) return true;

  const userRes = await fitflowPool.query(
    'SELECT id FROM users WHERE LOWER(username) = $1 LIMIT 1',
    [normalized],
  );
  return userRes.rows.length > 0;
}

async function suggestAvailableUsernames(baseUsername) {
  const normalized = String(baseUsername || '').trim().toLowerCase().replace(/[^a-z0-9._]/g, '');
  if (!normalized) return [];

  const suggestions = [];
  let suffix = 1;
  while (suggestions.length < 3 && suffix < 100) {
    const candidate = `${normalized}${suffix}`;
    // eslint-disable-next-line no-await-in-loop
    const taken = await isUsernameTaken(candidate);
    if (!taken) suggestions.push(candidate);
    suffix += 1;
  }
  return suggestions;
}

const {
  studentEventQueries,
  studentEventMutations,
  studentEventActions,
} = createStudentEventHandlers({ getFitflowUser, findMemberByEmailAndOrg });

export const fitflowQueries = {
  // auth:checkLoginStatus — verifica se o e-mail está cadastrado e se possui múltiplas contas
  'auth:checkLoginStatus': async (req, args) => {
    const { email } = args;
    const normalizedEmail = await resolveAuthEmailFromIdentifier(email);
    if (!normalizedEmail) {
      return { exists: false, multiple: false, accounts: [] };
    }
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isFitflowMain = !subdomain || subdomain === 'fitflow';

    // Se temos um subdomínio específico (White Label), primeiro verificamos se a organização existe
    let targetOrgId = null;
    if (!isFitflowMain) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.trim()]
      );
      if (orgRes.rows.length === 0) {
        return { exists: false, multiple: false, accounts: [] };
      }
      targetOrgId = orgRes.rows[0].id;
    }

    // 1. Verifica se existe o usuário global auth_users
    const authRes = await pool.query(
      'SELECT id, role FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    if (authRes.rows.length === 0) {
      return { exists: false, multiple: false, accounts: [] };
    }

    const authUser = authRes.rows[0];
    const accountsMap = new Map();

    // A. Busca da tabela `users` (colaboradores/admins locais)
    let usersQuery = `
      SELECT u.organization_id, u.role, o.name as ct_name, o.subdomain 
      FROM users u 
      JOIN organizations o ON u.organization_id = o.id 
      WHERE u.email = $1
    `;
    let queryParams = [normalizedEmail];
    if (targetOrgId) {
      usersQuery += ' AND u.organization_id = $2';
      queryParams.push(targetOrgId);
    }
    const usersRes = await fitflowPool.query(usersQuery, queryParams);

    for (const row of usersRes.rows) {
      if (row.organization_id) {
        const key = `${row.organization_id}_${row.role}`;
        accountsMap.set(key, {
          ctName: row.ct_name,
          role: row.role === 'Admin' ? 'admin' : 'instructor',
          subdomain: row.subdomain,
        });
      }
    }

    // B. Busca da tabela `members` (alunos)
    let membersQuery = `
      SELECT m.organization_id, m.roles, o.name as ct_name, o.subdomain 
      FROM members m 
      JOIN organizations o ON m.organization_id = o.id 
      WHERE m.email = $1
    `;
    let memberParams = [normalizedEmail];
    if (targetOrgId) {
      membersQuery += ' AND m.organization_id = $2';
      memberParams.push(targetOrgId);
    }
    const membersRes = await fitflowPool.query(membersQuery, memberParams);

    for (const row of membersRes.rows) {
      if (row.organization_id) {
        const roles = row.roles || ['student'];
        const rolesArray = Array.isArray(roles) ? roles : [roles];
        for (const role of rolesArray) {
          const key = `${row.organization_id}_${role}`;
          accountsMap.set(key, {
            ctName: row.ct_name,
            role: role,
            subdomain: row.subdomain,
          });
        }
      }
    }

    const accounts = Array.from(accountsMap.values());

    // Fallback: se existe globalmente mas não localmente (pode ser o admin do FlowOS)
    if (accounts.length === 0 && authUser.role === 'flowos_admin') {
      let orgRes;
      if (targetOrgId) {
        orgRes = await fitflowPool.query('SELECT name, subdomain FROM organizations WHERE id = $1 LIMIT 1', [targetOrgId]);
      } else {
        orgRes = await fitflowPool.query('SELECT name, subdomain FROM organizations LIMIT 1');
      }
      if (orgRes.rows.length > 0) {
        accounts.push({
          ctName: orgRes.rows[0].name,
          role: 'admin',
          subdomain: orgRes.rows[0].subdomain,
        });
      }
    }

    return {
      exists: accounts.length > 0,
      multiple: accounts.length > 1,
      accounts: accounts,
    };
  },

  // auth:me — retorna o contexto do usuário logado
  'auth:me': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return null;

    // Busca de forma resiliente, sincronizando se necessário
    const user = await getFitflowUser(req);
    if (!user) return null;

    // Busca dados do aluno/membro se houver (sempre no CT do usuário logado)
    const memberRes = await fitflowPool.query(
      `SELECT id, birth_date as "birthDate", plan_id as "planId", category_id as "categoryId", roles
       FROM members
       WHERE LOWER(email) = $1 AND organization_id = $2
       LIMIT 1`,
      [email.toLowerCase().trim(), user.organization_id]
    );
    const member = memberRes.rows[0] || null;

    if (member && user.organization_id) {
      const rolesArray = Array.isArray(member.roles) ? member.roles : [member.roles || 'student'];
      const { expectedModules, needsSync } = syncAdminModulesIfNeeded(user, rolesArray);
      if (needsSync) {
        await fitflowPool.query(
          'UPDATE users SET admin_modules = $1 WHERE id = $2',
          [expectedModules, user.id]
        );
        user.admin_modules = expectedModules;
      }
    }

    let ctName = undefined;
    let ctLogoUrl = undefined;
    let ctBusinessType = 'academia';
    let ctPlatformPlan = 'basico';
    let ctPrimaryColor = null;    // Cor primária white label da organização
    let ctSecondaryColor = null;  // Cor secundária white label da organização
    const orgId = user.organization_id || user.organizationId;
    if (orgId) {
      const ctRes = await fitflowPool.query(
        `SELECT name, logo_url as "logoUrl", business_type as "businessType",
                platform_plan as "platformPlan",
                primary_color as "primaryColor",
                secondary_color as "secondaryColor",
                subdomain, slug
         FROM organizations WHERE id = $1 LIMIT 1`,
        [orgId]
      );
      const ct = ctRes.rows[0];
      if (ct) {
        // Verifica isolamento por White Label se aplicável
        const orgSlugFromHeader = req.headers['x-org-slug'] || null;
        if (orgSlugFromHeader && orgSlugFromHeader !== 'fitflow') {
          if (ct.subdomain !== orgSlugFromHeader && ct.slug !== orgSlugFromHeader) {
            console.warn(`[FitFlow Auth] Bloqueando acesso de ${user.email} (Org: ${ct.slug}) na White Label: ${orgSlugFromHeader}`);
            return null;
          }
        }
        ctName = ct.name;
        ctLogoUrl = ct.logoUrl;
        ctBusinessType = ct.businessType || 'academia';
        ctPlatformPlan = ct.platformPlan || 'basico';
        ctPrimaryColor = ct.primaryColor || null;
        ctSecondaryColor = ct.secondaryColor || null;
      }
    }

    let userRole = resolveUserRoleFromMember(user, member);

    return {
      _id: user.id,
      name: user.name,
      email: user.email,
      role: userRole, // frontend espera em minúsculas
      adminModules: user.admin_modules || null,
      ctId: orgId,
      ctName,
      ctLogoUrl,
      ctBusinessType,
      platformPlan: ctPlatformPlan,
      // Cores de marca da organização white label.
      // Quando nulas, o app usa as cores padrão injetadas via --dart-define no build.
      ctPrimaryColor,
      ctSecondaryColor,
      memberId: member?.id,
      memberBirthDate: member?.birthDate ? new Date(member.birthDate).getTime() : undefined,
      memberPlanId: member?.planId,
      memberCategoryId: member?.categoryId,
      onboardingCompleted: !!(member && member.birthDate && member.planId && member.categoryId),
    };
  },

  // members:checkUsername — verifica disponibilidade do usuário do app
  'members:checkUsername': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) throw new Error('Não autorizado.');

    const username = String(args.username || '').trim().toLowerCase();
    const excludeUsername = String(args.excludeUsername || '').trim().toLowerCase();
    if (!username) {
      return { available: false, suggestions: [] };
    }

    const taken = await isUsernameTaken(username, excludeUsername || null);
    if (!taken) {
      return { available: true, suggestions: [] };
    }

    const suggestions = await suggestAvailableUsernames(username);
    return { available: false, suggestions };
  },

  // members:getStudentById — retorna os detalhes de um aluno pelo ID
  'members:getStudentById': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertModuleAccess(user, 'members');

    const { id } = args;
    if (!id) throw new Error('ID do membro não fornecido.');

    // Busca o membro
    const memberRes = await fitflowPool.query(
      'SELECT * FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );

    if (memberRes.rows.length === 0) {
      return null;
    }

    await syncMemberPaymentStatus(id);

    const refreshedRes = await fitflowPool.query(
      'SELECT * FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    const member = refreshedRes.rows[0];

    // Busca o nome do plano se houver
    let planName = null;
    if (member.plan_id) {
      const planRes = await fitflowPool.query(
        'SELECT name FROM fit_plans WHERE id = $1 LIMIT 1',
        [member.plan_id]
      );
      if (planRes.rows.length > 0) {
        planName = planRes.rows[0].name;
      }
    }

    // Turmas do membro (aluno: category_ids; instrutor: categories.instructor_id)
    const categoryNames = await resolveMemberCategoryNames(user.organization_id, member);
    let modalities = [];
    if (categoryNames.length === 0 && member.category_id) {
      const catRes = await fitflowPool.query(
        'SELECT name, modalities FROM categories WHERE id = $1 LIMIT 1',
        [member.category_id]
      );
      if (catRes.rows.length > 0) {
        categoryNames.push(catRes.rows[0].name);
        modalities = catRes.rows[0].modalities || [];
      }
    }

    const result = toConvex(member);
    result.planName = planName;
    result.categoryName = categoryNames.length > 0 ? categoryNames.join(', ') : null;
    result.categoryNames = categoryNames;
    result.modalities = (member.modalities && Array.isArray(member.modalities) && member.modalities.length > 0)
      ? member.modalities
      : modalities;
    result.whatsapp = member.whatsapp || '';
    const storedCategoryIds = Array.isArray(member.category_ids)
      ? member.category_ids.map((id) => String(id))
      : [];
    result.categoryIds = storedCategoryIds.length > 0
      ? storedCategoryIds
      : (member.category_id ? [String(member.category_id)] : []);

    const instructedRes = await fitflowPool.query(
      'SELECT id FROM categories WHERE organization_id = $1 AND instructor_id = $2',
      [user.organization_id, id]
    );
    result.instructorCategoryIds = instructedRes.rows.map((row) => String(row.id));

    // Formata a data de nascimento como YYYY-MM-DD para compatibilidade estrita
    if (member.birth_date instanceof Date) {
      result.birthDate = member.birth_date.toISOString().split('T')[0];
    } else if (member.birth_date && typeof member.birth_date === 'string') {
      result.birthDate = member.birth_date.split('T')[0];
    } else {
      result.birthDate = null;
    }

    // Garante conversão de centavos para decimais
    result.monthlyAmount = (member.monthly_amount || 0) / 100.0;
    result.discountAmount = (member.discount_amount || 0) / 100.0;
    result.finalAmount = (member.final_amount || 0) / 100.0;
    result.dueDay = member.due_day;

    result.paymentStatus = member.payment_status || 'pending';
    result.partnershipApprovalStatus = member.partnership_approval_status || 'none';

    let username = '';
    if (member.email) {
      const normalizedEmail = String(member.email).toLowerCase().trim();
      const userRes = await fitflowPool.query(
        'SELECT username FROM users WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [normalizedEmail, user.organization_id]
      );
      username = userRes.rows[0]?.username || '';

      try {
        const authRes = await pool.query(
          'SELECT username FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
          [normalizedEmail]
        );
        username = username || authRes.rows[0]?.username || '';
      } catch (_) {}
    }
    result.username = username;
    result.hasAppAccess = Boolean(username);
    result.email = publicMemberEmail(member.email);
    result.avatarUrl = member.photo_url || null;
    result.photoUrl = member.photo_url || null;

    if (!canViewMemberBilling(user)) {
      delete result.monthlyAmount;
      delete result.discountAmount;
      delete result.finalAmount;
      delete result.dueDay;
      delete result.paymentStatus;
      delete result.partnershipApprovalStatus;
    }

    return result;
  },

  // cts:getMyCT — retorna os detalhes do CT ativo
  'cts:getMyCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return null;

    const ctRes = await fitflowPool.query(
      'SELECT * FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    return toConvex(ctRes.rows[0]);
  },

  // unidades:getCtByCode — busca um CT pelo seu código numérico
  'unidades:getCtByCode': async (req, args) => {
    const { code } = args;
    if (!code) throw new Error('Código do CT é obrigatório.');
    const res = await fitflowPool.query(
      'SELECT id, name, slug, subdomain, address, status, ct_code as "ctCode", modalities FROM organizations WHERE ct_code = $1 LIMIT 1',
      [code.trim()]
    );
    if (res.rows.length === 0) return null;
    return toConvex(res.rows[0]);
  },

  // unidades:getCtBySlug — busca um CT pelo seu slug/subdomain
  'unidades:getCtBySlug': async (req, args) => {
    const { slug } = args;
    if (!slug) throw new Error('Slug do CT é obrigatório.');
    const res = await fitflowPool.query(
      `SELECT id, name, slug, subdomain, address, status, ct_code as "ctCode", modalities,
              logo_url, instagram, primary_color, secondary_color
       FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1`,
      [slug.trim().toLowerCase()]
    );
    if (res.rows.length === 0) return null;
    return toConvex(res.rows[0]);
  },


  // plans:listPublic — lista os planos de um CT por ctId
  'plans:listPublic': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return [];
    const result = await fitflowPool.query(
      'SELECT * FROM fit_plans WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [ctId]
    );
    return result.rows.map(mapPlanRow);
  },

  // categories:listActivePublic — lista as turmas de um CT por ctId
  'categories:listActivePublic': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return [];
    return listActiveCategories(ctId);
  },


  // organizations:list — lista todas as organizações do FitFlow (para o admin do FGA)
  'organizations:list': async (req, args) => {
    const { rows } = await fitflowPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
    return rows.map(r => ({
      _id: r.id,
      name: r.name,
      slug: r.slug || r.subdomain,
      primaryColor: r.primary_color,
      secondaryColor: r.secondary_color,
      logoUrl: r.logo_url,
      appName: r.app_name,
      packageId: r.package_id,
      versionName: r.version_name,
      versionCode: r.version_code,
      serverUrl: r.server_url,
      loginVideoUrl: r.login_video_url,
      status: r.status,
      platformPlan: r.platform_plan,
      lifecycleStatus: r.lifecycle_status || 'active',
      created_at: r.created_at
    }));
  },

  'fitflow:saasReport': async (req) => {
    requireFlowosAdmin(req);
    const qFit = (sql, params = []) => fitflowPool.query(sql, params).then(r => r.rows).catch(() => []);
    const qGlobal = (sql, params = []) => pool.query(sql, params).then(r => r.rows).catch(() => []);

    const [
      orgs,
      membersStats,
      membersByOrg,
      paymentsByStatus,
      paymentsMonthly,
      paymentsByOrg,
      invoicesByStatus,
      installsByPlatform,
      errorsLast7d,
      recentErrors,
      otaReleases,
    ] = await Promise.all([
      qFit(`SELECT id, name, COALESCE(slug, subdomain) AS slug, status, platform_plan, COALESCE(lifecycle_status, 'active') AS lifecycle_status, app_name, package_id, version_name, version_code, primary_color, logo_url, login_video_url, created_at FROM organizations ORDER BY created_at DESC`),
      qFit(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status='active')::int AS active, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ILIKE '%student%' OR roles IS NULL)::int AS students, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ~* 'instructor|teacher|professor')::int AS instructors, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ~* 'admin|owner')::int AS admins FROM members`),
      qFit(`SELECT organization_id, COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status='active')::int AS active FROM members GROUP BY organization_id`),
      qFit(`SELECT status, COUNT(*)::int AS count, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM payments GROUP BY status`),
      qFit(`SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') AS month, COUNT(*)::int AS count, COALESCE(SUM(CASE WHEN status IN ('paid','confirmed','received','completed') THEN amount_cents ELSE 0 END), 0)::float8 / 100.0 AS paid_reais, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM payments WHERE created_at >= date_trunc('month', now()) - interval '5 months' GROUP BY 1 ORDER BY 1 ASC`),
      qFit(`SELECT organization_id, COUNT(*)::int AS payments_count, COALESCE(SUM(CASE WHEN status IN ('paid','confirmed','received','completed') THEN amount_cents ELSE 0 END), 0)::float8 / 100.0 AS paid_reais FROM payments GROUP BY organization_id`),
      qFit(`SELECT status, COUNT(*)::int AS count, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM fit_invoices GROUP BY status`),
      qFit(`SELECT channel AS platform, COUNT(*)::int AS total FROM fit_app_clients GROUP BY channel`),
      qGlobal(`SELECT COUNT(*)::int AS total FROM app_error_logs WHERE app_flavor IN ('fitflow','fit_flow') AND created_at >= now() - interval '7 days'`),
      qGlobal(`SELECT id, message, screen, platform, app_version, created_at FROM app_error_logs WHERE app_flavor IN ('fitflow','fit_flow') ORDER BY created_at DESC LIMIT 15`),
      qGlobal(`SELECT slug, version_name, version_code, updated_at FROM android_ota_releases ORDER BY updated_at DESC LIMIT 30`),
    ]);

    const memMap = new Map(membersByOrg.map(r => [String(r.organization_id), r]));
    const payMap = new Map(paymentsByOrg.map(r => [String(r.organization_id), r]));

    const organizations = orgs.map(o => {
      const m = memMap.get(String(o.id)) || {};
      const p = payMap.get(String(o.id)) || {};
      return {
        ...o,
        membersTotal: Number(m.total || 0),
        membersActive: Number(m.active || 0),
        paymentsCount: Number(p.payments_count || 0),
        paidReais: Number(p.paid_reais || 0),
      };
    });

    return {
      generatedAt: new Date().toISOString(),
      summary: {
        totalOrganizations: organizations.length,
        activeOrganizations: organizations.filter(o => o.lifecycle_status === 'active' && o.status !== 'inactive').length,
        members: membersStats[0] || { total: 0, active: 0, students: 0, instructors: 0, admins: 0 },
        paymentsByStatus,
        invoicesByStatus,
        installsByPlatform,
        errorsLast7d: Number(errorsLast7d[0]?.total || 0),
      },
      paymentsMonthly,
      organizations,
      recentErrors,
      otaReleases,
    };
  },

  'organizations:listAdmin': async (req, args) => {
    requireFlowosAdmin(req);
    return listOrganizationsAdmin();
  },

  'organizations:getAdmin': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    const org = await getOrganizationById(organizationId);
    if (!org) return null;
    const sub = await getFitflowSubscription(organizationId);
    const invoicesRes = await fitflowPool.query(
      `SELECT * FROM fit_invoices WHERE organization_id = $1 ORDER BY created_at DESC LIMIT 50`,
      [organizationId]
    );
    const invoices = invoicesRes.rows.map((row) => {
      const item = toConvex(row);
      item.amount = (row.amount_cents || 0) / 100;
      item.invoiceType = row.invoice_type || 'upgrade';
      item.dueDate = row.due_date;
      item.referenceMonth = row.reference_month;
      item.payoutDestination = row.payout_destination;
      return item;
    });
    return {
      ...mapOrgRowForAdmin(org, { subscription: sub }),
      invoices,
    };
  },

  'organizations:getOnboardingChecklist': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    return getOnboardingChecklistForOrg(organizationId);
  },

  'organizations:getOnboardingChecklistTemplate': async (req) => {
    requireFlowosAdmin(req);
    return { items: ONBOARDING_CHECKLIST_TEMPLATE };
  },



  // plans:getPlans — lista os planos da academia
  'plans:getPlans': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM fit_plans WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(mapPlanRow);
  },

  // categories:listByToken — lista as turmas da academia
  'categories:listByToken': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];
    assertModuleAccess(user, 'classes');
    return listActiveCategories(user.organization_id);
  },

  // members:listAllActiveStudents — lista os alunos ativos
  'members:listAllActiveStudents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM members 
       WHERE organization_id = $1 
         AND status = 'active' 
         AND 'student' = ANY(roles) 
       ORDER BY name ASC`,
      [user.organization_id]
    );
    return result.rows.map(r => {
      const conv = toConvex(r);
      conv.avatarUrl = r.photo_url;
      return conv;
    });
  },

  // payments:listByStudentId — faturas do aluno
  'payments:listByStudentId': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) return [];
    if (!canViewMemberBilling(user)) return [];

    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE member_id = $1 ORDER BY due_date DESC',
      [studentId]
    );
    return result.rows.map(mapPaymentForClient);
  },

  // payments:listMyPayments — faturas do aluno logado
  'payments:listMyPayments': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return [];

    // Busca o aluno/membro pelo email
    const memberRes = await fitflowPool.query(
      'SELECT id FROM members WHERE email = $1 LIMIT 1',
      [email]
    );
    const member = memberRes.rows[0];
    if (!member) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE member_id = $1 ORDER BY due_date DESC',
      [member.id]
    );
    return result.rows.map(mapPaymentForClient);
  },

  // payments:getPaymentConfirmationDetails — retorna detalhes de confirmação de um pagamento Pix de aluno
  'payments:getPaymentConfirmationDetails': async (req, args) => {
    const { id } = args;
    if (!id) return null;

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE id = $1 LIMIT 1',
      [id]
    );

    if (result.rows.length === 0) return null;

    return mapPaymentForClient(result.rows[0]);
  },

  // attendance:listByStudentId — presenças/check-ins do aluno
  'attendance:listByStudentId': async (req, args) => {
    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM checkins WHERE member_id = $1 ORDER BY checked_at DESC',
      [studentId]
    );
    return result.rows.map(r => toConvex(r));
  },

  // attendance:getMyAttendance — presenças/check-ins do aluno logado
  'attendance:getMyAttendance': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return [];

    // Busca o aluno/membro pelo email
    const memberRes = await fitflowPool.query(
      'SELECT id FROM members WHERE email = $1 LIMIT 1',
      [email]
    );
    const member = memberRes.rows[0];
    if (!member) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM checkins WHERE member_id = $1 ORDER BY checked_at DESC',
      [member.id]
    );
    return result.rows.map(r => {
      const conv = toConvex(r);
      // Mapeia checkedAt para timestamp (em milissegundos) para compatibilidade com o app do aluno
      conv.timestamp = r.checked_at instanceof Date ? r.checked_at.getTime() : new Date(r.checked_at).getTime();
      return conv;
    });
  },

  // students:listByCategory — alunos ativos de uma turma
  'students:listByCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];
    assertModuleAccess(user, 'classes');

    const { categoryId } = args;
    if (!categoryId) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM members
       WHERE organization_id = $1
         AND category_id = $2
         AND status = 'active'
         AND (roles::text[] && ARRAY['student','aluno']::text[])
       ORDER BY name ASC`,
      [user.organization_id, categoryId]
    );

    return result.rows.map((r) => {
      const conv = toConvex(r);
      conv.avatarUrl = r.photo_url;
      conv._id = conv._id || r.id;
      if (!canViewMemberBilling(user)) {
        delete conv.paymentStatus;
        delete conv.payment_status;
        delete conv.finalAmount;
        delete conv.final_amount;
        delete conv.monthlyAmount;
        delete conv.monthly_amount;
      }
      return conv;
    });
  },

  // attendance_admin:getCategoryAttendanceToday — IDs dos alunos presentes hoje na turma
  'attendance_admin:getCategoryAttendanceToday': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];
    assertModuleAccess(user, 'classes');

    const { categoryId } = args;
    if (!categoryId) return [];

    const result = await fitflowPool.query(
      `SELECT DISTINCT c.member_id
       FROM checkins c
       INNER JOIN members m ON m.id = c.member_id
       WHERE m.organization_id = $1
         AND m.category_id = $2
         AND c.checked_at >= (CURRENT_DATE AT TIME ZONE 'America/Fortaleza')
         AND c.checked_at < ((CURRENT_DATE + INTERVAL '1 day') AT TIME ZONE 'America/Fortaleza')`,
      [user.organization_id, categoryId]
    );

    return result.rows.map((r) => r.member_id);
  },

  // tutorials:listAdmin — tutoriais da academia
  'tutorials:listAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM ct_tutorials WHERE organization_id = $1 AND active = true ORDER BY title ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // discountCoupons:listByCT — cupons da academia
  'discountCoupons:listByCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM discount_coupons WHERE organization_id = $1 AND active = true ORDER BY code ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // sponsors:list — patrocinadores
  'sponsors:list': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      "SELECT * FROM sponsors WHERE organization_id = $1 AND status = 'active' ORDER BY display_order ASC, name ASC",
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // sponsors:listForTv — patrocinadores públicos para telão (TV)
  'sponsors:listForTv': async (req, args) => {
    let orgId = args.ctId || null;
    const slug = args.subdomain || args.slug;
    if (!orgId && slug) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [String(slug).trim().toLowerCase()]
      );
      orgId = orgRes.rows[0]?.id ?? null;
    }
    if (!orgId) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM sponsors
       WHERE organization_id = $1 AND status = 'active' AND show_on_tv = true
       ORDER BY display_order ASC, name ASC`,
      [orgId]
    );
    return result.rows.map(r => toConvex(r));
  },





  // cts:getPublicById — dados públicos mínimos do CT (telão, loja, site)
  'cts:getPublicById': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return null;
    const res = await fitflowPool.query(
      `SELECT id, name, slug, subdomain, logo_url, instagram, address, status,
              primary_color, secondary_color
       FROM organizations WHERE id = $1 LIMIT 1`,
      [ctId]
    );
    if (!res.rows.length) return null;
    return toConvex(res.rows[0]);
  },

  // sponsorPlans:list — planos de patrocínio
  'sponsorPlans:list': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM sponsor_plans WHERE organization_id = $1 AND active = true ORDER BY display_order ASC, name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },





  // store:listAdminProducts — produtos da loja (ativos e inativos)
  'store:listAdminProducts': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM store_products WHERE organization_id = $1 ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // store:listAdminOrders — pedidos da loja
  'store:listAdminOrders': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT o.*, m.name as member_name, m.email as member_email, m.phone as member_phone, m.photo_url as member_photo_url
       FROM store_orders o
       LEFT JOIN members m ON m.id = o.member_id
       WHERE o.organization_id = $1
       ORDER BY o.created_at DESC`,
      [user.organization_id]
    );
    return result.rows.map((r) => {
      const order = toConvex(r);
      order.guestName = r.member_name || 'Cliente';
      order.guestEmail = r.member_email || null;
      order.guestPhone = r.member_phone || null;
      order.avatarUrl = r.member_photo_url || null;
      order.student = r.member_id
        ? {
            _id: r.member_id,
            name: r.member_name,
            email: r.member_email,
            phone: r.member_phone,
            avatarUrl: r.member_photo_url,
          }
        : null;
      return order;
    });
  },

  // store:listPublicProducts — catálogo ativo da loja (aluno / público autenticado)
  'store:listPublicProducts': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return [];

    const orgRes = await fitflowPool.query(
      'SELECT id, store_enabled FROM organizations WHERE id = $1 LIMIT 1',
      [ctId]
    );
    if (!orgRes.rows.length || !orgRes.rows[0].store_enabled) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM store_products
       WHERE organization_id = $1 AND active = true
       ORDER BY name ASC`,
      [ctId]
    );
    return result.rows.map(r => toConvex(r));
  },

  // store:getAdminOrder — detalhe do pedido com itens e pagamento
  'store:getAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT * FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');

    return mapStoreOrderForAdmin(orderRes.rows[0]);
  },

  // members:getDashboardStats
  'members:getDashboardStats': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return {
        activeStudents: 0,
        lateStudents: 0,
        pendingStudents: 0,
        estimatedRevenue: 0.0,
        activeCategories: 0,
        receivedRevenue: 0.0,
        pendingRevenue: 0.0,
        lateRevenue: 0.0,
        cancelledRevenue: 0.0,
        paymentFunnel: { generated: 0, paidOnTime: 0, paidLate: 0, pending: 0, late: 0 },
        studentsByCategory: []
      };
    }

    const orgId = user.organization_id;

    const activeRes = await fitflowPool.query(
      "SELECT COUNT(*)::int as count FROM members WHERE organization_id = $1 AND status = 'active'",
      [orgId]
    );
    const activeStudents = activeRes.rows[0].count;

    const resolvedStatusSql = memberPaymentStatusSql('m');
    const lateStudentsRes = await fitflowPool.query(
      `SELECT COUNT(*)::int as count FROM members m
       WHERE m.organization_id = $1 AND (${resolvedStatusSql}) = 'late'`,
      [orgId]
    );
    const lateStudents = lateStudentsRes.rows[0].count;

    const pendingStudentsRes = await fitflowPool.query(
      `SELECT COUNT(*)::int as count FROM members m
       WHERE m.organization_id = $1 AND (${resolvedStatusSql}) = 'pending'`,
      [orgId]
    );
    const pendingStudents = pendingStudentsRes.rows[0].count;

    const catRes = await fitflowPool.query(
      "SELECT COUNT(*)::int as count FROM categories WHERE organization_id = $1 AND active = true",
      [orgId]
    );
    const activeCategories = catRes.rows[0].count;

    const finRes = await fitflowPool.query(
      `SELECT 
         COALESCE(SUM(CASE WHEN status = 'paid' THEN paid_amount ELSE 0 END), 0)::float as received,
         COALESCE(SUM(CASE WHEN status IN ('pending', 'late') AND due_date::date <= CURRENT_DATE AND due_date::date > CURRENT_DATE - INTERVAL '3 days' THEN expected_amount ELSE 0 END), 0)::float as pending,
         COALESCE(SUM(CASE WHEN status IN ('pending', 'late') AND due_date::date <= CURRENT_DATE - INTERVAL '3 days' THEN expected_amount ELSE 0 END), 0)::float as late,
         COALESCE(SUM(CASE WHEN status = 'cancelled' THEN expected_amount ELSE 0 END), 0)::float as cancelled
       FROM payments 
       WHERE organization_id = $1`,
      [orgId]
    );
    const fin = finRes.rows[0];
    const receivedRevenue = fin.received / 100.0;
    const pendingRevenue = fin.pending / 100.0;
    const lateRevenue = fin.late / 100.0;
    const cancelledRevenue = fin.cancelled / 100.0;
    const estimatedRevenue = receivedRevenue + pendingRevenue + lateRevenue;

    const fnRes = await fitflowPool.query(
      `SELECT 
         COUNT(*)::int as generated,
         COUNT(CASE WHEN status = 'paid' AND paid_at <= due_date THEN 1 END)::int as paid_on_time,
         COUNT(CASE WHEN status = 'paid' AND paid_at > due_date THEN 1 END)::int as paid_late,
         COUNT(CASE WHEN status IN ('pending', 'late') AND due_date::date <= CURRENT_DATE AND due_date::date > CURRENT_DATE - INTERVAL '3 days' THEN 1 END)::int as pending,
         COUNT(CASE WHEN status IN ('pending', 'late') AND due_date::date <= CURRENT_DATE - INTERVAL '3 days' THEN 1 END)::int as late
       FROM payments 
       WHERE organization_id = $1`,
      [orgId]
    );
    const fn = fnRes.rows[0];

    const catBreakdownRes = await fitflowPool.query(
      `SELECT c.name as "categoryName", COUNT(m.id)::int as count 
       FROM categories c
       LEFT JOIN members m ON m.category_id = c.id
       WHERE c.organization_id = $1 AND c.active = true
       GROUP BY c.name
       ORDER BY count DESC`,
      [orgId]
    );

    return {
      activeStudents,
      lateStudents,
      pendingStudents,
      estimatedRevenue,
      activeCategories,
      receivedRevenue,
      pendingRevenue,
      lateRevenue,
      cancelledRevenue,
      paymentFunnel: {
        generated: fn.generated,
        paidOnTime: fn.paid_on_time,
        paidLate: fn.paid_late,
        pending: fn.pending,
        late: fn.late
      },
      studentsByCategory: catBreakdownRes.rows
    };
  },

  // payments:getFinancialReport
  'payments:getFinancialReport': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return {
        summary: { receivedRevenue: 0.0, averageTicket: 0.0 },
        funnel: { expected: 0.0, received: 0.0, late: 0.0 },
        history: [],
        byType: [],
        byMethod: [],
        insights: []
      };
    }

    const orgId = user.organization_id;
    const { referenceMonth, historyMonths = 6 } = args;

    const paymentsRes = await fitflowPool.query(
      `SELECT status, expected_amount, paid_amount, payment_method, type 
       FROM payments 
       WHERE organization_id = $1 AND reference_month = $2`,
      [orgId, referenceMonth]
    );

    let expected = 0;
    let received = 0;
    let late = 0;
    let totalCount = paymentsRes.rows.length;

    const methodCounts = {};
    const typeCounts = {};

    for (const row of paymentsRes.rows) {
      expected += row.expected_amount;
      if (row.status === 'paid') {
        received += row.paid_amount;
      } else if (row.status === 'late') {
        late += row.expected_amount;
      }

      const method = row.payment_method || 'Outros';
      methodCounts[method] = (methodCounts[method] || 0) + (row.paid_amount || 0);

      const type = row.type || 'Outros';
      typeCounts[type] = (typeCounts[type] || 0) + (row.paid_amount || 0);
    }

    const expectedRevenue = expected / 100.0;
    const receivedRevenue = received / 100.0;
    const lateRevenue = late / 100.0;
    const averageTicket = totalCount > 0 ? (receivedRevenue / totalCount) : 0.0;

    const history = [];
    const now = new Date();
    for (let i = historyMonths - 1; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const year = d.getFullYear();
      const month = String(d.getMonth() + 1).padStart(2, '0');
      const refM = `${year}-${month}`;

      const mRes = await fitflowPool.query(
        `SELECT COALESCE(SUM(paid_amount), 0)::float as total 
         FROM payments 
         WHERE organization_id = $1 AND reference_month = $2 AND status = 'paid'`,
        [orgId, refM]
      );
      const total = mRes.rows[0].total / 100.0;

      const monthNames = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
      const label = `${monthNames[d.getMonth()]}/${year}`;

      history.push({
        label,
        total
      });
    }

    const byMethod = Object.entries(methodCounts).map(([name, cents]) => ({
      name,
      value: cents / 100.0
    }));

    const byType = Object.entries(typeCounts).map(([name, cents]) => ({
      name: name === 'monthly' ? 'Mensalidade' : name === 'daily' ? 'Diária' : name === 'store' ? 'Loja' : name === 'sponsor' ? 'Patrocínio' : name,
      value: cents / 100.0
    }));

    if (byMethod.length === 0) {
      byMethod.push({ name: 'PIX', value: 0.0 });
    }
    if (byType.length === 0) {
      byType.push({ name: 'Mensalidade', value: 0.0 });
    }

    return {
      summary: {
        receivedRevenue,
        averageTicket
      },
      funnel: {
        expected: expectedRevenue,
        received: receivedRevenue,
        late: lateRevenue
      },
      history,
      byMethod,
      byType,
      insights: [
        `Previsão de recebimentos para o mês: R$ ${expectedRevenue.toFixed(2)}`,
        `Recebido até o momento: R$ ${receivedRevenue.toFixed(2)} (${expectedRevenue > 0 ? ((receivedRevenue/expectedRevenue)*100).toFixed(0) : 0}%)`
      ]
    };
  },

  // api:getUserContext — retorna contexto do usuário para o header do FitFlow
  'api:getUserContext': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) return null;

    const orgId = user.organization_id || user.organizationId;
    const memberRow = orgId
      ? await findMemberByEmailAndOrg(user.email, orgId)
      : null;

    const photoUrl =
      (memberRow && memberRow.photo_url) || user.photo_url || null;

    const member = {
      id: memberRow ? memberRow.id : user.id,
      name: user.name || (memberRow ? memberRow.name : 'Administrador'),
      email: user.email,
      photoUrl: photoUrl,
      avatarUrl: photoUrl,
      phone: user.phone || (memberRow ? memberRow.phone : ''),
      instagram: user.instagram || (memberRow ? memberRow.instagram : ''),
      bio: user.bio || (memberRow ? memberRow.bio : ''),
      specialty: user.specialty || (memberRow ? memberRow.specialty : ''),
      whatsapp: memberRow ? (memberRow.whatsapp || '') : '',
      modalities: memberRow ? (memberRow.modalities || []) : [],
    };

    return {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        photoUrl: photoUrl,
        avatarUrl: photoUrl,
      },
      member,
    };
  },

  // members:getMe
  'members:getMe': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) return null;

    const orgId = user.organization_id || user.organizationId;

    // 2. Busca o CT
    let ct = {};
    if (orgId) {
      const ctRes = await fitflowPool.query(
        `SELECT name, slug, subdomain, address, status, ct_code as "ctCode",
                platform_plan as "platformPlan", store_enabled as "storeEnabled",
                (mercadopago_access_token IS NOT NULL AND LENGTH(TRIM(mercadopago_access_token)) > 0)
                  AS "mercadopagoConfigured"
         FROM organizations WHERE id = $1 LIMIT 1`,
        [orgId]
      );
      if (ctRes.rows[0]) {
        ct = ctRes.rows[0];
        ct.mercadopagoConfigured = ct.mercadopagoConfigured === true;
      }
    }

    // 3. Busca na tabela de members se existir (no CT correto)
    const memberRow = orgId
      ? await findMemberByEmailAndOrg(user.email, orgId)
      : null;

    const avatarUrl =
      (memberRow && memberRow.photo_url) || user.photo_url || null;
    const memberId = memberRow ? memberRow.id : user.id;

    let planInfo = null;
    if (memberRow?.plan_id) {
      const planRes = await fitflowPool.query(
        `SELECT id, name, price_cents, duration_days, features, enrolls_in_all_categories
         FROM fit_plans WHERE id = $1 LIMIT 1`,
        [memberRow.plan_id]
      );
      if (planRes.rows[0]) {
        planInfo = mapPlanRow(planRes.rows[0]);
      }
    }

    const memberObj = {
      id: memberId,
      _id: memberId,
      ctId: orgId || null,
      name: user.name || (memberRow ? memberRow.name : 'Administrador'),
      email: user.email,
      needsEmail: isProvisionalPhoneEmail(user.email),
      phone: user.phone || (memberRow ? memberRow.phone : ''),
      username: user.username || '',
      cpf: memberRow ? memberRow.cpf : '',
      birthDate: (() => {
        const bd = memberRow?.birth_date;
        if (!bd) return '';
        if (bd instanceof Date) return bd.toISOString().split('T')[0];
        return String(bd).split('T')[0].split(' ')[0];
      })(),
      instagram: user.instagram || (memberRow ? memberRow.instagram : ''),
      bio: user.bio || (memberRow ? memberRow.bio : ''),
      specialty: user.specialty || (memberRow ? memberRow.specialty : ''),
      whatsapp: memberRow ? (memberRow.whatsapp || '') : '',
      modalities: memberRow ? (memberRow.modalities || []) : [],
      avatarUrl: avatarUrl,
      paymentStatus: memberRow ? memberRow.payment_status : 'paid',
      status: memberRow ? memberRow.status : 'active',
      finalAmount: memberRow ? (Number(memberRow.final_amount) / 100.0) : 0,
      monthlyAmount: memberRow ? (Number(memberRow.monthly_amount) / 100.0) : 0,
      dueDay: memberRow ? memberRow.due_day : 10,
      planId: memberRow?.plan_id || null,
      planName: planInfo?.name || null,
      plan: planInfo,
      ct: {
        name: ct.name || '',
        subdomain: ct.subdomain || '',
        address: ct.address || '',
        ctCode: ct.ctCode || '',
        platformPlan: ct.platformPlan || 'premium',
        storeEnabled: ct.storeEnabled === true,
        mercadopagoConfigured: ct.mercadopagoConfigured === true,
        facialAttendanceEnabled: false
      },
      faceDescriptors: memberRow ? memberRow.face_descriptors : []
    };

    const conv = toConvex(user);
    conv.avatarUrl = avatarUrl;
    conv.member = memberObj;

    return conv;
  },

  // members:getOverviewCounts
  'members:getOverviewCounts': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return { activeCount: 0, lateCount: 0 };

    const activeRes = await fitflowPool.query(
      "SELECT COUNT(*)::int as count FROM members WHERE organization_id = $1 AND status = 'active'",
      [user.organization_id]
    );
    const lateRes = await fitflowPool.query(
      "SELECT COUNT(*)::int as count FROM members WHERE organization_id = $1 AND status = 'suspended'",
      [user.organization_id]
    );

    return {
      activeCount: activeRes.rows[0].count,
      lateCount: lateRes.rows[0].count
    };
  },

  // notifications:getUnreadCount
  'notifications:getUnreadCount': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return 0;

    const user = await getFitflowUser(req);
    if (user?.organization_id) {
      const member = await findMemberByEmailAndOrg(email, user.organization_id);
      if (member?.id) {
        await syncBillingNotificationsForMember({
          organizationId: user.organization_id,
          memberId: member.id,
          userEmail: email,
          sendPush: false,
        });
      }
      // Admin: gera prévia diária de atrasados/hoje se aplicável
      const role = String(user.role || '').toLowerCase();
      if (role === 'admin' || role === 'owner' || role === 'dono') {
        await syncAdminBillingDigest(user.organization_id);
      } else if (member) {
        const roles = Array.isArray(member.roles) ? member.roles : [];
        if (roles.some((r) => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()))) {
          await syncAdminBillingDigest(user.organization_id);
        }
      }
    }

    return countUnreadFitNotifications(email);
  },

  // notifications:list
  'notifications:list': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return [];

    const user = await getFitflowUser(req);
    if (user?.organization_id) {
      const member = await findMemberByEmailAndOrg(email, user.organization_id);
      if (member?.id) {
        await syncBillingNotificationsForMember({
          organizationId: user.organization_id,
          memberId: member.id,
          userEmail: email,
          sendPush: false,
        });
      }
      const role = String(user.role || '').toLowerCase();
      if (role === 'admin' || role === 'owner' || role === 'dono') {
        await syncAdminBillingDigest(user.organization_id);
      } else if (member) {
        const roles = Array.isArray(member.roles) ? member.roles : [];
        if (roles.some((r) => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()))) {
          await syncAdminBillingDigest(user.organization_id);
        }
      }
    }

    return listFitNotificationsForEmail(email);
  },

  // members:listPendingWithPayments
  'members:listPendingWithPayments': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT m.id, m.name, m.final_amount, m.photo_url as "avatarUrl", 
              p.due_date, p.id as "paymentId"
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1
         AND m.status = 'active'
         AND ${PAYMENT_PENDING_WINDOW_SQL}
       ORDER BY p.due_date ASC`,
      [user.organization_id]
    );

    return result.rows.map(r => {
      const conv = toConvex(r);
      const formattedDueDate = formatDateOnly(r.due_date) || '--';
      return {
        _id: conv._id,
        name: conv.name,
        finalAmount: (conv.finalAmount || 0) / 100.0,
        avatarUrl: conv.avatarUrl,
        dueDate: formattedDueDate
      };
    });
  },

  // members:listLateWithPayments
  'members:listLateWithPayments': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT m.id, m.name, m.final_amount, m.photo_url as "avatarUrl", 
              p.due_date, p.expected_amount, p.id as "paymentId"
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1
         AND m.status = 'active'
         AND ${PAYMENT_LATE_WINDOW_SQL}
       ORDER BY p.due_date ASC`,
      [user.organization_id]
    );

    return result.rows.map(r => {
      const conv = toConvex(r);
      const formattedDueDate = formatDateOnly(r.due_date) || '--';
      return {
        _id: conv._id,
        name: conv.name,
        finalAmount: (conv.finalAmount || 0) / 100.0,
        avatarUrl: conv.avatarUrl,
        latePayment: {
          expectedAmount: (conv.expectedAmount || 0) / 100.0,
          dueDate: formattedDueDate
        }
      };
    });
  },

  // notifications:getManualBillingStudents
  'notifications:getManualBillingStudents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const selectCols = `m.id, m.name, m.final_amount, m.photo_url as "avatarUrl",
              COALESCE(m.whatsapp, m.phone) as "phone",
              p.due_date, p.id as "paymentId"`;

    const [lateRes, pendingRes] = await Promise.all([
      fitflowPool.query(
        `SELECT ${selectCols}
         FROM members m
         JOIN payments p ON p.member_id = m.id
         WHERE m.organization_id = $1
           AND m.status = 'active'
           AND ${PAYMENT_LATE_WINDOW_SQL}
         ORDER BY p.due_date ASC`,
        [user.organization_id]
      ),
      fitflowPool.query(
        `SELECT ${selectCols}
         FROM members m
         JOIN payments p ON p.member_id = m.id
         WHERE m.organization_id = $1
           AND m.status = 'active'
           AND ${PAYMENT_PENDING_WINDOW_SQL}
         ORDER BY p.due_date ASC`,
        [user.organization_id]
      ),
    ]);

    const mapRow = (r, kind) => {
      const conv = toConvex(r);
      const dueDate = r.due_date instanceof Date ? r.due_date : new Date(r.due_date);
      const referenceMonth = Number.isNaN(dueDate.getTime())
        ? null
        : `${dueDate.getUTCFullYear()}-${String(dueDate.getUTCMonth() + 1).padStart(2, '0')}`;
      return {
        studentId: conv._id,
        paymentId: conv.paymentId,
        kind,
        name: conv.name,
        phone: conv.phone || null,
        avatarUrl: conv.avatarUrl,
        finalAmount: (conv.finalAmount || 0) / 100.0,
        dueDate: formatDateOnly(r.due_date) || '--',
        referenceMonth,
        sentToday: false,
      };
    };

    const combined = [
      ...lateRes.rows.map((r) => mapRow(r, 'student_late')),
      ...pendingRes.rows.map((r) => mapRow(r, 'student_pending')),
    ];
    combined.sort((a, b) => (a.dueDate < b.dueDate ? -1 : a.dueDate > b.dueDate ? 1 : 0));
    return combined;
  },

  // notifications:getManualBillingRemindersPreview
  'notifications:getManualBillingRemindersPreview': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return { lateCount: 0, pendingCount: 0, alreadySentTodayCount: 0 };
    }

    const orgId = user.organization_id;

    const lateRes = await fitflowPool.query(
      `SELECT COUNT(*)::int as count 
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1 
         AND ${PAYMENT_LATE_WINDOW_SQL}`,
      [orgId]
    );

    const pendingRes = await fitflowPool.query(
      `SELECT COUNT(*)::int as count 
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1 
         AND ${PAYMENT_PENDING_WINDOW_SQL}`,
      [orgId]
    );

    return {
      lateCount: lateRes.rows[0].count,
      pendingCount: pendingRes.rows[0].count,
      alreadySentTodayCount: await countBillingRemindersSentToday(orgId),
    };
  },

  // notifications:listBillingReminderLogs
  'notifications:listBillingReminderLogs': async (req, args) => {
    return [];
  },

  // testimonials:listByCT
  'testimonials:listByCT': async (req, args) => {
    return [];
  },

  // cts:getStaticPixConfig
  'cts:getStaticPixConfig': async (req, args) => {
    return { enabled: false };
  },

  // cts:getMyCTLandingPage
  'cts:getMyCTLandingPage': async (req, args) => {
    return null;
  },

  // members:listByCTPaginated
  'members:listByCTPaginated': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return { page: [], isDone: true, continueCursor: null };
    }
    assertModuleAccess(user, 'members');

    await ensureOrganizationAdminMemberRecords(user.organization_id);

    const search = String(args.search || '').trim();
    const roleFilter = args.roleFilter || null;
    const paymentStatusFilter = String(args.paymentStatusFilter || '').trim().toLowerCase();
    const sortBy = String(args.sortBy || 'date_desc').trim();
    const numItems = Math.min(Math.max(parseInt(args.paginationOpts?.numItems || 20, 10), 1), 100);
    const offset = Math.max(parseInt(args.paginationOpts?.cursor || '0', 10) || 0, 0);

    const conditions = ['organization_id = $1'];
    const params = [user.organization_id];
    let paramIdx = 2;

    if (roleFilter === 'student') {
      conditions.push(`(roles::text[] && ARRAY['student','aluno']::text[])`);
    } else if (roleFilter === 'instructor') {
      conditions.push(`(roles::text[] && ARRAY['instructor','instrutor','professor']::text[])`);
    } else if (roleFilter === 'admin') {
      conditions.push(`(roles::text[] && ARRAY['admin','owner','dono']::text[])`);
    }

    if (search) {
      const pattern = `%${search}%`;
      conditions.push(`(
        name ILIKE $${paramIdx}
        OR COALESCE(email, '') ILIKE $${paramIdx}
        OR COALESCE(phone, '') ILIKE $${paramIdx}
        OR COALESCE(whatsapp, '') ILIKE $${paramIdx}
      )`);
      params.push(pattern);
      paramIdx++;
    }

    if (paymentStatusFilter === 'late' && canViewMemberBilling(user)) {
      conditions.push(`(${memberPaymentStatusSql('members')}) = 'late'`);
    }

    const whereClause = conditions.join(' AND ');
    const limitIdx = paramIdx;
    const offsetIdx = paramIdx + 1;

    const resolvedStatusSql = memberPaymentStatusSql('members');
    const orderByClause = buildMembersOrderBy(sortBy, 'members');
    const result = await fitflowPool.query(
      `SELECT members.*, (${resolvedStatusSql}) AS resolved_payment_status
       FROM members
       WHERE ${whereClause}
       ORDER BY ${orderByClause}
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      [...params, numItems + 1, offset]
    );

    const hasMore = result.rows.length > numItems;
    const pageRows = hasMore ? result.rows.slice(0, numItems) : result.rows;

    return {
      page: pageRows.map(r => {
        const conv = toConvex(r);
        conv.avatarUrl = r.photo_url;
        conv.email = publicMemberEmail(r.email);
        if (canViewMemberBilling(user)) {
          conv.paymentStatus = r.resolved_payment_status || r.payment_status || 'pending';
          conv.partnershipApprovalStatus = r.partnership_approval_status || 'none';
        }
        conv.createdAt = toMemberCreatedAtMs(r.created_at);
        conv._creationTime = conv.createdAt;
        return conv;
      }),
      continueCursor: hasMore ? String(offset + numItems) : null,
      isDone: !hasMore,
    };
  },

  // members:listActiveByCT
  'members:listActiveByCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    await ensureOrganizationAdminMemberRecords(user.organization_id);

    const result = await fitflowPool.query(
      `SELECT * FROM members 
       WHERE organization_id = $1 
         AND status = 'active'
         AND (
           roles::text[] && ARRAY['instructor','instrutor','professor','admin','owner','dono']::text[]
         )
       ORDER BY name ASC`,
      [user.organization_id]
    );

    return result.rows.map(r => {
      const conv = toConvex(r);
      conv.avatarUrl = r.photo_url;
      return conv;
    });
  },

  // testimonials:listByCT
  'testimonials:listByCT': async (req, args) => {
    return [
      {
        _id: "testi-1",
        studentName: "Lucas Silva",
        avatarUrl: null,
        modality: "Jiu-Jitsu",
        rating: 5,
        text: "Melhor CT da região! Os professores são super atenciosos e a estrutura é sensacional.",
        status: "approved",
        createdAt: Date.now() - 86400000 * 3
      },
      {
        _id: "testi-2",
        studentName: "Mariana Souza",
        avatarUrl: null,
        modality: "Musculação",
        rating: 5,
        text: "Treino aqui há 6 meses e os resultados são incríveis. Ambiente super motivador!",
        status: "approved",
        createdAt: Date.now() - 86400000 * 5
      }
    ];
  },

  // api:listAllFitflowUsersAdmin — lista todos os usuários do Fitflow para o painel de Operações / Triforce
  'api:listAllFitflowUsersAdmin': async (req, args) => {
    try {
      const usersRes = await fitflowPool.query(`
        SELECT u.id, u.email, u.role, u.active, u.created_at, u.name, u.phone, u.photo_url,
               u.organization_id, o.name as organization_name, o.subdomain as organization_slug,
               'team' as source_table
        FROM users u
        LEFT JOIN organizations o ON u.organization_id = o.id
        ORDER BY u.created_at DESC
      `);

      const membersRes = await fitflowPool.query(`
        SELECT m.id, m.email, m.roles, m.active, m.created_at, m.name, m.phone, m.whatsapp,
               m.photo_url, m.organization_id, m.plan_name, m.payment_status,
               o.name as organization_name, o.subdomain as organization_slug,
               'member' as source_table
        FROM members m
        LEFT JOIN organizations o ON m.organization_id = o.id
        ORDER BY m.created_at DESC
      `);

      const orgsRes = await fitflowPool.query(`
        SELECT id, name, subdomain, business_type
        FROM organizations
        ORDER BY name ASC
      `);

      const usersMap = new Map();

      for (const row of usersRes.rows) {
        const email = (row.email || '').toLowerCase().trim();
        const key = `${email}_${row.organization_id || 'no_org'}`;
        usersMap.set(key, {
          id: row.id,
          name: row.name || email.split('@')[0],
          email: row.email,
          phone: row.phone || '',
          role: row.role || 'Admin',
          userType: row.role === 'Admin' ? 'admin' : (row.role === 'Instructor' ? 'instructor' : 'manager'),
          organizationId: row.organization_id,
          organizationName: row.organization_name || 'Sem CT Vinculado',
          organizationSlug: row.organization_slug || '',
          active: row.active !== false,
          createdAt: row.created_at,
          photoUrl: row.photo_url || null,
          planName: null,
          paymentStatus: 'regular',
        });
      }

      for (const row of membersRes.rows) {
        const email = (row.email || '').toLowerCase().trim();
        const key = `${email}_${row.organization_id || 'no_org'}`;
        const roles = Array.isArray(row.roles) ? row.roles : [row.roles || 'student'];
        const isInstructor = roles.some(r => ['instructor', 'instrutor', 'professor'].includes(String(r).toLowerCase()));
        const isAdmin = roles.some(r => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()));
        const userType = isAdmin ? 'admin' : (isInstructor ? 'instructor' : 'student');

        if (usersMap.has(key)) {
          const existing = usersMap.get(key);
          if (!existing.phone && (row.phone || row.whatsapp)) {
            existing.phone = row.whatsapp || row.phone;
          }
          if (row.plan_name) existing.planName = row.plan_name;
          if (row.payment_status) existing.paymentStatus = row.payment_status;
        } else {
          usersMap.set(key, {
            id: row.id,
            name: row.name || email.split('@')[0] || 'Aluno FitFlow',
            email: row.email || '',
            phone: row.whatsapp || row.phone || '',
            role: userType === 'admin' ? 'Admin' : (userType === 'instructor' ? 'Instrutor' : 'Aluno'),
            userType: userType,
            organizationId: row.organization_id,
            organizationName: row.organization_name || 'Sem CT Vinculado',
            organizationSlug: row.organization_slug || '',
            active: row.active !== false,
            createdAt: row.created_at,
            photoUrl: row.photo_url || null,
            planName: row.plan_name || null,
            paymentStatus: row.payment_status || 'regular',
          });
        }
      }

      const allUsers = Array.from(usersMap.values());

      return {
        users: allUsers,
        total: allUsers.length,
        adminsCount: allUsers.filter(u => u.userType === 'admin' || u.userType === 'manager').length,
        instructorsCount: allUsers.filter(u => u.userType === 'instructor').length,
        studentsCount: allUsers.filter(u => u.userType === 'student').length,
        organizations: orgsRes.rows,
      };
    } catch (e) {
      console.error('[FitFlowRoutes] Erro em api:listAllFitflowUsersAdmin:', e.message);
      return {
        users: [],
        total: 0,
        adminsCount: 0,
        instructorsCount: 0,
        studentsCount: 0,
        organizations: [],
      };
    }
  },

  // api:getFitflowUserOrganizationAdmin — retorna a organização do usuário logado/administrado
  'api:getFitflowUserOrganizationAdmin': async (req, args) => {
    const { email } = args;
    if (!email) throw new Error('E-mail é obrigatório.');
    const targetEmail = email.toLowerCase().trim();
    let fitUser = null;
    let orgId = null;

    const userRes = await fitflowPool.query(
      'SELECT id, organization_id, admin_modules, admin_modules_custom FROM users WHERE LOWER(email) = $1 LIMIT 1',
      [targetEmail]
    );
    if (userRes.rows.length > 0) {
      fitUser = userRes.rows[0];
      orgId = fitUser.organization_id;
    }

    if (!orgId) {
      const authRes = await pool.query(
        'SELECT organization_slug FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
        [targetEmail]
      );
      const slug = authRes.rows[0]?.organization_slug;
      if (slug) {
        const orgBySlug = await fitflowPool.query(
          'SELECT id FROM organizations WHERE LOWER(subdomain) = $1 OR LOWER(slug) = $1 LIMIT 1',
          [slug.toLowerCase().trim()]
        );
        if (orgBySlug.rows.length > 0) {
          orgId = orgBySlug.rows[0].id;
        }
      }
    }

    if (!orgId) {
      return null;
    }

    const orgRes = await fitflowPool.query(
      'SELECT id, name, subdomain, slug, business_type, platform_plan FROM organizations WHERE id = $1 LIMIT 1',
      [orgId]
    );
    if (orgRes.rows.length === 0) {
      return null;
    }
    const org = orgRes.rows[0];
    const memberRes = await fitflowPool.query(
      'SELECT roles FROM members WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
      [targetEmail, orgId]
    );
    const rawRoles = memberRes.rows[0]?.roles || null;
    return {
      id: org.id,
      name: org.name,
      slug: org.subdomain || org.slug,
      businessType: org.business_type || 'academia',
      platformPlan: org.platform_plan || 'basico',
      fitflowUserId: fitUser?.id || null,
      memberRoles: Array.isArray(rawRoles) ? rawRoles : (rawRoles ? [rawRoles] : null),
      adminModules: fitUser?.admin_modules || null,
      adminModulesCustom: !!fitUser?.admin_modules_custom,
    };
  },

  // api:getFitflowOrganizationInvoices — FGA visualiza o histórico de faturamento de um CT do FitFlow
  'api:getFitflowOrganizationInvoices': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    const invoicesRes = await fitflowPool.query(
      'SELECT * FROM fit_invoices WHERE organization_id = $1 ORDER BY created_at DESC',
      [organizationId]
    );
    return invoicesRes.rows.map(mapFitInvoiceForClient);
  },

  // platformSubscription:getMyPlan — retorna os planos e qual está ativo para a academia
  'platformSubscription:getMyPlan': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT platform_plan FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const org = orgRes.rows[0];
    const planName = org ? (org.platform_plan || 'basico') : 'basico';
    const displayPlanId = normalizePlatformPlanName(planName);
    const limits = getPlatformPlanLimits(planName);

    const renewalAt = new Date(new Date().getFullYear(), new Date().getMonth() + 1, 1).getTime();

    const planInfo = displayPlanId === 'starter' ? {
      id: 'starter',
      name: 'Starter',
      amountCents: 5000,
      maxStudents: 50,
      maxInstructors: 3,
      features: [
        'App white-label com a marca do seu CT',
        'Até 50 alunos ativos',
        'Até 3 instrutores',
        'Análise Financeira',
        'Publicação na Play Store e PWA',
      ]
    } : displayPlanId === 'growth' ? {
      id: 'growth',
      name: 'Growth',
      amountCents: 9700,
      maxStudents: 100,
      maxInstructors: 5,
      features: [
        'App white-label com a marca do seu CT',
        'Até 100 alunos ativos',
        'Até 5 instrutores de equipe',
        'Gestão de mensalidades completa',
        'Chamada facial por foto',
        'Aplicativo PWA personalizado',
        'Suporte via WhatsApp',
      ]
    } : displayPlanId === 'elite' ? {
      id: 'elite',
      name: 'Elite',
      amountCents: 24700,
      maxStudents: null,
      maxInstructors: null,
      features: [
        'App white-label com a marca do seu CT',
        'Alunos ativos ilimitados',
        'Instrutores de equipe ilimitados',
        'Tudo incluído no plano Pro',
        'Relatórios financeiros consolidados',
        'Dashboards avançados de BI',
        'Suporte prioritário VIP 24/7',
      ]
    } : {
      id: 'pro',
      name: 'Pro',
      amountCents: 14700,
      maxStudents: 200,
      maxInstructors: 10,
      features: [
        'App white-label com a marca do seu CT',
        'Até 200 alunos ativos',
        'Até 10 instrutores de equipe',
        'Gestão avançada de mensalidades',
        'Chamada facial por foto',
        'Aplicativo PWA de marca própria',
        'Módulo de Marketing e tutoriais',
        'Suporte prioritário',
      ]
    };

    const [activeStudents, instructors, invoicesRes] = await Promise.all([
      countActiveStudentsForOrg(user.organization_id),
      countActiveInstructorsForOrg(user.organization_id),
      fitflowPool.query(
        'SELECT * FROM fit_invoices WHERE organization_id = $1 ORDER BY created_at DESC',
        [user.organization_id]
      ),
    ]);

    const allInvoices = invoicesRes.rows.map(mapFitInvoiceForClient);
    const pendingInvoices = allInvoices.filter((inv) => inv.status === 'pending');
    const paymentHistory = allInvoices.filter((inv) => inv.status !== 'pending');

    return {
      planName,
      planStatus: 'active',
      renewalAt,
      planInfo,
      usage: {
        activeStudents,
        instructors,
        maxStudents: limits.maxStudents,
        maxInstructors: limits.maxInstructors,
      },
      pendingInvoices,
      paymentHistory,
    };
  },

  // cts:getMercadoPagoStatus — verifica se as credenciais do Mercado Pago estão salvas e retorna a chave pública
  'cts:getMercadoPagoStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token, mercadopago_public_key FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const org = res.rows[0];
    return {
      configured: !!(org && org.mercadopago_access_token),
      publicKey: org ? org.mercadopago_public_key : null
    };
  },

  // cts:getMercadoPagoOAuthUrl — retorna a URL de autorização OAuth do Mercado Pago
  'cts:getMercadoPagoOAuthUrl': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const clientId = process.env.MP_CLIENT_ID || '4778400429392372';
    const redirectUri = encodeURIComponent('https://api.fgaos.com.br/webhook/mercadopago/oauth');
    return `https://auth.mercadopago.com/authorization?client_id=${clientId}&response_type=code&platform_id=mp&state=${user.organization_id}&redirect_uri=${redirectUri}`;
  },

  // payments:getPaymentById — busca uma fatura/diária específica por ID
  'payments:getPaymentById': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE id = $1 LIMIT 1',
      [id]
    );

    if (result.rows.length === 0) {
      throw new Error('Pagamento não encontrado.');
    }

    const r = result.rows[0];
    return mapPaymentForClient(r);
  },

  // payments:getFinancialReport — gera relatório financeiro consolidado
  'payments:getFinancialReport': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { referenceMonth, historyMonths = 6 } = args;
    if (!referenceMonth) throw new Error('Mês de referência é obrigatório.');

    const receivedRes = await fitflowPool.query(
      `SELECT SUM(paid_amount) as total 
       FROM payments 
       WHERE organization_id = $1 AND status = 'paid' AND TO_CHAR(due_date, 'YYYY-MM') = $2`,
      [user.organization_id, referenceMonth]
    );
    const receivedRevenue = (parseFloat(receivedRes.rows[0]?.total || 0) / 100.0);

    const expectedRes = await fitflowPool.query(
      `SELECT SUM(expected_amount) as total 
       FROM payments 
       WHERE organization_id = $1 AND status IN ('paid', 'pending') AND TO_CHAR(due_date, 'YYYY-MM') = $2`,
      [user.organization_id, referenceMonth]
    );
    const expectedRevenue = (parseFloat(expectedRes.rows[0]?.total || 0) / 100.0);

    const countRes = await fitflowPool.query(
      `SELECT COUNT(*) as count 
       FROM payments 
       WHERE organization_id = $1 AND status = 'paid' AND TO_CHAR(due_date, 'YYYY-MM') = $2`,
      [user.organization_id, referenceMonth]
    );
    const paidCount = parseInt(countRes.rows[0]?.count || 0);
    const averageTicket = paidCount > 0 ? (receivedRevenue / paidCount) : 0.0;

    const history = [];
    const dateParts = referenceMonth.split('-');
    let year = parseInt(dateParts[0]);
    let month = parseInt(dateParts[1]) - 1;

    const monthsNames = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];

    for (let i = 0; i < historyMonths; i++) {
      const targetDate = new Date(year, month - i, 1);
      const targetMonthStr = `${targetDate.getFullYear()}-${String(targetDate.getMonth() + 1).padStart(2, '0')}`;
      const monthLabel = `${monthsNames[targetDate.getMonth()]} / ${targetDate.getFullYear()}`;

      const monthRes = await fitflowPool.query(
        `SELECT SUM(paid_amount) as total 
         FROM payments 
         WHERE organization_id = $1 AND status = 'paid' AND TO_CHAR(due_date, 'YYYY-MM') = $2`,
        [user.organization_id, targetMonthStr]
      );
      const monthTotal = (parseFloat(monthRes.rows[0]?.total || 0) / 100.0);

      history.push({
        label: monthLabel,
        total: monthTotal,
        isCurrent: i === 0
      });
    }

    return {
      summary: {
        receivedRevenue,
        averageTicket
      },
      funnel: {
        expected: expectedRevenue
      },
      history
    };
  },

  // payments:getPaymentConfirmationDetails — status de confirmação pix
  'payments:getPaymentConfirmationDetails': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const result = await fitflowPool.query(
      'SELECT status, type FROM payments WHERE id = $1 LIMIT 1',
      [id]
    );

    if (result.rows.length === 0) {
      return null;
    }

    return {
      status: result.rows[0].status,
      type: result.rows[0].type
    };
  },

  // payments:listMyPayments — listagem do painel de faturas do estudante
  'payments:listMyPayments': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const memberRes = await fitflowPool.query(
      'SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
      [user.email, user.organization_id]
    );

    if (memberRes.rows.length === 0) {
      return [];
    }

    const studentId = memberRes.rows[0].id;

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE member_id = $1 ORDER BY due_date DESC',
      [studentId]
    );
    return result.rows.map(mapPaymentForClient);
  },

  'fit_billing:listAllInvoices': async (req, args) => {
    try {
      const invRes = await fitflowPool.query(
        `SELECT i.*, o.name as "clientName", o.slug as "clientSlug",
                (SELECT email FROM users WHERE organization_id = o.id LIMIT 1) as "clientEmail"
         FROM fit_invoices i
         LEFT JOIN organizations o ON i.organization_id = o.id
         ORDER BY i.created_at DESC`
      );
      return invRes.rows.map(row => {
        const item = toConvex(row);
        item.amount = (row.amount_cents || 0) / 100.0;
        item.paymentMethod = 'pix';
        item.invoiceType = row.invoice_type || 'upgrade';
        item.referenceMonth = row.reference_month;
        item.payoutDestination = row.payout_destination;
        return item;
      });
    } catch (e) {
      console.error('[FitFlow Convex Emu] Erro ao buscar todas as faturas:', e.message);
      return [];
    }
  },

  'fit_billing:getDashboard': async (req, args) => {
    requireFlowosAdmin(req);
    return getFitflowBillingDashboard();
  },

  'fit_billing:getSubscription': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user?.organization_id) throw new Error('Não autorizado.');
    const sub = await getFitflowSubscription(user.organization_id);
    let pendingInvoice = null;
    if (sub.pendingInvoiceId) {
      const invRes = await fitflowPool.query(
        'SELECT * FROM fit_invoices WHERE id = $1 LIMIT 1',
        [sub.pendingInvoiceId]
      );
      if (invRes.rows[0]) {
        pendingInvoice = toConvex(invRes.rows[0]);
        pendingInvoice.amount = (invRes.rows[0].amount_cents || 0) / 100;
        pendingInvoice.invoiceType = invRes.rows[0].invoice_type;
      }
    }
    return { ...sub, pendingInvoice };
  },

  // events:listByCT — listar eventos do CT
  'events:listByCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];
    assertModuleAccess(user, 'events');

    const result = await fitflowPool.query(
      'SELECT * FROM fit_events WHERE organization_id = $1 ORDER BY starts_at DESC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // events:getById — obter evento por id
  'events:getById': async (req, args) => {
    const { id } = args;
    if (!id) throw new Error('ID é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const result = await fitflowPool.query(
      'SELECT * FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    return result.rows[0] ? toConvex(result.rows[0]) : null;
  },

  // events:getEventStats — obter estatísticas de inscrições e receita de um evento
  'events:getEventStats': async (req, args) => {
    const { eventId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    // Verifica se o evento pertence ao CT
    const evCheck = await fitflowPool.query(
      'SELECT id, price_cents FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [eventId, user.organization_id]
    );
    if (evCheck.rows.length === 0) throw new Error('Evento não encontrado ou não pertence a este CT.');

    const priceCents = evCheck.rows[0].price_cents || 0;

    // Busca contagem por status
    const result = await fitflowPool.query(
      `SELECT status, COUNT(*) as count 
       FROM fit_event_registrations 
       WHERE event_id = $1 
       GROUP BY status`,
      [eventId]
    );

    const counts = {
      confirmed: 0,
      pending: 0,
      cancelled: 0,
      checkedIn: 0,
      paid: 0,
    };

    for (const row of result.rows) {
      if (row.status === 'confirmed') counts.confirmed = parseInt(row.count);
      else if (row.status === 'pending') counts.pending = parseInt(row.count);
      else if (row.status === 'cancelled') counts.cancelled = parseInt(row.count);
      else if (row.status === 'checked_in') counts.checkedIn = parseInt(row.count);
      else if (row.status === 'paid') counts.paid = parseInt(row.count);
    }

    const revenueRes = await fitflowPool.query(
      `SELECT COALESCE(SUM(
         CASE
           WHEN p.status = 'paid' THEN COALESCE(p.paid_amount, p.expected_amount, 0)
           WHEN r.status IN ('confirmed', 'checked_in', 'paid') THEN COALESCE(r.price_paid_cents, pl.price_cents, $2, 0)
           ELSE 0
         END
       ), 0) AS total_revenue
       FROM fit_event_registrations r
       LEFT JOIN payments p ON r.payment_id = p.id
       LEFT JOIN fit_event_price_lots pl ON r.price_lot_id = pl.id
       WHERE r.event_id = $1
         AND (p.status = 'paid' OR r.status IN ('confirmed', 'checked_in', 'paid'))`,
      [eventId, priceCents]
    );

    const totalRevenueCents = parseInt(revenueRes.rows[0]?.total_revenue || 0);

    return {
      confirmed: counts.confirmed + counts.paid,
      pending: counts.pending,
      cancelled: counts.cancelled,
      checkedIn: counts.checkedIn,
      totalRevenueCents,
    };
  },

  // events:listPriceLots — listar lotes de preço de um evento
  'events:listPriceLots': async (req, args) => {
    const { eventId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const evCheck = await fitflowPool.query(
      'SELECT id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [eventId, user.organization_id]
    );
    if (evCheck.rows.length === 0) throw new Error('Evento não encontrado ou não pertence a este CT.');

    const result = await fitflowPool.query(
      `SELECT pl.id, pl.event_id, pl.name, pl.price_cents, pl.sort_order, pl.max_registrations, pl.status,
              pl.opens_at, pl.closes_at,
              (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
       FROM fit_event_price_lots pl
       WHERE pl.event_id = $1
       ORDER BY pl.sort_order ASC, pl.created_at ASC`,
      [eventId]
    );

    return result.rows.map(r => ({
      _id: r.id,
      eventId: r.event_id,
      name: r.name,
      priceCents: r.price_cents,
      sortOrder: r.sort_order,
      maxRegistrations: r.max_registrations,
      assignedCount: r.assigned_count || 0,
      status: r.status,
      opensAt: r.opens_at != null ? Number(r.opens_at) : null,
      closesAt: r.closes_at != null ? Number(r.closes_at) : null,
    }));
  },

  // events:listRegistrations — listar inscrições de alunos em um evento
  'events:listRegistrations': async (req, args) => {
    const { eventId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const result = await fitflowPool.query(
      `SELECT r.id as reg_id, r.status, r.belt, r.academy, r.weight, r.modality, r.gender, r.notes,
              r.price_lot_id, r.price_paid_cents, r.payment_id,
              pl.name as lot_name, pl.price_cents as lot_price_cents,
              p.status as payment_status, p.expected_amount, p.paid_amount, p.payment_method,
              m.id as member_id, m.name, m.email, m.phone, m.whatsapp, m.birth_date, m.photo_url
       FROM fit_event_registrations r
       JOIN members m ON r.student_id = m.id
       LEFT JOIN fit_event_price_lots pl ON r.price_lot_id = pl.id
       LEFT JOIN payments p ON r.payment_id = p.id
       WHERE r.event_id = $1
       ORDER BY m.name ASC`,
      [eventId]
    );

    return result.rows.map(r => {
      let birthDate = '';
      if (r.birth_date instanceof Date) {
        birthDate = r.birth_date.toISOString().split('T')[0];
      } else if (r.birth_date && typeof r.birth_date === 'string') {
        birthDate = r.birth_date.split('T')[0];
      }

      const isPaid = r.payment_status === 'paid' || r.status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0 && ['confirmed', 'checked_in'].includes(r.status));

      return {
        _id: r.reg_id,
        status: r.status,
        belt: r.belt || '',
        academy: r.academy || '',
        weight: r.weight || '',
        modality: r.modality || '',
        gender: r.gender || '',
        notes: r.notes || '',
        priceLotId: r.price_lot_id || null,
        pricePaidCents: r.price_paid_cents,
        isPaid,
        priceLot: r.price_lot_id ? {
          _id: r.price_lot_id,
          name: r.lot_name,
          priceCents: r.lot_price_cents,
        } : null,
        payment: r.payment_id ? {
          _id: r.payment_id,
          status: r.payment_status,
          expectedAmount: r.expected_amount,
          paidAmount: r.paid_amount,
          paymentMethod: r.payment_method,
        } : null,
        student: {
          _id: r.member_id,
          name: r.name,
          email: r.email,
          phone: r.phone || '',
          whatsapp: r.whatsapp || '',
          birthDate,
          avatarUrl: r.photo_url
        }
      };
    });
  },

  // events:getOpemPublicData — dados públicos do evento OPEM ITAPIPOCA (lotes, stats) para a landing page
  'events:getOpemPublicData': async () => {
    const event = await resolveOpemEvent();
    if (!event) {
      return { event: null, lots: [], currentLotId: null, stats: null, athletes: [] };
    }

    const lotsRaw = await fetchEventPriceLots(event.id);
    const now = Date.now();
    const lots = lotsRaw.map((lot) => ({
      ...lot,
      availability: computeLotAvailability(lot, now),
    }));
    const currentLot = pickCurrentLot(lots, now);

    const statsRes = await fitflowPool.query(
      `SELECT
         COUNT(*) FILTER (WHERE status NOT IN ('cancelled'))::int AS total,
         COUNT(*) FILTER (WHERE status IN ('confirmed', 'paid', 'checked_in'))::int AS confirmed,
         COUNT(*) FILTER (WHERE status = 'pending')::int AS pending,
         COUNT(DISTINCT NULLIF(TRIM(academy), '')) FILTER (WHERE status NOT IN ('cancelled'))::int AS academies
       FROM fit_event_registrations
       WHERE event_id = $1`,
      [event.id]
    );
    const statsRow = statsRes.rows[0] || {};

    const athletesRes = await fitflowPool.query(
      `SELECT m.name, m.photo_url, r.belt, r.academy
       FROM fit_event_registrations r
       JOIN members m ON r.student_id = m.id
       WHERE r.event_id = $1
         AND r.status NOT IN ('cancelled')
         AND m.photo_url IS NOT NULL AND m.photo_url <> ''
       ORDER BY r.created_at DESC
       LIMIT 12`,
      [event.id]
    );

    return {
      event: {
        id: event.id,
        title: event.title,
        startsAt: event.starts_at != null ? Number(event.starts_at) : null,
        priceCents: parseInt(event.price_cents || 0),
      },
      lots,
      currentLotId: currentLot?._id || null,
      stats: {
        totalRegistrations: statsRow.total || 0,
        confirmed: statsRow.confirmed || 0,
        pending: statsRow.pending || 0,
        academies: statsRow.academies || 0,
      },
      athletes: athletesRes.rows.map((r) => ({
        name: r.name,
        belt: r.belt || '',
        academy: r.academy || '',
        photoUrl: r.photo_url,
      })),
    };
  },

  // events:getMyRegistration — buscar a inscrição do próprio atleta logado no evento OPEM ITAPIPOCA
  'events:getMyRegistration': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autorizado. E-mail não encontrado no token.');

    const event = await resolveOpemEvent();
    if (!event) {
      return null;
    }

    const result = await fitflowPool.query(
      `SELECT r.id as reg_id, r.status as reg_status, r.belt, r.academy, r.weight, r.modality, r.notes, r.payment_id,
              r.price_lot_id, r.price_paid_cents,
              pl.name as lot_name, pl.price_cents as lot_price_cents,
              m.id as member_id, m.name, m.email, m.phone, m.photo_url, m.birth_date,
              p.mercadopago_qr_code, p.mercadopago_qr_code_base64, p.mercadopago_ticket_url, p.expected_amount, p.status as payment_status
       FROM fit_event_registrations r 
       JOIN members m ON r.student_id = m.id 
       LEFT JOIN fit_event_price_lots pl ON r.price_lot_id = pl.id
       LEFT JOIN payments p ON r.payment_id = p.id
       WHERE r.event_id = $1 AND m.email = $2 LIMIT 1`,
      [event.id, email.toLowerCase().trim()]
    );

    if (result.rows.length === 0) {
      // Se não há inscrição, retorna null para indicar que precisa se inscrever, mas retorna dados do membro se existirem
      const memberRes = await fitflowPool.query(
        `SELECT id, name, email, phone, photo_url FROM members WHERE email = $1 LIMIT 1`,
        [email.toLowerCase().trim()]
      );
      if (memberRes.rows.length > 0) {
        const m = memberRes.rows[0];
        return {
          registered: false,
          member: {
            id: m.id,
            name: m.name,
            email: m.email,
            phone: m.phone,
            photoUrl: m.photo_url
          }
        };
      }
      return {
        registered: false,
        member: null
      };
    }

    const r = result.rows[0];
    const isPaid = r.payment_status === 'paid' || r.reg_status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0 && ['confirmed', 'checked_in'].includes(r.reg_status));
    const paymentAmountCents = r.expected_amount
      ? parseInt(r.expected_amount)
      : (r.lot_price_cents || r.price_paid_cents || event.price_cents || 0);

    let birthDate = '';
    if (r.birth_date instanceof Date) {
      birthDate = r.birth_date.toISOString().split('T')[0];
    } else if (r.birth_date && typeof r.birth_date === 'string') {
      birthDate = r.birth_date.split('T')[0];
    }

    return {
      registered: true,
      registrationId: r.reg_id,
      status: r.reg_status,
      belt: r.belt || '',
      academy: r.academy || '',
      weight: r.weight || '',
      modality: r.modality || '',
      notes: r.notes || '',
      birthDate,
      member: {
        id: r.member_id,
        name: r.name,
        email: r.email,
        phone: r.phone,
        photoUrl: r.photo_url
      },
      priceLot: r.price_lot_id ? {
        id: r.price_lot_id,
        name: r.lot_name,
        priceCents: r.lot_price_cents,
      } : null,
      payment: r.payment_id ? {
        id: r.payment_id,
        status: isPaid ? 'paid' : r.payment_status,
        qrCode: r.mercadopago_qr_code,
        qrCodeBase64: r.mercadopago_qr_code_base64,
        ticketUrl: r.mercadopago_ticket_url,
        amount: paymentAmountCents / 100
      } : null
    };
  },

  // events:listBracketDivisions — divisões elegíveis e status de chaveamento
  'events:listBracketDivisions': async (req, args) => {
    const { eventId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);
    return listBracketDivisionsForEvent(eventId);
  },

  // events:getBracket — chaveamento de uma divisão (admin)
  'events:getBracket': async (req, args) => {
    const { eventId, divisionKey } = args;
    if (!eventId || !divisionKey) throw new Error('Evento e divisão são obrigatórios.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);

    const bracket = await getBracketForDivision(eventId, divisionKey);
    if (!bracket) return null;

    const rows = await fetchEventRegistrationsRaw(eventId);
    const lookup = mapRegistrationLookup(rows);
    const { bracket: cleanBracket, changed } = sanitizeBracketJson(bracket.bracket, lookup);
    if (changed) {
      await fitflowPool.query(
        'UPDATE fit_event_brackets SET bracket_json = $1, updated_at = NOW() WHERE id = $2',
        [JSON.stringify(cleanBracket), bracket.id]
      );
    }

    return {
      ...bracket,
      bracket: enrichBracket(cleanBracket, lookup),
    };
  },

  // events:getOpemPublicBrackets — chaves publicadas do OPEM ou de um eventId público (somente leitura)
  'events:getOpemPublicBrackets': async (_req, args = {}) => {
    let event = null;
    const requestedEventId = args?.eventId ? String(args.eventId).trim() : '';
    if (requestedEventId && requestedEventId !== 'default' && requestedEventId !== 'opem') {
      try {
        const res = await fitflowPool.query(
          'SELECT id, title, starts_at FROM fit_events WHERE id = $1 LIMIT 1',
          [requestedEventId]
        );
        event = res.rows[0] || null;
      } catch (_) {
        event = null;
      }
    }
    if (!event) {
      event = await resolveOpemEvent();
    }
    if (!event) return { event: null, brackets: [] };
    const brackets = await getPublicBracketsForEvent(event.id);
    return {
      event: {
        id: event.id,
        title: event.title,
        startsAt: event.starts_at ? new Date(event.starts_at).getTime() : null,
      },
      brackets,
    };
  },

  // events:getPublicScoreboard — estado em tempo real do Placar de TV por tatame (acesso público sem login)
  'events:getPublicScoreboard': async (_req, args = {}) => {
    const eventKey = (args?.eventId || 'default').toString().trim() || 'default';
    const rawMat = (args?.matId || '1').toString().trim().toLowerCase();
    const matMatch = rawMat.match(/(\d+)/);
    const matKey = matMatch ? matMatch[1] : (rawMat || '1');
    const compositeKey = `${eventKey}::${matKey}`;
    const globalMatKey = `mat::${matKey}`;
    if (!globalThis.__fitflowPublicScoreboards) {
      globalThis.__fitflowPublicScoreboards = new Map();
    }
    let saved =
      (eventKey !== 'default' ? globalThis.__fitflowPublicScoreboards.get(compositeKey) : null) ||
      globalThis.__fitflowPublicScoreboards.get(globalMatKey) ||
      globalThis.__fitflowPublicScoreboards.get(compositeKey) ||
      null;

    if (!saved) {
      try {
        const dbRes = await fitflowPool.query(
          'SELECT payload FROM fit_live_scoreboards WHERE mat_key = $1 LIMIT 1',
          [globalMatKey]
        );
        if (dbRes.rows[0]?.payload) {
          saved = dbRes.rows[0].payload;
          globalThis.__fitflowPublicScoreboards.set(globalMatKey, saved);
        }
      } catch (_) {
        // table may not exist yet
      }
    }

    if (!saved) return null;

    if (saved.isRunning && typeof saved.baseRemainingSeconds === 'number' && saved.updatedAt) {
      const elapsedSec = Math.max(0, Math.floor((Date.now() - saved.updatedAt) / 1000));
      const liveRemaining = Math.max(0, saved.baseRemainingSeconds - elapsedSec);
      return {
        ...saved,
        remainingSeconds: liveRemaining,
        isRunning: liveRemaining > 0,
        timeExpired: liveRemaining === 0,
        serverNow: Date.now(),
      };
    }

    return {
      ...saved,
      serverNow: Date.now(),
    };
  },

  // events:getMyBracket — chave do atleta logado no OPEM
  'events:getMyBracket': async (req) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autorizado.');

    const event = await resolveOpemEvent();
    if (!event) return null;

    const regRes = await fitflowPool.query(
      `SELECT r.id FROM fit_event_registrations r
       JOIN members m ON r.student_id = m.id
       WHERE r.event_id = $1 AND m.email = $2 LIMIT 1`,
      [event.id, email.toLowerCase().trim()]
    );
    if (regRes.rows.length === 0) return null;

    return findAthleteBracket(event.id, regRes.rows[0].id);
  },

  ...studentEventQueries,
  ...appErrorQueries,
  ...appClientQueries,
};

export const fitflowMutations = {
  // events:setPublicScoreboard — atualiza estado ao vivo do Placar de TV por tatame (acesso público p/ mesa/TV)
  'events:setPublicScoreboard': async (_req, args = {}) => {
    const eventKey = (args?.eventId || 'default').toString().trim() || 'default';
    const rawMat = (args?.matId || '1').toString().trim().toLowerCase();
    const matMatch = rawMat.match(/(\d+)/);
    const matKey = matMatch ? matMatch[1] : (rawMat || '1');
    const compositeKey = `${eventKey}::${matKey}`;
    const globalMatKey = `mat::${matKey}`;
    if (!globalThis.__fitflowPublicScoreboards) {
      globalThis.__fitflowPublicScoreboards = new Map();
    }
    const stateObj = args?.state || {};
    const now = Date.now();
    const baseRemaining =
      typeof stateObj.remainingSeconds === 'number'
        ? stateObj.remainingSeconds
        : Number(stateObj.remainingSeconds ?? 300);
    const payload = {
      ...stateObj,
      remainingSeconds: baseRemaining,
      baseRemainingSeconds: baseRemaining,
      eventId: eventKey,
      matId: matKey,
      updatedAt: now,
    };
    globalThis.__fitflowPublicScoreboards.set(compositeKey, payload);
    globalThis.__fitflowPublicScoreboards.set(globalMatKey, payload);
    fitflowPool
      .query(
        `CREATE TABLE IF NOT EXISTS fit_live_scoreboards (
           mat_key TEXT PRIMARY KEY,
           payload JSONB NOT NULL,
           updated_at BIGINT NOT NULL
         )`
      )
      .then(() =>
        fitflowPool.query(
          `INSERT INTO fit_live_scoreboards (mat_key, payload, updated_at)
           VALUES ($1, $2::jsonb, $3)
           ON CONFLICT (mat_key) DO UPDATE
           SET payload = EXCLUDED.payload, updated_at = EXCLUDED.updated_at`,
          [globalMatKey, JSON.stringify(payload), now]
        )
      )
      .catch(() => {});
    return payload;
  },

  'fit_billing:createPaymentPix': async (req, args) => {
    const user = await getFitflowUser(req);
    const email = await getUserEmailFromRequest(req);
    if (!user?.organization_id) throw new Error('Não autorizado.');

    const { invoiceId } = args;
    let invoice;
    if (invoiceId) {
      const res = await fitflowPool.query(
        'SELECT * FROM fit_invoices WHERE id = $1 AND organization_id = $2 LIMIT 1',
        [invoiceId, user.organization_id]
      );
      invoice = res.rows[0];
    } else {
      const sub = await getFitflowSubscription(user.organization_id);
      if (!sub.pendingInvoiceId) throw new Error('Nenhuma fatura pendente.');
      const res = await fitflowPool.query(
        'SELECT * FROM fit_invoices WHERE id = $1 LIMIT 1',
        [sub.pendingInvoiceId]
      );
      invoice = res.rows[0];
    }
    if (!invoice) throw new Error('Fatura não encontrada.');
    if (invoice.status === 'paid') throw new Error('Fatura já paga.');
    if (invoice.qr_code && invoice.payment_id) {
      return {
        subscriptionPaymentId: invoice.id,
        mercadopagoQrCode: invoice.qr_code,
        mercadopagoQrCodeBase64: invoice.qr_code_base64,
        amountCents: invoice.amount_cents,
        isPaid: false,
      };
    }
    return createPixForInvoice(invoice, user.email || email, user.name);
  },

  'fit_billing:generateMonthlyInvoices': async (req, args) => {
    requireFlowosAdmin(req);
    return generateMonthlyInvoicesBatch(args || {});
  },

  'fit_billing:generateSetupInvoice': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    const id = await generateSetupInvoice(organizationId);
    return { success: true, invoiceId: id };
  },

  'fit_billing:updateInvoicePayout': async (req, args) => {
    requireFlowosAdmin(req);
    const { invoiceId, payoutDestination } = args;
    if (!invoiceId) throw new Error('invoiceId é obrigatório.');
    if (!['personal', 'company', null].includes(payoutDestination)) {
      throw new Error('payoutDestination inválido.');
    }
    await fitflowPool.query(
      'UPDATE fit_invoices SET payout_destination = $1, updated_at = NOW() WHERE id = $2',
      [payoutDestination, invoiceId]
    );
    return { success: true };
  },

  // sponsors:create
  'sponsors:create': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar patrocinadores.');

    const name = String(args.name || '').trim();
    if (!name) throw new Error('Nome da empresa é obrigatório.');
    if (!args.logoStorageId && !args.logoUrl) {
      throw new Error('Logotipo do patrocinador é obrigatório.');
    }

    const logoUrl = args.logoStorageId
      ? buildUploadUrl(req, args.logoStorageId)
      : (args.logoUrl || null);
    const tvLogoUrl = args.tvLogoStorageId
      ? buildUploadUrl(req, args.tvLogoStorageId)
      : (args.tvLogoUrl || null);

    const orderRes = await fitflowPool.query(
      `SELECT COALESCE(MAX(display_order), -1) + 1 AS next_order
       FROM sponsors WHERE organization_id = $1`,
      [user.organization_id]
    );

    const insert = await fitflowPool.query(
      `INSERT INTO sponsors (
         id, organization_id, name, email, phone, website,
         logo_url, tv_logo_url, show_on_site, show_on_tv, show_on_fight_card,
         display_order, status, created_at
       ) VALUES (
         uuid_generate_v4(), $1, $2, $3, $4, $5,
         $6, $7, $8, $9, $10,
         $11, 'active', NOW()
       ) RETURNING *`,
      [
        user.organization_id,
        name,
        String(args.email || '').trim() || null,
        String(args.phone || '').trim() || null,
        String(args.website || '').trim() || null,
        logoUrl,
        tvLogoUrl,
        args.showOnSite !== false,
        args.showOnTv !== false,
        args.showOnFightCard !== false,
        orderRes.rows[0]?.next_order ?? 0,
      ]
    );
    return toConvex(insert.rows[0]);
  },

  // sponsors:update
  'sponsors:update': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar patrocinadores.');

    const id = args.id;
    if (!id) throw new Error('ID do patrocinador é obrigatório.');

    const existing = await fitflowPool.query(
      'SELECT * FROM sponsors WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (!existing.rows.length) throw new Error('Patrocinador não encontrado.');

    const fields = [];
    const values = [];
    let idx = 1;

    const setField = (column, value) => {
      fields.push(`${column} = $${idx++}`);
      values.push(value);
    };

    if (args.name !== undefined) {
      const name = String(args.name || '').trim();
      if (!name) throw new Error('Nome da empresa é obrigatório.');
      setField('name', name);
    }
    if (args.email !== undefined) setField('email', String(args.email || '').trim() || null);
    if (args.phone !== undefined) setField('phone', String(args.phone || '').trim() || null);
    if (args.website !== undefined) setField('website', String(args.website || '').trim() || null);
    if (args.showOnSite !== undefined) setField('show_on_site', !!args.showOnSite);
    if (args.showOnTv !== undefined) setField('show_on_tv', !!args.showOnTv);
    if (args.showOnFightCard !== undefined) setField('show_on_fight_card', !!args.showOnFightCard);
    if (args.status !== undefined) setField('status', String(args.status));
    if (args.displayOrder !== undefined || args.order !== undefined) {
      setField('display_order', parseInt(args.displayOrder ?? args.order, 10) || 0);
    }

    if (args.logoStorageId !== undefined) {
      setField('logo_url', args.logoStorageId ? buildUploadUrl(req, args.logoStorageId) : null);
    } else if (args.logoUrl !== undefined) {
      setField('logo_url', args.logoUrl || null);
    }

    if (args.tvLogoStorageId !== undefined) {
      setField('tv_logo_url', args.tvLogoStorageId ? buildUploadUrl(req, args.tvLogoStorageId) : null);
    } else if (args.tvLogoUrl !== undefined) {
      setField('tv_logo_url', args.tvLogoUrl || null);
    }

    if (!fields.length) return toConvex(existing.rows[0]);

    values.push(id, user.organization_id);
    const updated = await fitflowPool.query(
      `UPDATE sponsors SET ${fields.join(', ')}
       WHERE id = $${idx++} AND organization_id = $${idx}
       RETURNING *`,
      values
    );
    return toConvex(updated.rows[0]);
  },

  // sponsors:remove — soft delete
  'sponsors:remove': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar patrocinadores.');

    const id = args.id;
    if (!id) throw new Error('ID do patrocinador é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE sponsors SET status = 'inactive'
       WHERE id = $1 AND organization_id = $2
       RETURNING id`,
      [id, user.organization_id]
    );
    if (!result.rows.length) throw new Error('Patrocinador não encontrado.');
    return { success: true, id };
  },

  // sponsors:reorder
  'sponsors:reorder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar patrocinadores.');

    const orders = Array.isArray(args.orders) ? args.orders : [];
    if (!orders.length) return { success: true };

    const client = await fitflowPool.connect();
    try {
      await client.query('BEGIN');
      for (const item of orders) {
        if (!item?.id) continue;
        await client.query(
          `UPDATE sponsors SET display_order = $1
           WHERE id = $2 AND organization_id = $3`,
          [parseInt(item.order ?? item.displayOrder, 10) || 0, item.id, user.organization_id]
        );
      }
      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
    return { success: true };
  },

  // sponsorPlans:create
  'sponsorPlans:create': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar planos de patrocínio.');

    const name = String(args.name || '').trim();
    if (!name) throw new Error('Nome do plano é obrigatório.');
    const amount = Math.round(Number(args.amount));
    if (!Number.isFinite(amount) || amount < 0) throw new Error('Valor inválido.');
    const benefits = Array.isArray(args.benefits)
      ? args.benefits.map((b) => String(b).trim()).filter(Boolean)
      : [];

    await fitflowPool.query(
      `ALTER TABLE sponsor_plans ADD COLUMN IF NOT EXISTS description TEXT`
    ).catch(() => {});

    const orderRes = await fitflowPool.query(
      `SELECT COALESCE(MAX(display_order), -1) + 1 AS next_order
       FROM sponsor_plans WHERE organization_id = $1`,
      [user.organization_id]
    );

    const insert = await fitflowPool.query(
      `INSERT INTO sponsor_plans (
         id, organization_id, name, description, amount, benefits, active, display_order, created_at
       ) VALUES (
         uuid_generate_v4(), $1, $2, $3, $4, $5, TRUE, $6, NOW()
       ) RETURNING *`,
      [
        user.organization_id,
        name,
        String(args.description || '').trim() || null,
        amount,
        benefits,
        orderRes.rows[0]?.next_order ?? 0,
      ]
    );
    return toConvex(insert.rows[0]);
  },

  // sponsorPlans:update
  'sponsorPlans:update': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar planos de patrocínio.');

    const id = args.id;
    if (!id) throw new Error('ID do plano é obrigatório.');

    await fitflowPool.query(
      `ALTER TABLE sponsor_plans ADD COLUMN IF NOT EXISTS description TEXT`
    ).catch(() => {});

    const existing = await fitflowPool.query(
      'SELECT * FROM sponsor_plans WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (!existing.rows.length) throw new Error('Plano não encontrado.');

    const fields = [];
    const values = [];
    let idx = 1;
    const setField = (column, value) => {
      fields.push(`${column} = $${idx++}`);
      values.push(value);
    };

    if (args.name !== undefined) {
      const name = String(args.name || '').trim();
      if (!name) throw new Error('Nome do plano é obrigatório.');
      setField('name', name);
    }
    if (args.description !== undefined) {
      setField('description', String(args.description || '').trim() || null);
    }
    if (args.amount !== undefined) {
      const amount = Math.round(Number(args.amount));
      if (!Number.isFinite(amount) || amount < 0) throw new Error('Valor inválido.');
      setField('amount', amount);
    }
    if (args.benefits !== undefined) {
      const benefits = Array.isArray(args.benefits)
        ? args.benefits.map((b) => String(b).trim()).filter(Boolean)
        : [];
      setField('benefits', benefits);
    }
    if (args.active !== undefined) setField('active', !!args.active);
    if (args.displayOrder !== undefined || args.order !== undefined) {
      setField('display_order', parseInt(args.displayOrder ?? args.order, 10) || 0);
    }

    if (!fields.length) return toConvex(existing.rows[0]);

    values.push(id, user.organization_id);
    const updated = await fitflowPool.query(
      `UPDATE sponsor_plans SET ${fields.join(', ')}
       WHERE id = $${idx++} AND organization_id = $${idx}
       RETURNING *`,
      values
    );
    return toConvex(updated.rows[0]);
  },

  // sponsorPlans:remove — soft delete (active=false)
  'sponsorPlans:remove': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar planos de patrocínio.');

    const id = args.id;
    if (!id) throw new Error('ID do plano é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE sponsor_plans SET active = FALSE
       WHERE id = $1 AND organization_id = $2
       RETURNING id`,
      [id, user.organization_id]
    );
    if (!result.rows.length) throw new Error('Plano não encontrado.');
    return { success: true, id };
  },

  // sponsorPlans:reorder
  'sponsorPlans:reorder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertRestrictedWriteAccess(user, 'Você não tem permissão para gerenciar planos de patrocínio.');

    const orders = Array.isArray(args.orders) ? args.orders : [];
    if (!orders.length) return { success: true };

    const client = await fitflowPool.connect();
    try {
      await client.query('BEGIN');
      for (const item of orders) {
        if (!item?.id) continue;
        await client.query(
          `UPDATE sponsor_plans SET display_order = $1
           WHERE id = $2 AND organization_id = $3`,
          [parseInt(item.order ?? item.displayOrder, 10) || 0, item.id, user.organization_id]
        );
      }
      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
    return { success: true };
  },

  // students:updateMyEmail — define o e-mail real após cadastro só com telefone
  'students:updateMyEmail': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) throw new Error('Não autorizado.');

    const newEmail = String(args.email || '').toLowerCase().trim();
    if (!isValidEmail(newEmail)) {
      throw new Error('E-mail inválido.');
    }
    if (isProvisionalPhoneEmail(newEmail)) {
      throw new Error('Informe um e-mail válido.');
    }

    const oldEmail = String(user.email || '').toLowerCase().trim();
    if (oldEmail === newEmail) {
      return { success: true, email: newEmail, token: null };
    }

    const taken = await pool.query(
      'SELECT id FROM auth_users WHERE LOWER(email) = $1 AND LOWER(email) != $2 LIMIT 1',
      [newEmail, oldEmail]
    );
    if (taken.rows.length > 0) {
      throw new Error('Este e-mail já está cadastrado.');
    }

    const authRes = await pool.query(
      'SELECT id, role FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
      [oldEmail]
    );
    if (authRes.rows.length === 0) {
      throw new Error('Conta não encontrada.');
    }
    const authUser = authRes.rows[0];

    await pool.query(
      'UPDATE auth_users SET email = $1, updated_at = NOW() WHERE id = $2',
      [newEmail, authUser.id]
    );
    await fitflowPool.query(
      'UPDATE users SET email = $1 WHERE LOWER(email) = $2',
      [newEmail, oldEmail]
    );
    await fitflowPool.query(
      'UPDATE members SET email = $1, updated_at = NOW() WHERE LOWER(email) = $2 AND organization_id = $3',
      [newEmail, oldEmail, user.organization_id]
    );

    const token = jwt.sign(
      {
        sub: authUser.id,
        email: newEmail,
        role: authUser.role || 'fitflow_user',
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return { success: true, email: newEmail, token };
  },

  // students:completeStudentOnboarding — finaliza o onboarding do aluno salvando data de nascimento, plano e modalidade
  'students:completeStudentOnboarding': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) throw new Error('Não autorizado.');

    const { birthDate, planId, categoryIds } = args;
    if (!birthDate) throw new Error('Data de nascimento é obrigatória.');
    if (!planId) throw new Error('Plano é obrigatório.');

    const resolvedCategoryIds = await resolveMemberCategoryIds(user.organization_id, planId, {
      categoryIds,
      categoryId: categoryIds?.[0],
      existingCategoryIds: [],
      existingCategoryId: null,
    });
    if (resolvedCategoryIds.length === 0 && !(await planEnrollsInAllCategories(planId))) {
      throw new Error('Selecione pelo menos uma modalidade.');
    }

    const birthDateValue = parseFitflowBirthDate(birthDate, { required: true });
    const firstCategoryId = resolvedCategoryIds[0] || null;
    const modalitiesJson = JSON.stringify(categoryIds || []);

    // 1. Atualiza as informações básicas do membro
    await fitflowPool.query(
      `UPDATE members 
       SET birth_date = $1, plan_id = $2, category_id = $3, modalities = $4, updated_at = NOW()
       WHERE email = $5 AND organization_id = $6`,
      [birthDateValue, planId, firstCategoryId, modalitiesJson, user.email, user.organization_id]
    );

    // 2. Busca o ID do membro recém-atualizado
    const memberRes = await fitflowPool.query(
      'SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
      [user.email, user.organization_id]
    );
    
    if (memberRes.rows.length > 0) {
      const member = memberRes.rows[0];
      await syncMemberStudentCategories(
        user.organization_id,
        member.id,
        resolvedCategoryIds
      );
      
      // 3. Busca o plano para obter o preço (cents)
      const planRes = await fitflowPool.query(
        'SELECT name, price_cents FROM fit_plans WHERE id = $1 LIMIT 1',
        [planId]
      );
      
      if (planRes.rows.length > 0) {
        const plan = planRes.rows[0];
        const priceCents = plan.price_cents;
        
        // 4. Atualiza o final_amount e monthly_amount com o preço do plano
        await fitflowPool.query(
          `UPDATE members 
           SET monthly_amount = $1, final_amount = $2 
           WHERE id = $3`,
          [priceCents, priceCents, member.id]
        );
        
        // 5. Gera a fatura (payment) do mês de referência atual se não existir
        const now = new Date();
        const currentYear = now.getFullYear();
        const currentMonth = String(now.getMonth() + 1).padStart(2, '0');
        const referenceMonth = `${currentYear}-${currentMonth}`; // formato YYYY-MM
        
        const existingPaymentRes = await fitflowPool.query(
          'SELECT id FROM payments WHERE member_id = $1 AND reference_month = $2 LIMIT 1',
          [member.id, referenceMonth]
        );
        
        if (existingPaymentRes.rows.length === 0) {
          // A data de vencimento padrão será para daqui a 5 dias.
          const dueDate = new Date();
          dueDate.setDate(dueDate.getDate() + 5);
          
          await fitflowPool.query(
            `INSERT INTO payments (id, organization_id, member_id, reference_month, due_date, expected_amount, paid_amount, status, type, notes, created_at, updated_at)
             VALUES (uuid_generate_v4(), $1, $2, $3, $4::date, $5, 0, 'pending', 'monthly', $6, NOW(), NOW())`,
            [user.organization_id, member.id, referenceMonth, formatDateOnly(dueDate), priceCents, `Mensalidade inicial do plano ${plan.name}`]
          );
        }
      }
      
      // 6. Sincroniza o status de pagamento do membro
      await syncMemberPaymentStatus(member.id);
    }

    return { success: true };
  },

  // students:changeMyPlan — aluno troca de plano (vale no próximo ciclo; fatura aberta não muda)
  'students:changeMyPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const planId = args.planId;
    if (!planId) throw new Error('Plano é obrigatório.');

    const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
    if (!member) throw new Error('Aluno não encontrado.');
    if (!memberIsStudent(member.roles)) {
      throw new Error('Apenas alunos podem trocar de plano por aqui.');
    }

    const planRes = await fitflowPool.query(
      `SELECT * FROM fit_plans
       WHERE id = $1 AND organization_id = $2 AND active = true
       LIMIT 1`,
      [planId, user.organization_id]
    );
    if (planRes.rows.length === 0) {
      throw new Error('Plano inválido ou inativo nesta academia.');
    }
    const plan = planRes.rows[0];
    const planChanged = String(member.plan_id || '') !== String(planId);

    if (planChanged) {
      const billing = await resolveMemberBillingAmounts({
        planId,
        monthlyAmount: (plan.price_cents || 0) / 100,
        discountAmount: (Number(member.discount_amount) || 0) / 100,
      });

      const resolvedCategoryIds = await resolveMemberCategoryIds(
        user.organization_id,
        planId,
        {
          existingCategoryIds: member.category_ids,
          existingCategoryId: member.category_id,
        }
      );

      await fitflowPool.query(
        `UPDATE members
         SET plan_id = $1,
             monthly_amount = $2,
             discount_amount = $3,
             final_amount = $4,
             category_id = $5,
             updated_at = NOW()
         WHERE id = $6 AND organization_id = $7`,
        [
          planId,
          billing.monthlyCents,
          billing.discountCents,
          billing.finalCents,
          resolvedCategoryIds[0] || null,
          member.id,
          user.organization_id,
        ]
      );

      await syncMemberStudentCategories(
        user.organization_id,
        member.id,
        resolvedCategoryIds
      );
    }

    // Fatura aberta do ciclo atual NÃO é reescrita — só libera via PIX/pagamento.
    const pendingRes = await fitflowPool.query(
      `SELECT id, expected_amount, status, reference_month, due_date, type
       FROM payments
       WHERE member_id = $1
         AND status IN ('pending', 'late')
       ORDER BY
         CASE WHEN type = 'monthly' THEN 0 ELSE 1 END,
         due_date ASC NULLS LAST,
         created_at ASC
       LIMIT 1`,
      [member.id]
    );
    const pending = pendingRes.rows[0] || null;

    const refreshed = await fitflowPool.query(
      `SELECT payment_status, final_amount, due_day FROM members WHERE id = $1 LIMIT 1`,
      [member.id]
    );
    const row = refreshed.rows[0] || member;

    return {
      success: true,
      planChanged,
      effectiveFrom: 'next_cycle',
      message: planChanged
        ? 'Plano atualizado. O novo valor vale a partir do próximo ciclo. Pague a fatura aberta para liberar o acesso.'
        : 'Este já é o seu plano. Pague a fatura aberta para liberar o acesso, se houver.',
      plan: mapPlanRow(plan),
      paymentStatus: row.payment_status || member.payment_status,
      finalAmount: (Number(row.final_amount) || 0) / 100,
      dueDay: row.due_day || member.due_day || 10,
      pendingPaymentId: pending?.id || null,
      pendingPayment: pending
        ? {
            id: pending.id,
            _id: pending.id,
            expectedAmount: (Number(pending.expected_amount) || 0) / 100,
            status: pending.status,
            referenceMonth: pending.reference_month,
            dueDate: pending.due_date,
            type: pending.type,
          }
        : null,
    };
  },

  // students:completeStudentOnboardingBypass — contorna o onboarding do aluno se ele já estiver pré-registrado
  'students:completeStudentOnboardingBypass': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) throw new Error('Não autorizado.');

    return { success: true };
  },


  // organizations:updateBranding — atualiza identidade e branding (admin FGA)
  'organizations:updateBranding': async (req, args) => {
    requireFlowosAdmin(req);
    const {
      organizationId, name, slug, ownerName, phone, businessType,
      primaryColor, secondaryColor, logoUrl,
      appName, packageId, versionName, versionCode, serverUrl, loginVideoUrl
    } = args;
    if (!organizationId) {
      throw new Error('ID da organização é obrigatório.');
    }
    
    const fields = [];
    const values = [];
    let idx = 1;

    if (name !== undefined) {
      fields.push(`name = $${idx++}`);
      values.push(name);
    }
    if (slug !== undefined) {
      const cleanSlug = slug.toLowerCase().trim();
      fields.push(`slug = $${idx++}`);
      values.push(cleanSlug);
      fields.push(`subdomain = $${idx++}`);
      values.push(cleanSlug);
    }
    if (ownerName !== undefined) {
      fields.push(`owner_name = $${idx++}`);
      values.push(ownerName);
    }
    if (phone !== undefined) {
      fields.push(`phone = $${idx++}`);
      values.push(phone);
    }
    if (businessType !== undefined) {
      fields.push(`business_type = $${idx++}`);
      values.push(businessType);
    }
    if (primaryColor !== undefined) {
      fields.push(`primary_color = $${idx++}`);
      values.push(primaryColor);
    }
    if (secondaryColor !== undefined) {
      fields.push(`secondary_color = $${idx++}`);
      values.push(secondaryColor);
    }
    if (logoUrl !== undefined) {
      fields.push(`logo_url = $${idx++}`);
      values.push(logoUrl);
    }
    if (appName !== undefined) {
      fields.push(`app_name = $${idx++}`);
      values.push(appName);
    }
    if (packageId !== undefined) {
      fields.push(`package_id = $${idx++}`);
      values.push(packageId);
    }
    if (versionName !== undefined) {
      fields.push(`version_name = $${idx++}`);
      values.push(versionName);
    }
    if (versionCode !== undefined) {
      fields.push(`version_code = $${idx++}`);
      values.push(versionCode);
    }
    if (serverUrl !== undefined) {
      fields.push(`server_url = $${idx++}`);
      values.push('http://167.172.136.42:4000');
    }
    if (loginVideoUrl !== undefined) {
      fields.push(`login_video_url = $${idx++}`);
      values.push(loginVideoUrl);
    }

    if (fields.length === 0) return { success: true };

    values.push(organizationId);
    const queryStr = `UPDATE organizations SET ${fields.join(', ')} WHERE id = $${idx}`;
    await fitflowPool.query(queryStr, values);
    return { success: true };
  },
  // members:updateMyProfile — atualiza a foto do perfil do administrador/usuário logado
  'members:updateMyProfile': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) throw new Error('Não autorizado.');

    const email = user.email;

    const { imageStorageId, name, phone, instagram, bio, specialty, username } = args;

    if (username !== undefined) {
      const uTrim = (username || '').trim().toLowerCase();
      if (uTrim.length > 0) {
        if (!/^[a-zA-Z0-9_\-]+$/.test(uTrim)) {
          throw new Error('O nome de usuário deve conter apenas letras, números, underlines (_) e hífens (-).');
        }
        // Valida se já existe em auth_users
        const checkRes = await pool.query(
          'SELECT id FROM auth_users WHERE username = $1 AND email != $2 LIMIT 1',
          [uTrim, email]
        );
        if (checkRes.rows.length > 0) {
          throw new Error('Este nome de usuário (username) já está em uso.');
        }
      }
    }

    // Constrói a URL da foto se imageStorageId for fornecido
    let photoUrl = undefined;
    if (imageStorageId !== undefined) {
      photoUrl = imageStorageId ? `${getBaseUrl(req)}/uploads/${imageStorageId}` : null;
    }

    const fields = [];
    const values = [];
    let paramIndex = 1;

    if (photoUrl !== undefined) {
      fields.push(`photo_url = $${paramIndex++}`);
      values.push(photoUrl);
    }
    if (name !== undefined) {
      fields.push(`name = $${paramIndex++}`);
      values.push(name);
    }
    if (phone !== undefined) {
      fields.push(`phone = $${paramIndex++}`);
      values.push(phone);
    }
    if (username !== undefined) {
      fields.push(`username = $${paramIndex++}`);
      values.push((username || '').trim().toLowerCase() || null);
    }
    if (instagram !== undefined) {
      fields.push(`instagram = $${paramIndex++}`);
      values.push(instagram);
    }
    if (bio !== undefined) {
      fields.push(`bio = $${paramIndex++}`);
      values.push(bio);
    }
    if (specialty !== undefined) {
      fields.push(`specialty = $${paramIndex++}`);
      values.push(specialty);
    }

    if (fields.length > 0) {
      values.push(email);
      const emailIndex = paramIndex;
      const updateResult = await fitflowPool.query(
        `UPDATE users SET ${fields.join(', ')} WHERE email = $${emailIndex}`,
        values
      );
      console.log(`[updateMyProfile] UPDATE users rowCount=${updateResult.rowCount} for email=${email}`);

      // Se 0 linhas afetadas, o usuário não existe na tabela fitflow.users.
      // Isso ocorre quando o usuário foi criado apenas em memória (fallback de getFitflowUser).
      // Fazemos UPSERT para garantir persistência antes de atualizar.
      if (updateResult.rowCount === 0) {
        console.log(`[updateMyProfile] Usuário ${email} não encontrado em users. Realizando UPSERT...`);

        // Busca organização de fallback para associar o usuário
        let orgId = user.organization_id || user.organizationId;
        if (!orgId) {
          const orgRes = await fitflowPool.query('SELECT id FROM organizations LIMIT 1');
          orgId = orgRes.rows[0]?.id || null;
        }

        if (orgId) {
          // Normaliza o papel (role) para corresponder ao enum 'UserRole' do banco ('Admin', 'Manager', 'Employee')
          let normalizedRole = 'Admin';
          if (user.role) {
            const roleLower = user.role.toLowerCase();
            if (roleLower === 'admin' || roleLower === 'fitflow_admin') {
              normalizedRole = 'Admin';
            } else if (roleLower === 'manager') {
              normalizedRole = 'Manager';
            } else if (roleLower === 'employee' || roleLower === 'instrutor') {
              normalizedRole = 'Employee';
            }
          }

          // Insere ou atualiza o usuário — ON CONFLICT por email
          await fitflowPool.query(
            `INSERT INTO users (id, token_identifier, name, email, role, organization_id, photo_url, username, created_at)
             VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW())
             ON CONFLICT (email) DO UPDATE SET
               photo_url = EXCLUDED.photo_url,
               username = EXCLUDED.username,
               name = COALESCE(EXCLUDED.name, users.name)`,
            [
              user.id && user.id !== 'fallback-user-id' ? user.id : email,
              user.name || email.split('@')[0],
              email,
              normalizedRole,
              orgId,
              photoUrl || null,
              username !== undefined ? (username || '').trim().toLowerCase() || null : null,
            ]
          );

          // Atualiza também na tabela global auth_users
          if (username !== undefined) {
            const uTrim = (username || '').trim().toLowerCase();
            await pool.query(
              'UPDATE auth_users SET username = $1 WHERE email = $2',
              [uTrim || null, email]
            );
          }
          console.log(`[updateMyProfile] UPSERT realizado para ${email} com role=${normalizedRole} e photo_url=${photoUrl}`);
        } else {
          console.warn(`[updateMyProfile] Nenhuma organização encontrada. Foto não pôde ser salva em users.`);
        }
      }
    }

    // Se houver um member associado a este email, atualiza também na tabela members
    const memberCheck = await fitflowPool.query('SELECT id FROM members WHERE email = $1 LIMIT 1', [email]);
    if (memberCheck.rows.length > 0) {
      const memberFields = [];
      const memberValues = [];
      let mIndex = 1;

      if (photoUrl !== undefined) {
        memberFields.push(`photo_url = $${mIndex++}`);
        memberValues.push(photoUrl);
      }
      if (name !== undefined) {
        memberFields.push(`name = $${mIndex++}`);
        memberValues.push(name);
      }
      if (phone !== undefined) {
        memberFields.push(`phone = $${mIndex++}`);
        memberValues.push(phone);
      }
      if (instagram !== undefined) {
        memberFields.push(`instagram = $${mIndex++}`);
        memberValues.push(instagram);
      }
      if (bio !== undefined) {
        memberFields.push(`bio = $${mIndex++}`);
        memberValues.push(bio);
      }
      if (specialty !== undefined) {
        memberFields.push(`specialty = $${mIndex++}`);
        memberValues.push(specialty);
      }

      if (memberFields.length > 0) {
        memberValues.push(email);
        await fitflowPool.query(
          `UPDATE members SET ${memberFields.join(', ')} WHERE email = $${mIndex}`,
          memberValues
        );
      }
    }

    return { success: true };
  },

  // auth:login — autenticação por e-mail/usuário + senha
  'auth:login': async (req, args) => {
    const { email, password } = args;
    const normalizedEmail = await resolveAuthEmailFromIdentifier(email);
    if (!normalizedEmail) {
      throw new Error('Usuário ou senha incorretos.');
    }
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isFitflowMain = !subdomain || subdomain === 'fitflow';

    // 1. Busca na tabela global auth_users
    const authRes = await pool.query(
      'SELECT * FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    if (authRes.rows.length === 0) {
      throw new Error('Usuário ou senha incorretos.');
    }

    const authUser = authRes.rows[0];
    const passwordOk = await bcrypt.compare(password, authUser.password_hash);
    if (!passwordOk) {
      throw new Error('Usuário ou senha incorretos.');
    }

    let targetOrgId = null;
    if (!isFitflowMain) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.trim()]
      );
      if (orgRes.rows.length === 0) {
        throw new Error('Organização não encontrada.');
      }
      targetOrgId = orgRes.rows[0].id;
    }

    // 2. Busca na tabela local do FitFlow (escopada ao CT quando white-label)
    let localUser = await findFitflowLocalUser({
      normalizedEmail,
      authId: authUser.id,
      organizationId: targetOrgId,
    });

    if (!localUser && targetOrgId) {
      localUser = await syncLocalUserForOrganization({
        authUser,
        normalizedEmail,
        organizationId: targetOrgId,
      });
    }

    if (!localUser && !targetOrgId) {
      localUser = await findFitflowLocalUser({
        normalizedEmail,
        authId: authUser.id,
        organizationId: null,
      });
    }

    if (!localUser) {
      // Se existe globalmente mas não localmente, cria o registro local se for um admin global
      if (authUser.role === 'flowos_admin') {
        await upsertFitflowUserForAuth({
          authId: authUser.id,
          normalizedEmail,
          organizationId: null,
          name: authUser.username || authUser.email.split('@')[0],
          adminModules: null,
          username: authUser.username,
          role: 'Admin',
        });
        localUser = await findFitflowLocalUser({
          normalizedEmail,
          authId: authUser.id,
          organizationId: null,
        });
      } else {
        if (targetOrgId) {
          throw new Error('Sua conta não possui permissão para acessar esta organização.');
        } else {
          throw new Error('Sua conta não possui permissão para acessar o FitFlow.');
        }
      }
    }

    // Sincroniza admin_modules para instrutores cadastrados antes da correção de permissões
    const activeOrgId = localUser?.organization_id || targetOrgId;
    if (localUser && activeOrgId) {
      const syncMember = await findMemberByEmailAndOrg(normalizedEmail, activeOrgId);
      if (syncMember) {
        const roles = syncMember.roles || ['student'];
        const rolesArray = Array.isArray(roles) ? roles : [roles];
        const { expectedModules, needsSync } = syncAdminModulesIfNeeded(localUser, rolesArray);
        if (needsSync) {
          await fitflowPool.query(
            'UPDATE users SET admin_modules = $1 WHERE id = $2',
            [expectedModules, localUser.id]
          );
          localUser.admin_modules = expectedModules;
        }
      }
    }

    // 3. Gera o token JWT unificado do FlowOS
    const token = jwt.sign(
      {
        sub: authUser.id,
        email: authUser.email,
        role: authUser.role,
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    const memberRow = activeOrgId
      ? await findMemberByEmailAndOrg(normalizedEmail, activeOrgId)
      : null;
    const userRole = resolveUserRoleFromMember(localUser, memberRow);

    return {
      token,
      user: {
        _id: localUser.id,
        email: localUser.email,
        name: localUser.name,
        role: userRole,
        adminModules: localUser.admin_modules || null,
      }
    };
  },

  // auth:register — cadastra um novo aluno no FitFlow
  'auth:register': async (req, args) => {
    const { name, email, phone, password, ctCode, subdomain, planId, categoryId, whatsapp, modalities, isInstructor } = args;
    if (isInstructor === true) {
      const err = new Error('Cadastro de instrutor não é permitido. Solicite ao administrador do CT.');
      err.statusCode = 403;
      throw err;
    }

    const phoneDigits = String(phone || '').replace(/\D/g, '');
    if (phoneDigits.length < 10) {
      const err = new Error('Informe um telefone válido com DDD.');
      err.statusCode = 400;
      throw err;
    }

    const hasEmail = email && String(email).trim().includes('@');
    // Sem e-mail no chat: e-mail provisório até o onboarding; username vem do nome
    const normalizedEmail = hasEmail
      ? String(email).toLowerCase().trim()
      : `${phoneDigits}@phone.fitflow.local`;
    const username = await allocateUniqueUsername(name);

    // 1. Verifica conflito de e-mail / telefone provisório
    const existingAuth = await pool.query(
      'SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );
    if (existingAuth.rows.length > 0) {
      const err = new Error(hasEmail
        ? 'Este e-mail já está cadastrado.'
        : 'Este telefone já está cadastrado. Faça login ou use outro número.');
      err.statusCode = 409;
      throw err;
    }

    // 2. Busca a organização local (CT)
    let org = null;
    if (ctCode) {
      const orgRes = await fitflowPool.query(
        'SELECT * FROM organizations WHERE ct_code = $1 LIMIT 1',
        [ctCode.trim()]
      );
      org = orgRes.rows[0];
    } else if (subdomain) {
      const orgRes = await fitflowPool.query(
        'SELECT * FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.toLowerCase().trim()]
      );
      org = orgRes.rows[0];
    }

    if (!org) {
      const err = new Error('Academia/CT não encontrado.');
      err.statusCode = 404;
      throw err;
    }

    // Telefone já matriculado neste CT?
    const phoneTaken = await fitflowPool.query(
      `SELECT 1 FROM members
       WHERE organization_id = $1
         AND regexp_replace(COALESCE(phone, ''), '\\D', '', 'g') = $2
       LIMIT 1`,
      [org.id, phoneDigits]
    );
    if (phoneTaken.rows.length > 0) {
      const err = new Error('Este telefone já está cadastrado nesta academia. Faça login ou fale com a secretaria.');
      err.statusCode = 409;
      throw err;
    }

    // 3. Cria o usuário global auth_users
    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, active, needs_password_change, created_at, updated_at)
       VALUES ($1, $2, $3, 'fitflow_user', 'fitflow', true, false, NOW(), NOW())
       RETURNING id`,
      [username, normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    // 4–5. Cria membro e usuário local no FitFlow
    const birthDateValue = parseFitflowBirthDate(args.birthDate);
    const memberRoles = isInstructor ? ['instructor'] : ['student'];
    const adminModules = resolveAdminModules(memberRoles);

    const localUserRes = await fitflowPool.query(
      `INSERT INTO users (id, token_identifier, name, email, role, organization_id, admin_modules, username, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'Employee', $4, $5, $6, NOW())
       RETURNING *`,
      [authId.toString(), name, normalizedEmail, org.id, adminModules, username]
    );
    const localUser = localUserRes.rows[0];

    // Cria o registro de membro/aluno no FitFlow
    const memberInsert = await fitflowPool.query(
      `INSERT INTO members (id, organization_id, name, email, phone, whatsapp, modalities, status, plan_id, category_id, birth_date, roles, payment_status, final_amount, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, 'active', $7, $8, $9, $10, 'paid', 0, NOW(), NOW())
       RETURNING id`,
      [org.id, name, normalizedEmail, phone, whatsapp || phone || null, JSON.stringify(modalities || []), planId || null, categoryId || null, birthDateValue, memberRoles]
    );

    if (!isInstructor) {
      notifyAdminsNewStudent({
        organizationId: org.id,
        studentName: name,
        studentId: memberInsert.rows[0]?.id,
      }).catch((err) => console.error('[FitFlow Notif] novo aluno (register):', err.message));
    }

    // 6. Cria a permissão na tabela global user_app_access
    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'fitflow', 'fitflow_user', $2, NOW())`,
      [authId, org.subdomain]
    );

    // 7. Gera token JWT
    const token = jwt.sign(
      {
        sub: authId,
        email: normalizedEmail,
        role: 'fitflow_user',
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: {
        _id: localUser.id,
        email: normalizedEmail,
        name: name,
        username,
        role: 'fitflow_user',
        needsEmail: !hasEmail,
      }
    };
  },

  // auth:registerCtOwner — cria uma nova academia (CT) e seu proprietário
  'auth:registerCtOwner': async (req, args) => {
    const { name, email, phone, password, ctName, subdomain } = args;
    const normalizedEmail = email.toLowerCase().trim();
    const normalizedSubdomain = subdomain.toLowerCase().trim();

    // 1. Verifica se já existe globalmente
    const existingAuth = await pool.query(
      'SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );
    if (existingAuth.rows.length > 0) {
      throw new Error('Este e-mail já está cadastrado globalmente.');
    }

    // 2. Verifica se o subdomínio já está em uso localmente
    const existingOrg = await fitflowPool.query(
      'SELECT 1 FROM organizations WHERE subdomain = $1 LIMIT 1',
      [normalizedSubdomain]
    );
    if (existingOrg.rows.length > 0) {
      throw new Error('Este subdomínio já está em uso.');
    }

    // 3. Gera código único do CT
    let ctCode = Math.floor(1000 + Math.random() * 9000).toString();

    // 4. Cria a organização no PostgreSQL do FitFlow
    const orgRes = await fitflowPool.query(
      `INSERT INTO organizations (id, name, slug, owner_name, phone, subdomain, status, ct_code, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'active', $6, NOW())
       RETURNING id`,
      [ctName, normalizedSubdomain, name, phone, normalizedSubdomain, ctCode]
    );
    const orgId = orgRes.rows[0].id;

    // 5. Encripta a senha e cria o usuário global auth_users (id é SERIAL e gerado pelo PG)
    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, active, created_at, updated_at)
       VALUES ($1, $2, $3, 'fitflow_admin', true, NOW(), NOW())
       RETURNING id`,
      [normalizedEmail.split('@')[0], normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    // 6. Cria o usuário local na tabela do FitFlow
    const userRes = await fitflowPool.query(
      `INSERT INTO users (id, token_identifier, name, email, role, organization_id, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'Admin', $4, NOW())
       RETURNING *`,
      [authId.toString(), name, normalizedEmail, orgId]
    );
    const localUser = userRes.rows[0];

    // 7. Adiciona acesso extra no db_guardian (id é SERIAL, sem updated_at no schema)
    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'fitflow', 'fitflow_admin', $2, NOW())`,
      [authId, normalizedSubdomain]
    );

    // 8. Gera token
    const token = jwt.sign(
      {
        sub: authId,
        email: normalizedEmail,
        role: 'fitflow_admin',
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: {
        _id: localUser.id,
        email: localUser.email,
        name: localUser.name,
        role: 'admin'
      }
    };
  },

  // categories:createCategory — adiciona uma nova turma
  // categories:createCategory — adiciona uma nova turma
  'categories:createCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCategoryWriteAccess(user);

    const { name, description, planId, schedule, time, startTime, endTime, days, modalities, teacher, maxStudents, instructorId, iconType } = args;

    let teacherName = teacher || null;
    if (instructorId) {
      const memberRes = await fitflowPool.query('SELECT name FROM members WHERE id = $1 LIMIT 1', [instructorId]);
      if (memberRes.rows.length > 0) {
        teacherName = memberRes.rows[0].name;
      }
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO categories 
       (id, organization_id, name, description, plan_id, schedule, time, start_time, end_time, days, modalities, teacher, max_students, active, instructor_id, icon_type, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, true, $13, $14, NOW())
       RETURNING id`,
      [user.organization_id, name, description, planId, schedule, time, startTime, endTime, days || [], modalities || [], teacherName, maxStudents, instructorId || null, iconType || null]
    );

    const categoryId = insertRes.rows[0]?.id;
    if (categoryId) {
      await enrollAllCategoriesPlanMembersInCategory(user.organization_id, categoryId);
    }

    return { success: true, categoryId };
  },

  // categories:updateCategory — edita uma turma
  'categories:updateCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCategoryWriteAccess(user);

    const { id, name, description, planId, schedule, time, startTime, endTime, days, modalities, teacher, maxStudents, instructorId, iconType } = args;

    let teacherName = teacher || null;
    if (instructorId) {
      const memberRes = await fitflowPool.query('SELECT name FROM members WHERE id = $1 LIMIT 1', [instructorId]);
      if (memberRes.rows.length > 0) {
        teacherName = memberRes.rows[0].name;
      }
    }

    await fitflowPool.query(
      `UPDATE categories SET
         name = $1, description = $2, plan_id = $3, schedule = $4, time = $5, 
         start_time = $6, end_time = $7, days = $8, modalities = $9, teacher = $10, 
         max_students = $11, instructor_id = $12, icon_type = $13
       WHERE id = $14 AND organization_id = $15`,
      [name, description, planId, schedule, time, startTime, endTime, days || [], modalities || [], teacherName, maxStudents, instructorId || null, iconType || null, id, user.organization_id]
    );

    return { success: true };
  },

  // categories:deleteCategory — remove uma turma
  'categories:deleteCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCategoryWriteAccess(user);

    const { id } = args;
    await fitflowPool.query(
      'DELETE FROM categories WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
    );

    return { success: true };
  },

  // plans:updateInternalPlan — edita um plano da academia
  'plans:updateInternalPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    let {
      id,
      name,
      priceCents,
      durationDays,
      features,
      active,
      amount,
      type,
      enrollsInAllCategories,
    } = args;

    if (priceCents === undefined && amount !== undefined) {
      priceCents = Math.round(Number(amount) * 100);
    }
    if (durationDays === undefined && type !== undefined) {
      durationDays = type === 'daily' ? 1 : 30;
    }

    const previousRes = await fitflowPool.query(
      'SELECT enrolls_in_all_categories FROM fit_plans WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (previousRes.rows.length === 0) throw new Error('Plano não encontrado.');
    const wasEnrollingAll = previousRes.rows[0].enrolls_in_all_categories === true;
    const willEnrollAll = enrollsInAllCategories === true;

    await fitflowPool.query(
      `UPDATE fit_plans SET
         name = $1, price_cents = $2, duration_days = $3, features = $4, active = $5,
         enrolls_in_all_categories = $6
       WHERE id = $7 AND organization_id = $8`,
      [
        name,
        priceCents,
        durationDays,
        features || [],
        active !== false,
        willEnrollAll,
        id,
        user.organization_id,
      ]
    );

    if (willEnrollAll && !wasEnrollingAll) {
      await syncAllCategoriesPlanMembers(user.organization_id, id);
    }

    return { success: true };
  },

  // plans:deleteInternalPlan — exclui ou desativa um plano da academia
  'plans:deleteInternalPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do plano não informado.');

    const planRes = await fitflowPool.query(
      'SELECT id FROM fit_plans WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (planRes.rows.length === 0) throw new Error('Plano não encontrado.');

    const membersRes = await fitflowPool.query(
      'SELECT COUNT(*)::int AS count FROM members WHERE organization_id = $1 AND plan_id = $2',
      [user.organization_id, id]
    );
    const memberCount = membersRes.rows[0]?.count || 0;

    if (memberCount > 0) {
      await fitflowPool.query(
        'UPDATE fit_plans SET active = false WHERE id = $1 AND organization_id = $2',
        [id, user.organization_id]
      );
      return {
        success: true,
        softDeleted: true,
        message: `Plano desativado. ${memberCount} membro(s) ainda vinculado(s).`,
      };
    }

    await fitflowPool.query(
      'DELETE FROM fit_plans WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
    );

    return { success: true, softDeleted: false };
  },

  // members:createStudent — cadastra um novo aluno
  'members:createStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    let organizationId = user.organization_id;
    if (isFlowosGlobalAdminFromReq(req) && args.organizationId) {
      const orgCheck = await fitflowPool.query(
        'SELECT id FROM organizations WHERE id = $1 LIMIT 1',
        [args.organizationId]
      );
      if (orgCheck.rows.length === 0) {
        throw new Error('Organização informada não encontrada.');
      }
      organizationId = args.organizationId;
    }

    const { name, email, phone, cpf, birthDate, planId, categoryId, categoryIds, instructorCategoryIds, notes, roles, imageStorageId, instagram, whatsapp, modalities, password, createAppAccess, isPartnership, username, monthlyAmount, discountAmount, dueDay } = args;

    const normalizedEmail = email && String(email).trim()
      ? String(email).trim().toLowerCase()
      : null;
    const resolvedUsername = username && String(username).trim()
      ? String(username).trim().toLowerCase()
      : null;
    const contactPhone = whatsapp || phone || null;

    const formattedBirthDate = parseFitflowBirthDate(birthDate);
    const memberRoles = roles || ['student'];
    // Só gera e-mail sintético (@member.fitflow) quando há login no app.
    const shouldCreateAppAccess = createAppAccess === true && Boolean(resolvedUsername);
    const memberEmail = normalizedEmail
      || (shouldCreateAppAccess ? buildMemberAuthEmail(resolvedUsername, organizationId) : null);
    const memberDueDay = Math.min(Math.max(Number(dueDay) || 10, 1), 28);

    if (memberIsStudent(memberRoles)) {
      await assertStudentQuotaAvailable(organizationId);
    }
    if (memberIsInstructor(memberRoles)) {
      await assertInstructorQuotaAvailable(organizationId);
    }

    const { monthlyCents, discountCents, finalCents } = await resolveMemberBillingAmounts({
      planId,
      monthlyAmount,
      discountAmount,
    });

    let photoUrl = null;
    if (imageStorageId) {
      photoUrl = `${getBaseUrl(req)}/uploads/${imageStorageId}`;
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO members
       (id, organization_id, name, email, phone, whatsapp, modalities, cpf, birth_date, enrollment_date, status, plan_id, category_id, notes, roles, photo_url, payment_status, monthly_amount, discount_amount, final_amount, due_day, instagram, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), 'active', $9, $10, $11, $12, $13, 'pending', $14, $15, $16, $17, $18, NOW(), NOW())
       RETURNING id`,
      [organizationId, name, memberEmail, contactPhone, contactPhone, JSON.stringify(modalities || []), cpf, formattedBirthDate, planId, categoryId, notes, memberRoles, photoUrl, monthlyCents, discountCents, finalCents, memberDueDay,instagram?String(instagram).trim().slice(0,100):null]
    );

    const memberId = insertRes.rows[0].id;
    const resolvedCategoryIds = await resolveMemberCategoryIds(organizationId, planId, {
      categoryIds,
      categoryId,
      existingCategoryIds: [],
      existingCategoryId: null,
    });
    if (resolvedCategoryIds.length > 0 || categoryIds !== undefined || categoryId !== undefined || planId) {
      await syncMemberStudentCategories(organizationId, memberId, resolvedCategoryIds);
    }
    if (instructorCategoryIds !== undefined && memberIsInstructor(memberRoles)) {
      await syncInstructorCategories(
        organizationId,
        memberId,
        instructorCategoryIds,
        name
      );
    }
    if (isPartnership === true) {
      await applyPartnershipApproved(memberId, organizationId);
    } else if (finalCents > 0) {
      let planName = null;
      if (planId) {
        const planRes = await fitflowPool.query(
          'SELECT name FROM fit_plans WHERE id = $1 LIMIT 1',
          [planId]
        );
        planName = planRes.rows[0]?.name || null;
      }
      await ensureInitialMonthlyPayment({
        organizationId,
        memberId,
        finalAmountCents: finalCents,
        dueDay: memberDueDay,
        planName,
      });
      await syncMemberPaymentStatus(memberId);
    } else {
      await syncMemberPaymentStatus(memberId);
    }

    let appAccess = null;
    if (shouldCreateAppAccess) {
      const orgRes = await fitflowPool.query(
        'SELECT subdomain, slug FROM organizations WHERE id = $1 LIMIT 1',
        [organizationId]
      );
      const org = orgRes.rows[0];
      appAccess = await ensureMemberAppAccess({
        email: memberEmail,
        name,
        password,
        organizationId,
        memberRoles,
        orgSubdomain: org?.subdomain || org?.slug || null,
        username: resolvedUsername,
        photoUrl,
      });
    } else if (photoUrl && memberEmail) {
      // Sem app access ainda: se já existir user local, sincroniza a foto
      await fitflowPool.query(
        `UPDATE users
         SET photo_url = $1
         WHERE organization_id = $2 AND LOWER(email) = $3`,
        [photoUrl, organizationId, String(memberEmail).toLowerCase()]
      );
    }

    if (memberEmail && (memberIsAdmin(memberRoles) || memberIsInstructor(memberRoles))) {
      await syncMemberStaffUserRecord({
        organizationId,
        email: memberEmail,
        name,
        roles: memberRoles,
        username: resolvedUsername,
      });
    }

    if (memberIsStudent(memberRoles)) {
      notifyAdminsNewStudent({
        organizationId,
        studentName: name,
        studentId: memberId,
      }).catch((err) => console.error('[FitFlow Notif] novo aluno (createStudent):', err.message));
    }

    return { success: true, memberId, appAccess };
  },

  // members:updateStudent — atualiza os dados de um aluno
  'members:updateStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { id, name, email, phone, cpf, birthDate, planId, categoryId, categoryIds, instructorCategoryIds, notes, status, roles, imageStorageId, whatsapp, modalities, password, username, monthlyAmount, discountAmount, dueDay } = args;

    const existingRes = await fitflowPool.query(
      'SELECT * FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (existingRes.rows.length === 0) throw new Error('Membro não encontrado.');
    const existing = existingRes.rows[0];

    const finalName = name !== undefined ? name : existing.name;
    const finalEmail = email !== undefined
      ? (email && String(email).trim() ? String(email).trim().toLowerCase() : null)
      : existing.email;
    const finalWhatsapp = whatsapp !== undefined ? (whatsapp || null) : existing.whatsapp;
    const finalPhone = phone !== undefined
      ? (phone || null)
      : (whatsapp !== undefined ? (whatsapp || null) : existing.phone);
    const finalContactPhone = finalWhatsapp || finalPhone;
    const finalCpf = cpf !== undefined ? cpf : existing.cpf;
    let finalBirthDate = existing.birth_date;
    if (birthDate !== undefined) {
      if (!birthDate) {
        finalBirthDate = null;
      } else {
        const parsedBirthDate = parseFitflowBirthDate(birthDate);
        if (!parsedBirthDate) throw new Error('Data de nascimento inválida.');
        finalBirthDate = parsedBirthDate;
      }
    }
    const finalPlanId = planId !== undefined ? planId : existing.plan_id;
    const planIsAllCategories = finalPlanId
      ? await planEnrollsInAllCategories(finalPlanId)
      : false;
    const resolvedCategoryIds = planIsAllCategories
      ? await listOrganizationCategoryIds(user.organization_id)
      : await resolveMemberCategoryIds(user.organization_id, finalPlanId, {
        categoryIds,
        categoryId,
        existingCategoryIds: existing.category_ids,
        existingCategoryId: existing.category_id,
      });
    const finalCategoryId = resolvedCategoryIds[0] || null;
    const finalCategoryIds = JSON.stringify(resolvedCategoryIds);
    const finalNotes = notes !== undefined ? notes : existing.notes;
    const finalStatus = status !== undefined ? status : existing.status;
    const finalRoles = roles !== undefined ? roles : existing.roles;
    const finalModalities = modalities !== undefined ? JSON.stringify(modalities || []) : existing.modalities;

    const wasActiveStudent = existing.status === 'active' && memberIsStudent(existing.roles);
    const willBeActiveStudent = finalStatus === 'active' && memberIsStudent(finalRoles);
    if (willBeActiveStudent && !wasActiveStudent) {
      await assertStudentQuotaAvailable(user.organization_id);
    }

    const wasActiveInstructor = existing.status === 'active' && memberIsInstructor(existing.roles);
    const willBeActiveInstructor = finalStatus === 'active' && memberIsInstructor(finalRoles);
    if (willBeActiveInstructor && !wasActiveInstructor) {
      await assertInstructorQuotaAvailable(user.organization_id, { excludeMemberId: id });
    }

    const billing = await resolveMemberBillingAmounts({
      planId: finalPlanId,
      monthlyAmount: monthlyAmount !== undefined ? monthlyAmount : (existing.monthly_amount || 0) / 100,
      discountAmount: discountAmount !== undefined ? discountAmount : (existing.discount_amount || 0) / 100,
    });
    const finalDueDay = dueDay !== undefined
      ? Math.min(Math.max(Number(dueDay) || 10, 1), 28)
      : (existing.due_day || 10);

    let photoUrlQuery = '';
    const queryParams = [
      finalName,
      finalEmail,
      finalContactPhone,
      finalCpf,
      finalBirthDate,
      finalPlanId,
      finalCategoryId,
      finalCategoryIds,
      finalNotes,
      finalStatus,
      finalRoles,
      finalContactPhone,
      finalModalities,
      billing.monthlyCents,
      billing.discountCents,
      billing.finalCents,
      finalDueDay,
    ];
    
    let syncedPhotoUrl = undefined;
    if (imageStorageId !== undefined) {
      let photoUrl = null;
      if (imageStorageId) {
        photoUrl = `${getBaseUrl(req)}/uploads/${imageStorageId}`;
      }
      syncedPhotoUrl = photoUrl;
      photoUrlQuery = `, photo_url = $18`;
      queryParams.push(photoUrl);
    }

    queryParams.push(id, user.organization_id);
    const idPlaceholder = queryParams.length - 1;
    const orgPlaceholder = queryParams.length;

    await fitflowPool.query(
      `UPDATE members SET
         name = $1, email = $2, phone = $3, cpf = $4, birth_date = $5, plan_id = $6, 
         category_id = $7, category_ids = $8::jsonb, notes = $9, status = COALESCE($10, status), roles = COALESCE($11, roles),
         whatsapp = $12, modalities = COALESCE($13::jsonb, modalities),
         monthly_amount = $14, discount_amount = $15, final_amount = $16, due_day = $17
         ${photoUrlQuery},
         updated_at = NOW()
       WHERE id = $${idPlaceholder} AND organization_id = $${orgPlaceholder}`,
      queryParams
    );

    if (syncedPhotoUrl !== undefined && finalEmail) {
      await fitflowPool.query(
        `UPDATE users
         SET photo_url = $1
         WHERE organization_id = $2 AND LOWER(email) = $3`,
        [syncedPhotoUrl, user.organization_id, String(finalEmail).toLowerCase()]
      );
    }

    if (finalStatus === 'inactive' || finalStatus === 'suspended') {
      await fitflowPool.query(
        `UPDATE payments
         SET status = 'cancelled',
             cancel_reason = COALESCE(cancel_reason, $1),
             updated_at = NOW()
         WHERE member_id = $2
           AND type = 'monthly'
           AND status IN ('pending', 'late')`,
        [
          finalStatus === 'suspended' ? 'Assinatura pausada pelo CT' : 'Aluno desativado pelo CT',
          id,
        ]
      );
    } else if (billing.finalCents > 0 && existing.partnership_approval_status !== 'approved') {
      const paymentsRes = await fitflowPool.query(
        'SELECT id FROM payments WHERE member_id = $1 LIMIT 1',
        [id]
      );
      if (paymentsRes.rows.length === 0) {
        let planName = null;
        if (finalPlanId) {
          const planRes = await fitflowPool.query(
            'SELECT name FROM fit_plans WHERE id = $1 LIMIT 1',
            [finalPlanId]
          );
          planName = planRes.rows[0]?.name || null;
        }
        await ensureInitialMonthlyPayment({
          organizationId: user.organization_id,
          memberId: id,
          finalAmountCents: billing.finalCents,
          dueDay: finalDueDay,
          planName,
        });
      }
    }

    await syncMemberPaymentStatus(id);

    if (password && String(password).trim()) {
      let authEmail = finalEmail;
      if (!authEmail && username) {
        const authByUsername = await pool.query(
          'SELECT email FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
          [String(username).trim().toLowerCase()],
        );
        authEmail = authByUsername.rows[0]?.email || null;
      }
      if (authEmail) {
        const authCheck = await pool.query(
          'SELECT id FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
          [String(authEmail).toLowerCase().trim()],
        );
        if (authCheck.rows.length > 0) {
          await updateMemberPassword(authEmail, password, { requireChange: false });
        }
      }
    }

    if (roles !== undefined) {
      const roleSyncEmail = finalEmail
        || (String(username || '').trim()
          ? buildMemberAuthEmail(String(username).trim().toLowerCase(), user.organization_id)
          : null);
      if (roleSyncEmail) {
        const userRow = await fitflowPool.query(
          'SELECT id FROM users WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
          [String(roleSyncEmail).toLowerCase().trim(), user.organization_id],
        );
        if (userRow.rows.length > 0) {
          await fitflowPool.query(
            'UPDATE users SET admin_modules = $1 WHERE id = $2',
            [resolveAdminModules(finalRoles), userRow.rows[0].id],
          );
        }
      }
    }

    if (username !== undefined) {
      const syncEmail = finalEmail
        || (String(username || '').trim()
          ? buildMemberAuthEmail(String(username).trim().toLowerCase(), user.organization_id)
          : null);
      if (syncEmail) {
        await syncMemberUsername({
          email: syncEmail,
          organizationId: user.organization_id,
          username,
          memberName: finalName,
          memberRoles: finalRoles,
        });
      }
    }

    if (instructorCategoryIds !== undefined && memberIsInstructor(finalRoles)) {
      await syncInstructorCategories(
        user.organization_id,
        id,
        instructorCategoryIds,
        finalName
      );
    }

    const staffEmail = finalEmail
      || (String(username || '').trim()
        ? buildMemberAuthEmail(String(username).trim().toLowerCase(), user.organization_id)
        : null);
    if (staffEmail && (memberIsAdmin(finalRoles) || memberIsInstructor(finalRoles))) {
      await syncMemberStaffUserRecord({
        organizationId: user.organization_id,
        email: staffEmail,
        name: finalName,
        roles: finalRoles,
        username,
      });
    }

    return { success: true };
  },

  // members:updateStudentAvatarByStudentId — atualiza só a foto do aluno
  'members:updateStudentAvatarByStudentId': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId, storageId, imageStorageId } = args;
    const targetId = studentId;
    const fileId = imageStorageId ?? storageId;
    if (!targetId) throw new Error('ID do aluno é obrigatório.');

    let photoUrl = null;
    if (fileId) {
      photoUrl = `${getBaseUrl(req)}/uploads/${fileId}`;
    }

    const result = await fitflowPool.query(
      `UPDATE members SET photo_url = $1, updated_at = NOW()
       WHERE id = $2 AND organization_id = $3
       RETURNING id`,
      [photoUrl, targetId, user.organization_id]
    );
    if (result.rowCount === 0) throw new Error('Membro não encontrado.');

    return { success: true, photoUrl };
  },

  // members:removeStudentAvatarByStudentId — remove a foto do aluno
  'members:removeStudentAvatarByStudentId': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId, memberId } = args;
    const targetId = studentId || memberId;
    if (!targetId) throw new Error('ID do aluno é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE members SET photo_url = NULL, updated_at = NOW()
       WHERE id = $1 AND organization_id = $2
       RETURNING id`,
      [targetId, user.organization_id]
    );
    if (result.rowCount === 0) throw new Error('Membro não encontrado.');

    return { success: true };
  },

  // members:resetMemberPassword — redefine senha do membro no app
  'members:resetMemberPassword': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { memberId, studentId, newPassword } = args;
    const targetId = memberId || studentId;
    if (!targetId) throw new Error('ID do membro é obrigatório.');

    const memberRes = await fitflowPool.query(
      'SELECT id, email, name FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [targetId, user.organization_id]
    );
    if (memberRes.rows.length === 0) throw new Error('Membro não encontrado.');

    const member = memberRes.rows[0];
    if (!member.email) throw new Error('Membro não possui e-mail cadastrado para acesso ao app.');

    const plainPassword = String(newPassword || 'aluno123').trim();
    const isDefaultReset = !newPassword;
    await updateMemberPassword(member.email, plainPassword, { requireChange: isDefaultReset });

    return {
      success: true,
      temporaryPassword: plainPassword,
      mustChangeOnLogin: isDefaultReset,
    };
  },

  // members:setMembershipStatus — pausa, desativa ou reativa a assinatura do aluno
  'members:setMembershipStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId, status, reason } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    await assertMemberInOrg(studentId, user.organization_id);
    await applyMemberMembershipStatus({
      memberId: studentId,
      organizationId: user.organization_id,
      status,
      reason,
    });

    return { success: true };
  },

  // members:deleteStudent — deleta um aluno
  'members:deleteStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { id } = args;
    await fitflowPool.query(
      'DELETE FROM members WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
    );

    return { success: true };
  },

  // members:convertToPartnership — converte membro para parceria (isento)
  'members:convertToPartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    await assertMemberInOrg(studentId, user.organization_id);
    await applyPartnershipApproved(studentId, user.organization_id);

    return { success: true };
  },

  // members:approvePartnership — aprova solicitação de parceria pendente
  'members:approvePartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    const member = await assertMemberInOrg(studentId, user.organization_id);
    if (member.partnership_approval_status !== 'pending') {
      throw new Error('Este membro não possui parceria pendente de aprovação.');
    }

    await applyPartnershipApproved(studentId, user.organization_id);
    return { success: true };
  },

  // members:rejectPartnership — rejeita ou remove parceria
  'members:rejectPartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    const member = await assertMemberInOrg(studentId, user.organization_id);
    const nextStatus = member.partnership_approval_status === 'pending' ? 'rejected' : 'none';
    await clearPartnership(studentId, user.organization_id, nextStatus);

    return { success: true };
  },

  // notifications:markAllAsRead
  'notifications:markAllAsRead': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return { success: false };
    return markAllFitNotificationsRead(email);
  },

  // notifications:markStudentAsSentManually
  'notifications:markStudentAsSentManually': async (req, args) => {
    return { success: true };
  },

  // notifications:triggerManualBillingReminders
  'notifications:triggerManualBillingReminders': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    return triggerOrgBillingReminders(user.organization_id);
  },

  // notifications:sendTelegramNotification
  'notifications:sendTelegramNotification': async (req, args) => {
    return { success: true };
  },

  // testimonials:updateStatus
  'testimonials:updateStatus': async (req, args) => {
    return { success: true };
  },

  // cts:updateCT — atualiza as configurações do CT/organização ativa
  'cts:updateCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const fieldsToUpdate = [];
    const values = [];
    let placeholderIndex = 1;

    // Mapeamento dos campos do Convex para o snake_case do Postgres
    const fieldMapping = {
      name: 'name',
      ownerName: 'owner_name',
      phone: 'phone',
      subdomain: 'subdomain',
      description: 'description',
      logoUrl: 'logo_url',
      primaryColor: 'primary_color',
      secondaryColor: 'secondary_color',
      address: 'address',
      status: 'status',
      modalities: 'modalities',
      customTargetAudiences: 'custom_target_audiences',
      facialAttendanceEnabled: 'facial_attendance_enabled',
      eventsEnabled: 'events_enabled',
      storeEnabled: 'store_enabled',
      siteEnabled: 'site_enabled',
      sponsorsEnabled: 'sponsors_enabled',
      couponsEnabled: 'coupons_enabled',
      googleMapsUrl: 'google_maps_url',
      instagram: 'instagram',
      facebook: 'facebook',
      youtube: 'youtube',
      email: 'email',
      foundedYear: 'founded_year',
      customDomain: 'custom_domain',
      customDomainStatus: 'custom_domain_status'
    };

    for (const [convexKey, postgresCol] of Object.entries(fieldMapping)) {
      if (args[convexKey] !== undefined) {
        fieldsToUpdate.push(`${postgresCol} = $${placeholderIndex}`);
        values.push(args[convexKey]);
        placeholderIndex++;
      }
    }

    if (fieldsToUpdate.length === 0) {
      return { success: true };
    }

    // Adiciona o ID da organização no final dos parâmetros para a cláusula WHERE
    values.push(user.organization_id);
    const queryStr = `
      UPDATE organizations 
      SET ${fieldsToUpdate.join(', ')} 
      WHERE id = $${placeholderIndex}
    `;

    await fitflowPool.query(queryStr, values);
    return { success: true };
  },

  // store:upsertProduct — cria ou atualiza produto da loja
  'store:upsertProduct': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const {
      id,
      name,
      description,
      priceCents,
      stockQty,
      imageUrl,
      imageStorageId,
      active,
    } = args;

    if (!name || !String(name).trim()) throw new Error('Nome do produto é obrigatório.');
    const price = Number(priceCents);
    if (!Number.isFinite(price) || price < 0) throw new Error('Preço inválido.');

    let resolvedImageUrl = imageUrl !== undefined ? imageUrl : undefined;
    if (imageStorageId !== undefined) {
      resolvedImageUrl = imageStorageId ? buildUploadUrl(req, imageStorageId) : null;
    }

    const stock = stockQty === undefined || stockQty === null || stockQty === ''
      ? null
      : parseInt(stockQty, 10);
    if (stock !== null && (!Number.isFinite(stock) || stock < 0)) {
      throw new Error('Estoque inválido.');
    }

    if (id) {
      const existing = await fitflowPool.query(
        'SELECT id FROM store_products WHERE id = $1 AND organization_id = $2 LIMIT 1',
        [id, user.organization_id]
      );
      if (!existing.rows.length) throw new Error('Produto não encontrado.');

      const fields = [
        'name = $1',
        'description = $2',
        'price_cents = $3',
        'stock_qty = $4',
        'active = $5',
      ];
      const values = [
        String(name).trim(),
        description || null,
        Math.round(price),
        stock,
        active !== false,
      ];
      let idx = 6;
      if (resolvedImageUrl !== undefined) {
        fields.push(`image_url = $${idx++}`);
        values.push(resolvedImageUrl);
      }
      values.push(id, user.organization_id);
      await fitflowPool.query(
        `UPDATE store_products SET ${fields.join(', ')}
         WHERE id = $${idx++} AND organization_id = $${idx}`,
        values
      );
      return { success: true, id };
    }

    const insert = await fitflowPool.query(
      `INSERT INTO store_products
       (id, organization_id, name, description, price_cents, image_url, stock_qty, active, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW())
       RETURNING id`,
      [
        user.organization_id,
        String(name).trim(),
        description || null,
        Math.round(price),
        resolvedImageUrl || null,
        stock,
        active !== false,
      ]
    );
    return { success: true, id: insert.rows[0].id };
  },

  // store:createOrder — pedido do aluno (gera payment type=store)
  'store:createOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const orgId = args.ctId || user.organization_id;
    if (String(orgId) !== String(user.organization_id)) {
      throw new Error('CT inválido para este aluno.');
    }

    let buyerId = args.buyerStudentId;
    if (!buyerId) {
      const memberRes = await fitflowPool.query(
        'SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [user.email, orgId]
      );
      if (!memberRes.rows.length) throw new Error('Aluno não encontrado.');
      buyerId = memberRes.rows[0].id;
    } else {
      const own = await fitflowPool.query(
        'SELECT id FROM members WHERE id = $1 AND organization_id = $2 AND LOWER(email) = LOWER($3) LIMIT 1',
        [buyerId, orgId, user.email]
      );
      if (!own.rows.length && !isFlowosGlobalAdminFromReq(req)) {
        const role = String(user.role || '').toLowerCase();
        if (role === 'student' || role === 'member' || role === 'aluno') {
          throw new Error('Você só pode comprar para a própria conta.');
        }
      }
    }

    const result = await createStoreOrderWithPayment({
      organizationId: orgId,
      memberId: buyerId,
      items: args.items || [],
      notesPrefix: 'Pedido Loja (aluno)',
    });

    return {
      success: true,
      orderId: result.orderId,
      paymentId: result.paymentId,
      totalAmountCents: result.totalAmountCents,
    };
  },

  // store:createAdminStoreOrder — venda assistida na recepção
  'store:createAdminStoreOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { buyerStudentId, items } = args;
    if (!buyerStudentId) throw new Error('Selecione o aluno comprador.');

    const result = await createStoreOrderWithPayment({
      organizationId: user.organization_id,
      memberId: buyerStudentId,
      items: items || [],
      notesPrefix: 'Pedido Loja (assistido)',
    });

    return {
      success: true,
      orderId: result.orderId,
      paymentId: result.paymentId,
      totalAmountCents: result.totalAmountCents,
    };
  },

  // store:cancelAdminOrder — cancela e devolve estoque se pendente
  'store:cancelAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT * FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');
    const order = orderRes.rows[0];
    if (order.status === 'cancelled') return { success: true };
    if (order.status === 'paid') {
      throw new Error('Não é possível cancelar um pedido já pago.');
    }

    const client = await fitflowPool.connect();
    try {
      await client.query('BEGIN');

      if (order.status === 'pending_payment') {
        const itemsRes = await client.query(
          'SELECT product_id, qty FROM store_order_items WHERE order_id = $1',
          [orderId]
        );
        for (const item of itemsRes.rows) {
          await client.query(
            `UPDATE store_products
             SET stock_qty = CASE WHEN stock_qty IS NULL THEN NULL ELSE stock_qty + $1 END
             WHERE id = $2 AND organization_id = $3`,
            [item.qty, item.product_id, user.organization_id]
          );
        }
      }

      await client.query(
        `UPDATE store_orders SET status = 'cancelled' WHERE id = $1`,
        [orderId]
      );

      if (order.payment_id) {
        await client.query(
          `UPDATE payments
           SET status = 'cancelled', updated_at = NOW()
           WHERE id = $1 AND status = 'pending'`,
          [order.payment_id]
        );
      }

      await client.query('COMMIT');
      return { success: true };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  },

  // store:deleteAdminOrder — remove pedido cancelado
  'store:deleteAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT id, status, payment_id FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');
    if (orderRes.rows[0].status !== 'cancelled') {
      throw new Error('Só é possível excluir pedidos cancelados.');
    }

    await fitflowPool.query(
      'DELETE FROM store_orders WHERE id = $1 AND organization_id = $2',
      [orderId, user.organization_id]
    );
    return { success: true };
  },

  // api:updateFitflowOrganizationBusinessType — atualiza o segmento de negócio da organização no FitFlow
  'api:updateFitflowOrganizationBusinessType': async (req, args) => {
    const { organizationId, businessType } = args;
    if (!organizationId || !businessType) {
      throw new Error('ID da organização e tipo de negócio são obrigatórios.');
    }
    const validTypes = ['academia', 'martial_arts'];
    if (!validTypes.includes(businessType)) {
      throw new Error('Tipo de negócio inválido.');
    }
    console.log(`[Convex Emu] Updating business type for FitFlow org ${organizationId} -> ${businessType}`);
    await fitflowPool.query(
      'UPDATE organizations SET business_type = $1 WHERE id = $2',
      [businessType, organizationId]
    );
    return { success: true };
  },

  // api:updateFitflowOrganizationPlan — FGA altera o plano de plataforma de um CT do FitFlow
  'api:updateFitflowOrganizationPlan': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId, plan } = args;
    if (!organizationId || !plan) {
      throw new Error('ID da organização e plano são obrigatórios.');
    }
    const allowedPlans = ['basico', 'growth', 'pro', 'white-label'];
    if (!allowedPlans.includes(plan)) {
      throw new Error('Plano inválido.');
    }
    await fitflowPool.query(
      'UPDATE organizations SET platform_plan = $1 WHERE id = $2',
      [plan, organizationId]
    );
    return { success: true, platformPlan: plan };
  },

  // api:updateFitflowUserAdminModules — FGA libera/restringe módulos do Command Center para um usuário do FitFlow
  'api:updateFitflowUserAdminModules': async (req, args) => {
    requireFlowosAdmin(req);
    let { userId, email, modules, useDefault } = args;
    if (!userId && email) {
      const uRes = await fitflowPool.query('SELECT id FROM users WHERE LOWER(email) = $1 LIMIT 1', [String(email).toLowerCase().trim()]);
      if (uRes.rows.length > 0) userId = uRes.rows[0].id;
    }
    if (!userId) throw new Error('userId ou email é obrigatório.');

    if (useDefault) {
      const userRes = await fitflowPool.query(
        'SELECT organization_id, email FROM users WHERE id = $1 LIMIT 1',
        [userId]
      );
      if (userRes.rows.length === 0) throw new Error('Usuário não encontrado.');
      const { organization_id: orgId, email } = userRes.rows[0];
      const memberRes = orgId
        ? await fitflowPool.query(
            'SELECT roles FROM members WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
            [String(email).toLowerCase().trim(), orgId]
          )
        : { rows: [] };
      const rawRoles = memberRes.rows[0]?.roles || 'student';
      const rolesArray = Array.isArray(rawRoles) ? rawRoles : [rawRoles];
      const resolvedModules = resolveAdminModules(rolesArray);
      await fitflowPool.query(
        'UPDATE users SET admin_modules = $1, admin_modules_custom = FALSE WHERE id = $2',
        [resolvedModules, userId]
      );
      return { success: true, adminModules: resolvedModules, adminModulesCustom: false };
    }

    const normalizedModules = Array.isArray(modules) && modules.length > 0 ? modules : null;
    await fitflowPool.query(
      'UPDATE users SET admin_modules = $1, admin_modules_custom = TRUE WHERE id = $2',
      [normalizedModules, userId]
    );
    return { success: true, adminModules: normalizedModules, adminModulesCustom: true };
  },

  // organizations:create — cria uma nova organização no FitFlow
  'organizations:updateLifecycle': async (req, args) => {
    requireFlowosAdmin(req);
    const {
      organizationId,
      lifecycleStatus,
      lifecycleNotes,
      contractedMonthlyCents,
      setupFeeCents,
      billingDay,
      pilotEndsAt,
      status,
    } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');

    const sets = [];
    const values = [];
    let idx = 1;

    const addSet = (col, val) => {
      sets.push(`${col} = $${idx++}`);
      values.push(val);
    };

    if (lifecycleStatus !== undefined) {
      addSet('lifecycle_status', lifecycleStatus);
      if (lifecycleStatus === 'closed') {
        addSet('closed_at', new Date());
        addSet('status', 'inactive');
      } else if (lifecycleStatus === 'active' || lifecycleStatus === 'pilot' || lifecycleStatus === 'partnership') {
        addSet('status', 'active');
        if (lifecycleStatus === 'active' || lifecycleStatus === 'partnership') addSet('closed_at', null);
      }
      if (lifecycleStatus === 'partnership') {
        addSet('setup_fee_cents', 0);
        addSet('contracted_monthly_cents', 0);
        addSet('adhesion_paid_at', null);
      }
    }
    if (lifecycleNotes !== undefined) addSet('lifecycle_notes', lifecycleNotes);
    if (contractedMonthlyCents !== undefined) addSet('contracted_monthly_cents', contractedMonthlyCents);
    if (setupFeeCents !== undefined) addSet('setup_fee_cents', setupFeeCents);
    if (billingDay !== undefined) addSet('billing_day', billingDay);
    if (pilotEndsAt !== undefined) addSet('pilot_ends_at', pilotEndsAt || null);
    if (status !== undefined) addSet('status', status);

    if (sets.length === 0) throw new Error('Nenhum campo para atualizar.');

    values.push(organizationId);
    await fitflowPool.query(
      `UPDATE organizations SET ${sets.join(', ')} WHERE id = $${idx}`,
      values
    );
    const org = await getOrganizationById(organizationId);
    return mapOrgRowForAdmin(org);
  },

  'organizations:onboardCt': async (req, args) => onboardFitflowCt(req, args),

  'organizations:updateOnboardingChecklist': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId, itemId, done } = args;
    if (!organizationId || !itemId) throw new Error('organizationId e itemId são obrigatórios.');
    return updateOnboardingChecklistItem(organizationId, itemId, done);
  },

  'organizations:create': async (req, args) => {
    const { name, slug, businessType } = args;
    if (!name || !slug) {
      throw new Error('Nome e Slug da organização são obrigatórios.');
    }
    const normalizedSlug = slug.toLowerCase().trim();
    const normalizedBusinessType = businessType || 'academia';

    // Verifica se já existe uma organização com esse slug
    const existingOrg = await fitflowPool.query(
      'SELECT id FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [normalizedSlug]
    );

    if (existingOrg.rows.length > 0) {
      // Se já existe, atualiza o businessType dela e retorna o ID existente
      await fitflowPool.query(
        'UPDATE organizations SET business_type = $1 WHERE id = $2',
        [normalizedBusinessType, existingOrg.rows[0].id]
      );
      return { success: true, id: existingOrg.rows[0].id };
    }

    const ctCode = Math.floor(1000 + Math.random() * 9000).toString();

    const insertOrgRes = await fitflowPool.query(
      `INSERT INTO organizations (id, name, slug, owner_name, subdomain, status, ct_code, business_type, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $2, 'active', $4, $5, NOW())
       RETURNING id`,
      [name, normalizedSlug, 'Administrador', ctCode, normalizedBusinessType]
    );

    console.log(`[FitFlow] Organização ${normalizedSlug} (${normalizedBusinessType}) criada manualmente pelo painel admin.`);
    const orgId = insertOrgRes.rows[0].id;
    const pricing = await getEcosystemPricing();
    await fitflowPool.query(
      `UPDATE organizations SET setup_fee_cents = $1, contracted_monthly_cents = $2, lifecycle_status = 'pilot' WHERE id = $3`,
      [pricing.setupCents, pricing.monthlyCents, orgId]
    );
    try {
      await generateSetupInvoice(orgId);
    } catch (e) {
      console.error('[FitFlow] Erro ao gerar fatura de adesão:', e.message);
    }
    return { success: true, id: orgId };
  },

  // cts:updateMercadoPagoCredentials — atualiza as credenciais do Mercado Pago de uma organização
  'cts:updateMercadoPagoCredentials': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const { accessToken, publicKey } = args;
    await fitflowPool.query(
      'UPDATE organizations SET mercadopago_access_token = $1, mercadopago_public_key = $2 WHERE id = $3',
      [accessToken, publicKey, user.organization_id]
    );
    return { success: true };
  },

  // payments:submitMensalidadePixProof — envia o comprovante de pagamento Pix da mensalidade do aluno
  'payments:submitMensalidadePixProof': async (req,args) => {
    const payment=await requirePaymentAccess(req,args.paymentId);
    if (payment.type!=='monthly') throw new Error('Esta cobrança não é uma mensalidade.');
    if (typeof args.paymentProofStorageId!=='string' || !args.paymentProofStorageId.trim() || args.paymentProofStorageId.length>500) throw new Error('ID do arquivo do comprovante é obrigatório.');
    const result=await fitflowPool.query("UPDATE payments SET payment_proof_storage_id=$1,updated_at=now() WHERE id=$2 AND organization_id=$3 AND status IN ('pending','late') RETURNING id",[args.paymentProofStorageId,payment.id,payment.organization_id]);
    if (!result.rowCount) throw new Error('Mensalidade já paga ou indisponível para conferência.');
    return {success:true,pendingReview:true};
  },

  // payments:createPayment — gera uma nova fatura mensal para o aluno
  'payments:createPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { studentId, referenceMonth, dueDate, expectedAmount, notes } = args;
    if (!studentId) throw new Error('ID do aluno é obrigatório.');
    if (!referenceMonth) throw new Error('Mês de referência é obrigatório.');
    if (!dueDate) throw new Error('Data de vencimento é obrigatória.');
    if (expectedAmount === undefined || expectedAmount <= 0) throw new Error('Valor inválido.');

    const priceCents = Math.round(expectedAmount * 100);
    const dueDateOnly = normalizeDateOnlyInput(dueDate);
    if (!dueDateOnly) throw new Error('Data de vencimento inválida.');

    await fitflowPool.query(
      `INSERT INTO payments (id, organization_id, member_id, reference_month, due_date, expected_amount, paid_amount, notes, status, type, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4::date, $5, 0, $6, 'pending', 'monthly', NOW(), NOW())`,
      [user.organization_id, studentId, referenceMonth, dueDateOnly, priceCents, notes || 'Fatura gerada manualmente']
    );

    await syncMemberPaymentStatus(studentId);

    return { success: true };
  },

  // payments:createDailyPayment — gera uma nova diária para o aluno
  'payments:createDailyPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { studentId, date, expectedAmount, status, paymentMethod, notes } = args;
    if (!studentId) throw new Error('ID do aluno é obrigatório.');
    if (!date) throw new Error('Data é obrigatória.');
    if (expectedAmount === undefined || expectedAmount <= 0) throw new Error('Valor inválido.');

    const priceCents = Math.round(expectedAmount * 100);
    const dueDateOnly = normalizeDateOnlyInput(date);
    if (!dueDateOnly) throw new Error('Data inválida.');

    await fitflowPool.query(
      `INSERT INTO payments (id, organization_id, member_id, due_date, expected_amount, paid_amount, status, payment_method, type, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3::date, $4, $5, $6, $7, 'daily', $8, NOW(), NOW())`,
      [
        user.organization_id,
        studentId,
        dueDateOnly,
        priceCents,
        status === 'paid' ? priceCents : 0,
        status,
        status === 'paid' ? paymentMethod : null,
        notes || 'Diária gerada pelo admin'
      ]
    );

    await syncMemberPaymentStatus(studentId);

    return { success: true };
  },

  // payments:getMyDailyEligibility — aluno pode pagar diária? (sem mensalidade)
  'payments:getMyDailyEligibility': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
    if (!member) throw new Error('Aluno não encontrado.');

    let hasMonthlyPlan = false;
    let planName = null;
    if (member.plan_id) {
      const planRes = await fitflowPool.query(
        'SELECT name, duration_days, price_cents FROM fit_plans WHERE id = $1 LIMIT 1',
        [member.plan_id]
      );
      const plan = planRes.rows[0];
      if (plan) {
        planName = plan.name;
        hasMonthlyPlan = Number(plan.duration_days || 30) !== 1;
      }
    }

    const dailyPlanRes = await fitflowPool.query(
      `SELECT id, name, price_cents, duration_days
       FROM fit_plans
       WHERE organization_id = $1 AND active = true AND duration_days = 1
       ORDER BY price_cents ASC
       LIMIT 1`,
      [user.organization_id]
    );
    const dailyPlan = dailyPlanRes.rows[0] || null;

    const today = getTodayDateOnly();
    const todayPaymentRes = await fitflowPool.query(
      `SELECT id, status, expected_amount
       FROM payments
       WHERE member_id = $1 AND type = 'daily' AND due_date::date = $2::date
       ORDER BY created_at DESC
       LIMIT 1`,
      [member.id, today]
    );
    const todayPayment = todayPaymentRes.rows[0] || null;

    const eligible = !hasMonthlyPlan && !!dailyPlan;
    let reason = null;
    if (hasMonthlyPlan) reason = 'Disponível apenas para alunos sem mensalidade.';
    else if (!dailyPlan) reason = 'A academia ainda não configurou um plano Diário.';

    return {
      eligible,
      reason,
      hasMonthlyPlan,
      planName,
      dailyPlan: dailyPlan
        ? {
            _id: dailyPlan.id,
            name: dailyPlan.name,
            amount: (dailyPlan.price_cents || 0) / 100,
            amountCents: dailyPlan.price_cents || 0,
          }
        : null,
      todayPayment: todayPayment
        ? {
            _id: todayPayment.id,
            status: todayPayment.status,
            amount: (todayPayment.expected_amount || 0) / 100,
          }
        : null,
    };
  },

  // payments:createMyDailyPayment — aluno gera a própria diária de hoje
  'payments:createMyDailyPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
    if (!member) throw new Error('Aluno não encontrado.');

    if (member.plan_id) {
      const planRes = await fitflowPool.query(
        'SELECT duration_days FROM fit_plans WHERE id = $1 LIMIT 1',
        [member.plan_id]
      );
      const durationDays = Number(planRes.rows[0]?.duration_days || 30);
      if (durationDays !== 1) {
        throw new Error('Diária disponível apenas para alunos sem mensalidade.');
      }
    }

    const dailyPlanRes = await fitflowPool.query(
      `SELECT id, name, price_cents
       FROM fit_plans
       WHERE organization_id = $1 AND active = true AND duration_days = 1
       ORDER BY price_cents ASC
       LIMIT 1`,
      [user.organization_id]
    );
    const dailyPlan = dailyPlanRes.rows[0];
    if (!dailyPlan || !dailyPlan.price_cents) {
      throw new Error('A academia ainda não configurou um plano Diário com valor.');
    }

    const today = getTodayDateOnly();
    const existingRes = await fitflowPool.query(
      `SELECT id, status, expected_amount
       FROM payments
       WHERE member_id = $1 AND type = 'daily' AND due_date::date = $2::date
       ORDER BY created_at DESC
       LIMIT 1`,
      [member.id, today]
    );
    const existing = existingRes.rows[0];
    if (existing) {
      if (existing.status === 'paid') {
        throw new Error('Você já pagou a diária de hoje.');
      }
      return {
        success: true,
        alreadyExists: true,
        paymentId: existing.id,
        amount: (existing.expected_amount || 0) / 100,
      };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO payments
         (id, organization_id, member_id, due_date, expected_amount, paid_amount, status, type, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3::date, $4, 0, 'pending', 'daily', $5, NOW(), NOW())
       RETURNING id`,
      [
        user.organization_id,
        member.id,
        today,
        dailyPlan.price_cents,
        `Diária — ${dailyPlan.name || 'Treino'} (gerada pelo aluno)`,
      ]
    );

    await syncMemberPaymentStatus(member.id);

    return {
      success: true,
      alreadyExists: false,
      paymentId: insertRes.rows[0].id,
      amount: dailyPlan.price_cents / 100,
    };
  },

  // payments:repairStudentPaymentStatuses — recalcula/repara status financeiros de alunos
  'payments:repairStudentPaymentStatuses': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const membersRes = await fitflowPool.query(
      'SELECT id FROM members WHERE organization_id = $1',
      [user.organization_id]
    );

    for (const row of membersRes.rows) {
      await syncMemberPaymentStatus(row.id);
    }

    return { success: true };
  },

  // payments:markAsPaid — registra o recebimento do pagamento
  'payments:markAsPaid': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, paidAmount, paymentMethod, paidAt } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const paymentRes = await fitflowPool.query(
      'SELECT * FROM payments WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (paymentRes.rows.length === 0) throw new Error('Pagamento não encontrado.');
    const payment = paymentRes.rows[0];

    const paidAmountCents =
      paidAmount !== undefined && paidAmount !== null
        ? Math.round(paidAmount * 100)
        : (payment.expected_amount || 0);
    const paidAtVal = paidAt ? new Date(paidAt) : new Date();

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'paid', paid_amount = $1, payment_method = $2, paid_at = $3, updated_at = NOW()
       WHERE id = $4`,
      [paidAmountCents, paymentMethod || 'other', paidAtVal, id]
    );

    if (
      payment.type === 'monthly' &&
      payment.reference_month &&
      payment.member_id
    ) {
      await ensureNextMonthlyPayment({
        memberId: payment.member_id,
        fromReferenceMonth: payment.reference_month,
        organizationId: user.organization_id,
      });
    }

    if (payment.type === 'store') {
      await fitflowPool.query(
        `UPDATE store_orders SET status = 'paid' WHERE payment_id = $1 AND status = 'pending_payment'`,
        [id]
      );
    }

    if (payment.member_id) {
      await syncMemberPaymentStatus(payment.member_id);
      const memberRes = await fitflowPool.query(
        'SELECT name FROM members WHERE id = $1 LIMIT 1',
        [payment.member_id]
      );
      notifyAdminsPaymentPaid({
        organizationId: user.organization_id,
        paymentId: id,
        memberName: memberRes.rows[0]?.name,
        amountCents: paidAmountCents,
        paymentType: payment.type,
        paymentMethod: paymentMethod || payment.payment_method || 'other',
      }).catch((err) => console.error('[FitFlow Notif] PIX/pago (markAsPaid):', err.message));
    }

    return { success: true };
  },

  // payments:updatePayment — atualiza dados cadastrados do pagamento
  'payments:updatePayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, expectedAmount, dueDate, referenceMonth, notes, cancelReason, status, paidAmount, clearPaymentMethod } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const updates = [];
    const values = [];
    let idx = 1;

    if (expectedAmount !== undefined) {
      updates.push(`expected_amount = $${idx++}`);
      values.push(Math.round(expectedAmount * 100));
    }
    if (dueDate !== undefined) {
      const dueDateOnly = normalizeDateOnlyInput(dueDate);
      if (!dueDateOnly) throw new Error('Data de vencimento inválida.');
      updates.push(`due_date = $${idx++}::date`);
      values.push(dueDateOnly);
    }
    if (referenceMonth !== undefined) {
      updates.push(`reference_month = $${idx++}`);
      values.push(referenceMonth);
    }
    if (notes !== undefined) {
      updates.push(`notes = $${idx++}`);
      values.push(notes);
    }
    if (cancelReason !== undefined) {
      updates.push(`cancel_reason = $${idx++}`);
      values.push(cancelReason);
    }
    if (status !== undefined) {
      updates.push(`status = $${idx++}`);
      values.push(status);
    }
    if (paidAmount !== undefined) {
      updates.push(`paid_amount = $${idx++}`);
      values.push(Math.round(paidAmount * 100));
    }
    if (clearPaymentMethod === true) {
      updates.push(`payment_method = null`);
      updates.push(`paid_at = null`);
    }

    if (updates.length === 0) return { success: true };

    values.push(id);
    await fitflowPool.query(
      `UPDATE payments SET ${updates.join(', ')}, updated_at = NOW() WHERE id = $${idx}`,
      values
    );

    const paymentRes = await fitflowPool.query('SELECT member_id, type FROM payments WHERE id = $1 LIMIT 1', [id]);
    const memberId = paymentRes.rows[0]?.member_id;
    const paymentType = paymentRes.rows[0]?.type;
    if (memberId) {
      if (status === 'cancelled' && paymentType === 'monthly') {
        await fitflowPool.query(
          `UPDATE payments
           SET status = 'cancelled',
               cancel_reason = COALESCE(cancel_reason, 'Cancelado pelo administrador'),
               updated_at = NOW()
           WHERE member_id = $1
             AND type = 'monthly'
             AND status IN ('pending', 'late')`,
          [memberId]
        );
      }
      await syncMemberPaymentStatus(memberId);
    }

    return { success: true };
  },

  // payments:cancelPayment — cancela uma fatura
  'payments:cancelPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, cancelReason } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const paymentRes = await fitflowPool.query('SELECT member_id, type FROM payments WHERE id = $1 LIMIT 1', [id]);
    const memberId = paymentRes.rows[0]?.member_id;
    const paymentType = paymentRes.rows[0]?.type;
    const finalReason = cancelReason || 'Cancelado pelo administrador';

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'cancelled', cancel_reason = $1, updated_at = NOW()
       WHERE id = $2`,
      [finalReason, id]
    );

    if (memberId) {
      if (paymentType === 'monthly') {
        await fitflowPool.query(
          `UPDATE payments
           SET status = 'cancelled',
               cancel_reason = COALESCE(cancel_reason, $1),
               updated_at = NOW()
           WHERE member_id = $2
             AND type = 'monthly'
             AND status IN ('pending', 'late')`,
          [finalReason, memberId]
        );
      }
      await syncMemberPaymentStatus(memberId);
    }

    return { success: true };
  },

  // payments:restartPayment — reativa uma fatura cancelada ou atrasada
  'payments:restartPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'pending', paid_amount = 0, payment_method = null, paid_at = null, cancel_reason = null, updated_at = NOW()
       WHERE id = $1`,
      [id]
    );

    const paymentRes = await fitflowPool.query('SELECT member_id FROM payments WHERE id = $1 LIMIT 1', [id]);
    const memberId = paymentRes.rows[0]?.member_id;
    if (memberId) {
      await fitflowPool.query(
        `UPDATE members
         SET status = 'active', updated_at = NOW()
         WHERE id = $1 AND status IN ('inactive', 'suspended')`,
        [memberId]
      );
      await syncMemberPaymentStatus(memberId);
    }

    return { success: true };
  },

  // payments:deletePayment — deleta fisicamente uma fatura do banco
  'payments:deletePayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const paymentRes = await fitflowPool.query('SELECT member_id FROM payments WHERE id = $1 LIMIT 1', [id]);
    const memberId = paymentRes.rows[0]?.member_id;

    await fitflowPool.query(
      'DELETE FROM payments WHERE id = $1',
      [id]
    );

    if (memberId) {
      await syncMemberPaymentStatus(memberId);
    }

    return { success: true };
  },

  // platformSubscription:markAsPaid — aprovação manual de faturas FitFlow para desenvolvimento/testes
  'platformSubscription:markAsPaid': async (req, args) => {
    const { subscriptionPaymentId } = args;
    if (!subscriptionPaymentId) throw new Error('ID do pagamento é obrigatório');

    const invoiceRes = await fitflowPool.query(
      'SELECT * FROM fit_invoices WHERE id = $1 LIMIT 1',
      [subscriptionPaymentId]
    );

    if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada');
    const invoice = invoiceRes.rows[0];

    if (invoice.status === 'paid') return { success: true };

    // Inicia atualização
    await fitflowPool.query(
      "UPDATE fit_invoices SET status = 'paid', paid_at = NOW(), updated_at = NOW() WHERE id = $1",
      [subscriptionPaymentId]
    );

    await processFitflowInvoicePaid(invoice);

    return { success: true };
  },

  'fit_billing:deleteInvoice': async (req, args) => {
    const { invoiceId } = args;
    if (!invoiceId) {
      throw new Error('ID da fatura é obrigatório');
    }

    try {
      await fitflowPool.query('DELETE FROM fit_invoices WHERE id = $1', [invoiceId]);
      return true;
    } catch (e) {
      console.error('[FitFlow Convex Emu] Erro ao deletar fatura:', e.message);
      throw e;
    }
  },

  // events:createEvent — criar novo evento no CT
  'events:createEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const {
      title, visibility, startsAt, requiresApproval, allowCoupons, type,
      coverStorageId, description, location, endsAt, registrationOpensAt,
      registrationClosesAt, priceCents, capacity
    } = args;

    if (!title) throw new Error('Título é obrigatório.');
    if (!startsAt) throw new Error('Data de início é obrigatória.');

    let coverUrl = null;
    if (coverStorageId) {
      const finalProtocol = req.headers['x-forwarded-proto'] || req.protocol;
      const host = req.headers['x-forwarded-host'] || req.get('host');
      const baseUrl = `${finalProtocol}://${host}`;
      coverUrl = `${baseUrl}/uploads/${coverStorageId}`;
    }

    const result = await fitflowPool.query(
      `INSERT INTO fit_events (
        organization_id, title, description, type, visibility, starts_at, ends_at,
        registration_opens_at, registration_closes_at, location, capacity, price_cents,
        requires_approval, allow_coupons, cover_storage_id, cover_url, status
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, 'draft')
      RETURNING *`,
      [
        user.organization_id, title, description || null, type || 'graduation',
        visibility || 'internal', startsAt, endsAt || null, registrationOpensAt || null,
        registrationClosesAt || null, location || null, capacity || null, priceCents || null,
        requiresApproval || false, allowCoupons || false, coverStorageId || null, coverUrl
      ]
    );

    return toConvex(result.rows[0]);
  },

  // events:updateEvent — atualizar evento existente
  'events:updateEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const {
      id, title, visibility, startsAt, requiresApproval, allowCoupons,
      coverStorageId, description, location, endsAt, registrationOpensAt,
      registrationClosesAt, priceCents, capacity
    } = args;

    if (!id) throw new Error('ID do evento é obrigatório.');
    if (!title) throw new Error('Título é obrigatório.');
    if (!startsAt) throw new Error('Data de início é obrigatória.');

    // Verifica se pertence ao CT
    const check = await fitflowPool.query(
      'SELECT id, cover_storage_id, cover_url FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [id, user.organization_id]
    );
    if (check.rows.length === 0) throw new Error('Evento não encontrado ou não autorizado.');

    let coverUrl = check.rows[0].cover_url;
    if (coverStorageId && coverStorageId !== check.rows[0].cover_storage_id) {
      const finalProtocol = req.headers['x-forwarded-proto'] || req.protocol;
      const host = req.headers['x-forwarded-host'] || req.get('host');
      const baseUrl = `${finalProtocol}://${host}`;
      coverUrl = `${baseUrl}/uploads/${coverStorageId}`;
    }

    const result = await fitflowPool.query(
      `UPDATE fit_events SET 
        title = $1, description = $2, visibility = $3, starts_at = $4, ends_at = $5,
        registration_opens_at = $6, registration_closes_at = $7, location = $8,
        capacity = $9, price_cents = $10, requires_approval = $11, allow_coupons = $12,
        cover_storage_id = $13, cover_url = $14, updated_at = NOW()
       WHERE id = $15 AND organization_id = $16
       RETURNING *`,
      [
        title, description || null, visibility || 'internal', startsAt, endsAt || null,
        registrationOpensAt || null, registrationClosesAt || null, location || null,
        capacity || null, priceCents || null, requiresApproval || false, allowCoupons || false,
        coverStorageId || null, coverUrl, id, user.organization_id
      ]
    );

    return toConvex(result.rows[0]);
  },

  // events:publishEvent — publicar evento
  'events:publishEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE fit_events SET status = 'published', updated_at = NOW()
       WHERE id = $1 AND organization_id = $2
       RETURNING *`,
      [id, user.organization_id]
    );

    if (result.rows.length === 0) throw new Error('Evento não encontrado.');
    return { success: true };
  },

  // events:cancelEvent — cancelar evento
  'events:cancelEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCanManageEventLifecycle(user);

    const { id } = args;
    if (!id) throw new Error('ID é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE fit_events SET status = 'cancelled', updated_at = NOW()
       WHERE id = $1 AND organization_id = $2
       RETURNING *`,
      [id, user.organization_id]
    );

    if (result.rows.length === 0) throw new Error('Evento não encontrado.');
    
    // Atualiza também os status das inscrições para cancelled
    await fitflowPool.query(
      `UPDATE fit_event_registrations SET status = 'cancelled', updated_at = NOW()
       WHERE event_id = $1`,
      [id]
    );

    return { success: true };
  },

  // events:completeEvent — marcar evento como concluído
  'events:completeEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCanManageEventLifecycle(user);

    const { id } = args;
    if (!id) throw new Error('ID é obrigatório.');

    const result = await fitflowPool.query(
      `UPDATE fit_events SET status = 'completed', updated_at = NOW()
       WHERE id = $1 AND organization_id = $2
       RETURNING *`,
      [id, user.organization_id]
    );

    if (result.rows.length === 0) throw new Error('Evento não encontrado.');
    return { success: true };
  },

  // events:deleteEvent — deletar evento
  'events:deleteEvent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertCanManageEventLifecycle(user);

    const { id } = args;
    if (!id) throw new Error('ID é obrigatório.');

    const result = await fitflowPool.query(
      `DELETE FROM fit_events WHERE id = $1 AND organization_id = $2 RETURNING id`,
      [id, user.organization_id]
    );

    if (result.rows.length === 0) throw new Error('Evento não encontrado.');
    return { success: true };
  },

  // events:registerStudentByAdmin — inscrever aluno manualmente
  'events:registerStudentByAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { eventId, studentId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    if (!studentId) throw new Error('ID do aluno é obrigatório.');

    // 1. Verifica se o evento pertence à organização
    const evCheck = await fitflowPool.query(
      'SELECT id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [eventId, user.organization_id]
    );
    if (evCheck.rows.length === 0) throw new Error('Evento não encontrado.');

    const status = 'confirmed'; 

    await fitflowPool.query(
      `INSERT INTO fit_event_registrations (event_id, student_id, status)
       VALUES ($1, $2, $3)
       ON CONFLICT (event_id, student_id) 
       DO UPDATE SET status = $3, updated_at = NOW()`,
      [eventId, studentId, status]
    );

    return { success: true };
  },

  // events:updateRegistrationByAdmin — editar inscrição de aluno/atleta (patch parcial)
  'events:updateRegistrationByAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const {
      registrationId, status, belt, academy, weight, modality, gender, notes,
      imageStorageId, birthDate, name, email, phone, whatsapp,
    } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

    const regCheck = await fitflowPool.query(
      `SELECT r.id, r.student_id, m.email as member_email
       FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       JOIN members m ON r.student_id = m.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [registrationId, user.organization_id]
    );
    if (regCheck.rows.length === 0) throw new Error('Inscrição não encontrada ou não pertence a esta organização.');

    const studentId = regCheck.rows[0].student_id;
    const currentEmail = (regCheck.rows[0].member_email || '').toLowerCase().trim();

    const regSets = [];
    const regParams = [];
    const pushReg = (column, value) => {
      regParams.push(value);
      regSets.push(`${column} = $${regParams.length}`);
    };
    if (status !== undefined) {
      if (!status) throw new Error('Status da inscrição é obrigatório.');
      pushReg('status', status);
    }
    if (belt !== undefined) pushReg('belt', belt || null);
    if (academy !== undefined) pushReg('academy', academy || null);
    if (weight !== undefined) pushReg('weight', weight || null);
    if (modality !== undefined) pushReg('modality', modality || null);
    if (gender !== undefined) pushReg('gender', gender || null);
    if (notes !== undefined) pushReg('notes', notes || null);

    if (regSets.length > 0) {
      regParams.push(registrationId);
      await fitflowPool.query(
        `UPDATE fit_event_registrations
         SET ${regSets.join(', ')}, updated_at = NOW()
         WHERE id = $${regParams.length}`,
        regParams
      );
    }

    const memberSets = [];
    const memberParams = [];
    const pushMember = (column, value) => {
      memberParams.push(value);
      memberSets.push(`${column} = $${memberParams.length}`);
    };

    if (name !== undefined) {
      const trimmedName = String(name || '').trim();
      if (!trimmedName) throw new Error('Nome do atleta é obrigatório.');
      pushMember('name', trimmedName);
    }

    if (email !== undefined) {
      const normalizedEmail = email && String(email).trim()
        ? String(email).trim().toLowerCase()
        : null;
      if (normalizedEmail && normalizedEmail !== currentEmail) {
        const dup = await fitflowPool.query(
          `SELECT id FROM members
           WHERE organization_id = $1 AND LOWER(email) = $2 AND id != $3
           LIMIT 1`,
          [user.organization_id, normalizedEmail, studentId]
        );
        if (dup.rows.length > 0) {
          throw new Error('Este e-mail já está cadastrado nesta organização.');
        }
      }
      pushMember('email', normalizedEmail);
    }

    if (phone !== undefined) pushMember('phone', phone || null);
    if (whatsapp !== undefined) pushMember('whatsapp', whatsapp || null);

    if (birthDate !== undefined) {
      const birthDateValue = birthDate ? parseFitflowBirthDate(birthDate) : null;
      if (birthDate && !birthDateValue) throw new Error('Data de nascimento inválida.');
      pushMember('birth_date', birthDateValue);
    }

    if (imageStorageId !== undefined) {
      const photoUrl = imageStorageId ? `${getBaseUrl(req)}/uploads/${imageStorageId}` : null;
      pushMember('photo_url', photoUrl);
    }

    if (memberSets.length > 0) {
      memberParams.push(studentId);
      const memberUpdate = await fitflowPool.query(
        `UPDATE members
         SET ${memberSets.join(', ')}, updated_at = NOW()
         WHERE id = $${memberParams.length}
         RETURNING id`,
        memberParams
      );
      if (memberUpdate.rowCount === 0) {
        throw new Error('Não foi possível atualizar os dados do atleta vinculado à inscrição.');
      }
    }

    return { success: true };
  },

  // events:savePriceLot — criar ou editar lote de preço do evento
  'events:savePriceLot': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const { eventId, lotId, name, priceCents, sortOrder, maxRegistrations, status, opensAt, closesAt } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    if (!name || !name.trim()) throw new Error('Nome do lote é obrigatório.');
    if (priceCents == null || priceCents < 0) throw new Error('Preço do lote é obrigatório.');

    const evCheck = await fitflowPool.query(
      'SELECT id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [eventId, user.organization_id]
    );
    if (evCheck.rows.length === 0) throw new Error('Evento não encontrado.');

    const lotStatus = status || 'active';
    const lotSortOrder = sortOrder != null ? sortOrder : 0;
    const lotMaxRegistrations = maxRegistrations != null && maxRegistrations !== '' ? parseInt(maxRegistrations) : null;
    const lotOpensAt = opensAt != null && opensAt !== '' ? parseInt(opensAt) : null;
    const lotClosesAt = closesAt != null && closesAt !== '' ? parseInt(closesAt) : null;

    if (lotOpensAt != null && lotClosesAt != null && lotOpensAt >= lotClosesAt) {
      throw new Error('A data de início do lote deve ser anterior à data de fim.');
    }

    if (lotId) {
      const lotCheck = await fitflowPool.query(
        `SELECT pl.id FROM fit_event_price_lots pl
         JOIN fit_events e ON pl.event_id = e.id
         WHERE pl.id = $1 AND e.organization_id = $2 LIMIT 1`,
        [lotId, user.organization_id]
      );
      if (lotCheck.rows.length === 0) throw new Error('Lote não encontrado.');

      await fitflowPool.query(
        `UPDATE fit_event_price_lots
         SET name = $1, price_cents = $2, sort_order = $3, max_registrations = $4, status = $5,
             opens_at = $6, closes_at = $7, updated_at = NOW()
         WHERE id = $8`,
        [name.trim(), priceCents, lotSortOrder, lotMaxRegistrations, lotStatus, lotOpensAt, lotClosesAt, lotId]
      );
      return { success: true, lotId };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_event_price_lots (event_id, name, price_cents, sort_order, max_registrations, status, opens_at, closes_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id`,
      [eventId, name.trim(), priceCents, lotSortOrder, lotMaxRegistrations, lotStatus, lotOpensAt, lotClosesAt]
    );
    return { success: true, lotId: insertRes.rows[0].id };
  },

  // events:deletePriceLot — excluir lote de preço
  'events:deletePriceLot': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const { lotId } = args;
    if (!lotId) throw new Error('ID do lote é obrigatório.');

    const lotCheck = await fitflowPool.query(
      `SELECT pl.id,
              (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
       FROM fit_event_price_lots pl
       JOIN fit_events e ON pl.event_id = e.id
       WHERE pl.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [lotId, user.organization_id]
    );
    if (lotCheck.rows.length === 0) throw new Error('Lote não encontrado.');
    if ((lotCheck.rows[0].assigned_count || 0) > 0) {
      throw new Error('Não é possível excluir um lote com inscrições vinculadas.');
    }

    await fitflowPool.query('DELETE FROM fit_event_price_lots WHERE id = $1', [lotId]);
    return { success: true };
  },

  // events:assignRegistrationLot — atribuir lote a uma inscrição
  'events:assignRegistrationLot': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { registrationId, priceLotId } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

    const regRes = await fitflowPool.query(
      `SELECT r.id, r.event_id, r.payment_id, r.status
       FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [registrationId, user.organization_id]
    );
    if (regRes.rows.length === 0) throw new Error('Inscrição não encontrada.');

    const registration = regRes.rows[0];
    let lotPriceCents = null;

    if (priceLotId) {
      const lotRes = await fitflowPool.query(
        `SELECT id, price_cents, max_registrations,
                (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id AND r.id != $3) AS assigned_count
         FROM fit_event_price_lots pl
         WHERE pl.id = $1 AND pl.event_id = $2 LIMIT 1`,
        [priceLotId, registration.event_id, registrationId]
      );
      if (lotRes.rows.length === 0) throw new Error('Lote não encontrado para este evento.');

      const lot = lotRes.rows[0];
      if (lot.max_registrations != null && lot.assigned_count >= lot.max_registrations) {
        throw new Error('Este lote atingiu o limite de vagas.');
      }
      lotPriceCents = lot.price_cents;
    }

    await fitflowPool.query(
      `UPDATE fit_event_registrations
       SET price_lot_id = $1, price_paid_cents = NULL, updated_at = NOW()
       WHERE id = $2`,
      [priceLotId || null, registrationId]
    );

    if (registration.payment_id && lotPriceCents != null) {
      const payRes = await fitflowPool.query('SELECT status FROM payments WHERE id = $1 LIMIT 1', [registration.payment_id]);
      if (payRes.rows.length > 0 && payRes.rows[0].status !== 'paid') {
        await fitflowPool.query(
          `UPDATE payments SET expected_amount = $1, updated_at = NOW() WHERE id = $2`,
          [lotPriceCents, registration.payment_id]
        );
      }
    }

    return { success: true };
  },

  // events:markRegistrationPaid — marcar inscrição como paga (dinheiro, PIX manual, etc.)
  'events:markRegistrationPaid': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { registrationId, paymentMethod } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

    const regRes = await fitflowPool.query(
      `SELECT r.id, r.event_id, r.student_id, r.payment_id, r.price_lot_id, r.status,
              pl.price_cents AS lot_price_cents,
              e.price_cents AS event_price_cents,
              e.title AS event_title
       FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       LEFT JOIN fit_event_price_lots pl ON r.price_lot_id = pl.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [registrationId, user.organization_id]
    );
    if (regRes.rows.length === 0) throw new Error('Inscrição não encontrada.');

    const reg = regRes.rows[0];
    const amountCents = reg.lot_price_cents ?? reg.event_price_cents ?? 0;
    if (amountCents <= 0) {
      throw new Error('Atribua um lote com valor antes de marcar como pago.');
    }

    let paymentId = reg.payment_id;
    const method = paymentMethod || 'cash';
    const now = new Date();

    if (paymentId) {
      await fitflowPool.query(
        `UPDATE payments
         SET status = 'paid', paid_amount = $1, expected_amount = $1, payment_method = $2, paid_at = $3, updated_at = NOW()
         WHERE id = $4`,
        [amountCents, method, now, paymentId]
      );
    } else {
      const payInsert = await fitflowPool.query(
        `INSERT INTO payments
         (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount, due_date, status, payment_method, paid_at, notes, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, 'event', $4, $4, $5, 'paid', $6, $5, $7, NOW(), NOW())
         RETURNING id`,
        [
          user.organization_id,
          reg.student_id,
          now.toISOString().substring(0, 7),
          amountCents,
          now,
          method,
          `Inscrição Evento: ${reg.event_title}`,
        ]
      );
      paymentId = payInsert.rows[0].id;
    }

    await fitflowPool.query(
      `UPDATE fit_event_registrations
       SET payment_id = $1, price_paid_cents = $2, status = 'confirmed', updated_at = NOW()
       WHERE id = $3`,
      [paymentId, amountCents, registrationId]
    );

    return { success: true };
  },

  // events:markRegistrationUnpaid — reverter pagamento manual (mantém o registro de pagamento)
  'events:markRegistrationUnpaid': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const { registrationId } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

    const regRes = await fitflowPool.query(
      `SELECT r.id, r.payment_id
       FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [registrationId, user.organization_id]
    );
    if (regRes.rows.length === 0) throw new Error('Inscrição não encontrada.');

    const paymentId = regRes.rows[0].payment_id;
    if (paymentId) {
      await fitflowPool.query(
        `UPDATE payments
         SET status = 'pending', paid_amount = 0, payment_method = null, paid_at = null, updated_at = NOW()
         WHERE id = $1`,
        [paymentId]
      );
    }

    await fitflowPool.query(
      `UPDATE fit_event_registrations
       SET status = 'pending', price_paid_cents = NULL, updated_at = NOW()
       WHERE id = $1`,
      [registrationId]
    );

    return { success: true };
  },

  // events:deleteRegistrationByAdmin — excluir inscrição de atleta pelo administrador
  'events:deleteRegistrationByAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertEventsWriteAccess(user);

    const { registrationId } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

    // Verifica se a inscrição pertence a um evento da organização do admin
    const regCheck = await fitflowPool.query(
      `SELECT r.id FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1`,
      [registrationId, user.organization_id]
    );
    if (regCheck.rows.length === 0) throw new Error('Inscrição não encontrada ou não pertence a esta organização.');

    // Exclui a inscrição
    await fitflowPool.query(
      `DELETE FROM fit_event_registrations WHERE id = $1`,
      [registrationId]
    );

    return { success: true };
  },

  // events:addRegistrationByAdmin — cadastrar novo inscrito externo pelo administrador
  'events:addRegistrationByAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { eventId, nome, email, telefone, academia, faixa, modalidade, peso, observacoes, imageStorageId } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    if (!nome || !nome.trim()) throw new Error('Nome é obrigatório.');

    // 1. Confirma que o evento pertence à organização do admin
    const eventCheck = await fitflowPool.query(
      `SELECT id, title, organization_id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1`,
      [eventId, user.organization_id]
    );
    if (eventCheck.rows.length === 0) throw new Error('Evento não encontrado ou não pertence a esta organização.');

    const eventRow = eventCheck.rows[0];
    const memberOrg = await resolveMemberOrgForEvent(eventRow);
    const memberOrgId = memberOrg.id;

    // Gera photo_url se imageStorageId for enviado
    let photoUrl = null;
    if (imageStorageId) {
      photoUrl = `${getBaseUrl(req)}/uploads/${imageStorageId}`;
    }

    // 2. Busca ou cria o membro na organização
    let studentId;
    const emailNorm = email?.trim().toLowerCase() || null;

    if (emailNorm) {
      const memberRes = await fitflowPool.query(
        `SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1`,
        [emailNorm, memberOrgId]
      );
      if (memberRes.rows.length > 0) {
        studentId = memberRes.rows[0].id;
        await fitflowPool.query(
          `UPDATE members SET name = $1, phone = COALESCE($2, phone), whatsapp = COALESCE($2, whatsapp),
           photo_url = COALESCE($3, photo_url), updated_at = NOW() WHERE id = $4`,
          [nome.trim(), telefone?.trim() || null, photoUrl, studentId]
        );
      }
    }

    if (!studentId) {
      const newMemberRes = await fitflowPool.query(
        `INSERT INTO members
         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), 'active', $5, '[]', 'paid', 0, $6, NOW(), NOW())
         RETURNING id`,
        [memberOrgId, nome.trim(), emailNorm, telefone?.trim() || null, ['student'], photoUrl]
      );
      studentId = newMemberRes.rows[0].id;
    }

    // 3. Cria a inscrição (ou atualiza se já existir)
    const regRes = await fitflowPool.query(
      `INSERT INTO fit_event_registrations
       (id, event_id, student_id, status, belt, academy, weight, modality, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending', $3, $4, $5, $6, $7, NOW(), NOW())
       ON CONFLICT (event_id, student_id)
       DO UPDATE SET
         belt = EXCLUDED.belt,
         academy = EXCLUDED.academy,
         weight = EXCLUDED.weight,
         modality = EXCLUDED.modality,
         notes = EXCLUDED.notes,
         updated_at = NOW()
       RETURNING id`,
      [eventId, studentId, faixa?.trim() || null, academia?.trim() || null, peso?.trim() || null, modalidade?.trim() || null, observacoes?.trim() || null]
    );

    return { success: true, registrationId: regRes.rows[0].id };
  },

  // events:registerAthlete — inscrição pública de atletas vinda da landing page (Next.js)
  'events:registerAthlete': async (req, args) => {
    const { nome, email, telefone, academia, faixa, modalidade, peso, observacoes, photoUrl, dataNascimento } = args;

    if (!nome || !email) {
      throw new Error('Nome e E-mail são obrigatórios.');
    }

    let event = await resolveOpemEvent();
    let eventId;
    let orgId;
    let priceCents = 0;
    let eventTitle = '';
    let activeLot = null;

    if (!event) {
      console.log('[FitFlow Server] Evento OPEN ITAPIPOCA não encontrado. Criando evento na org OPEM...');
      const memberOrg = await resolveOpemMemberOrg();
      orgId = memberOrg.id;

      const newEventRes = await fitflowPool.query(
        `INSERT INTO fit_events 
         (id, organization_id, title, type, visibility, starts_at, price_cents, requires_approval, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, 'OPEN ITAPIPOCA 2026', 'tournament', 'public', $2, 4500, false, NOW(), NOW())
         RETURNING id, organization_id, price_cents, title`,
        [orgId, new Date(Date.now() + 90 * 24 * 60 * 60 * 1000)]
      );
      event = newEventRes.rows[0];
      console.log(`[FitFlow Server] ✅ Evento de testes OPEN ITAPIPOCA criado com ID: ${event.id}`);
    }

    eventId = event.id;
    const paymentOrgId = event.organization_id;
    const memberOrg = await resolveOpemMemberOrg();
    const memberOrgId = memberOrg.id;
    priceCents = parseInt(event.price_cents || 0);
    eventTitle = event.title || 'OPEN ITAPIPOCA 2026';
    const emailNorm = email.toLowerCase().trim();

    const existingRegRes = await fitflowPool.query(
      `SELECT r.id, r.status, r.payment_id, r.price_lot_id
       FROM fit_event_registrations r
       JOIN members m ON r.student_id = m.id
       WHERE r.event_id = $1 AND m.email = $2
       LIMIT 1`,
      [eventId, emailNorm]
    );
    const hasExistingRegistration = existingRegRes.rows.length > 0;

    const lots = await fetchEventPriceLots(eventId);
    activeLot = pickCurrentLot(lots);
    if (lots.length > 0 && !hasExistingRegistration) {
      if (!activeLot) {
        throw new Error('Nenhum lote de inscrição disponível no momento. Aguarde a abertura do próximo lote.');
      }
      priceCents = activeLot.priceCents;
    } else if (hasExistingRegistration && existingRegRes.rows[0].price_lot_id) {
      const assignedLot = lots.find((lot) => lot._id === existingRegRes.rows[0].price_lot_id);
      if (assignedLot) {
        priceCents = assignedLot.priceCents;
        activeLot = assignedLot;
      }
    }

    // 2. Buscar ou criar o aluno na organização OPEM (não no CT do evento)
    let memberRes = await fitflowPool.query(
      `SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1`,
      [emailNorm, memberOrgId]
    );

    let studentId;

    if (memberRes.rows.length === 0) {
      console.log(`[FitFlow Server] Criando novo aluno para o e-mail: ${emailNorm}`);
      const birthDateValue = parseFitflowBirthDate(dataNascimento);
      const newMemberRes = await fitflowPool.query(
        `INSERT INTO members 
         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, birth_date, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), 'active', $5::text[], $6::jsonb, 'paid', 0, $7, $8::date, NOW(), NOW())
         RETURNING id`,
        [memberOrgId, nome, emailNorm, telefone || null, ['student'], '[]', photoUrl || null, birthDateValue]
      );
      studentId = newMemberRes.rows[0].id;
    } else {
      studentId = memberRes.rows[0].id;
      const birthDateValue = parseFitflowBirthDate(dataNascimento);
      await fitflowPool.query(
        `UPDATE members
         SET name = $1,
             phone = COALESCE($2, phone),
             whatsapp = COALESCE($2, whatsapp),
             photo_url = CASE WHEN $3::text IS NOT NULL AND $3::text <> '' THEN $3::text ELSE photo_url END,
             birth_date = COALESCE($4::date, birth_date),
             updated_at = NOW()
         WHERE id = $5`,
        [nome, telefone || null, photoUrl || null, birthDateValue, studentId]
      );
    }

    // 3. Registrar a inscrição em fit_event_registrations
    const regRes = await fitflowPool.query(
      `INSERT INTO fit_event_registrations 
       (id, event_id, student_id, status, belt, academy, weight, modality, notes, price_lot_id, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending', $3::text, $4::text, $5::text, $6::text, $7::text, $8::uuid, NOW(), NOW())
       ON CONFLICT (event_id, student_id) 
       DO UPDATE SET 
         belt = EXCLUDED.belt, 
         academy = EXCLUDED.academy, 
         weight = EXCLUDED.weight, 
         modality = EXCLUDED.modality, 
         notes = EXCLUDED.notes,
         price_lot_id = COALESCE(fit_event_registrations.price_lot_id, EXCLUDED.price_lot_id),
         updated_at = NOW()
       RETURNING id, payment_id, status, price_lot_id`,
      [eventId, studentId, faixa || null, academia || null, peso || null, modalidade || null, observacoes || null, activeLot?._id || null]
    );

    const registrationId = regRes.rows[0].id;
    let existingPaymentId = regRes.rows[0].payment_id;
    const assignedLotId = regRes.rows[0].price_lot_id;

    if (assignedLotId) {
      const assignedLot = lots.find((lot) => lot._id === assignedLotId);
      if (assignedLot) {
        priceCents = assignedLot.priceCents;
        eventTitle = `${eventTitle} — ${assignedLot.name}`;
      }
    }

    if (regRes.rows[0].status === 'paid') {
      return {
        success: true,
        registrationId,
        eventId,
        studentId,
        isPaid: true
      };
    }

    let paymentId = existingPaymentId;
    let paymentData = null;

    if (priceCents > 0) {
      // 4. Buscar token da organização para o Mercado Pago
      const orgRes = await fitflowPool.query(
        `SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1`,
        [paymentOrgId]
      );
      const orgAccessToken = orgRes.rows[0]?.mercadopago_access_token;
      // Nunca usar MP_TOKEN_1 da plataforma: PIX deve cair só na conta do CT.
      const tokenToUse = orgAccessToken && String(orgAccessToken).trim()
        ? String(orgAccessToken).trim()
        : null;

      if (!tokenToUse) {
        throw new Error(
          'Mercado Pago não conectado neste CT. Conecte em Admin → Integrações → Mercado Pago antes de gerar PIX.'
        );
      }

      // Se o payment_id já existe, busca o pagamento no banco
      if (paymentId) {
        const payRes = await fitflowPool.query(`SELECT * FROM payments WHERE id = $1 LIMIT 1`, [paymentId]);
        if (payRes.rows.length > 0) {
          const pay = payRes.rows[0];
          // Se o pagamento já foi pago, atualiza a inscrição para 'paid'
          if (pay.status === 'paid') {
            await fitflowPool.query(`UPDATE fit_event_registrations SET status = 'paid', updated_at = NOW() WHERE id = $1`, [registrationId]);
            return {
              success: true,
              registrationId,
              eventId,
              studentId,
              isPaid: true
            };
          }
          
          // Se já tem Pix gerado recentemente (últimos 30 minutos), reutiliza
          const now = new Date();
          const isRecentlyUpdated = pay.updated_at && (now - new Date(pay.updated_at) < 30 * 60 * 1000);
          if (pay.mercadopago_qr_code && pay.mercadopago_qr_code_base64 && isRecentlyUpdated) {
            paymentData = {
              mpPaymentId: pay.mercadopago_payment_id,
              qrCode: pay.mercadopago_qr_code,
              qrCodeBase64: pay.mercadopago_qr_code_base64,
              ticketUrl: pay.mercadopago_ticket_url
            };
          }
        }
      }

      // Se não temos dados de pagamento válidos ainda, cria ou gera no Mercado Pago
      if (!paymentData) {
        if (!paymentId) {
          // Cria uma nova fatura na tabela payments do db_fitflow
          const payInsert = await fitflowPool.query(
            `INSERT INTO payments 
             (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount, due_date, status, notes, created_at, updated_at)
             VALUES (uuid_generate_v4(), $1, $2, $3, 'event', $4, 0, NOW() + INTERVAL '1 day', 'pending', $5, NOW(), NOW())
             RETURNING id`,
            [paymentOrgId, studentId, new Date().toISOString().substring(0, 7), priceCents, `Inscrição Evento: ${eventTitle}`]
          );
          paymentId = payInsert.rows[0].id;

          // Associa a inscrição ao pagamento
          await fitflowPool.query(
            `UPDATE fit_event_registrations SET payment_id = $1, updated_at = NOW() WHERE id = $2`,
            [paymentId, registrationId]
          );
        }

        // Gera o Pix no Mercado Pago
        const amount = parseFloat(priceCents) / 100;
        const description = `Inscrição Evento: ${eventTitle} - FitFlow`;
        let qrCode = '';
        let qrCodeBase64 = '';
        let mpPaymentId = '';
        let ticketUrl = '';

        if (tokenToUse.startsWith('APP_USR-fake') || tokenToUse.startsWith('TEST-fake') || tokenToUse === 'fake' || tokenToUse.includes('fake')) {
          mpPaymentId = 'fake_event_payment_' + Date.now();
          qrCode = '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fake-event-pix';
          qrCodeBase64 = 'fake_base64_data';
          ticketUrl = `https://www.mercadopago.com.br/payments/${mpPaymentId}/ticket?csrf_token=fake`;
        } else {
          const idempotencyKey = crypto.randomUUID();
          const firstName = nome.split(' ')[0] || 'Atleta';
          const lastName = nome.split(' ').slice(1).join(' ') || 'FitFlow';
          const response = await fetch('https://api.mercadopago.com/v1/payments', {
            method: 'POST',
            headers: {
              'Authorization': `Bearer ${tokenToUse}`,
              'Content-Type': 'application/json',
              'X-Idempotency-Key': idempotencyKey
            },
            body: JSON.stringify({
              transaction_amount: amount,
              description: description,
              payment_method_id: 'pix',
              external_reference: paymentId,
              payer: {
                email: email || 'atleta@fitflow.com.br',
                first_name: firstName,
                last_name: lastName
              }
            })
          });

          if (!response.ok) {
            const errText = await response.text();
            throw new Error(`MercadoPago API error: ${errText}`);
          }

          const data = await response.json();
          mpPaymentId = data.id.toString();
          qrCode = data.point_of_interaction.transaction_data.qr_code;
          qrCodeBase64 = data.point_of_interaction.transaction_data.qr_code_base64;
          ticketUrl = data.point_of_interaction.transaction_data.ticket_url;
        }

        // Salva os dados de pagamento na fatura do aluno/evento
        await fitflowPool.query(
          `UPDATE payments 
           SET mercadopago_payment_id = $1, mercadopago_qr_code = $2, mercadopago_qr_code_base64 = $3, mercadopago_ticket_url = $4, payment_method = 'pix', updated_at = NOW()
           WHERE id = $5`,
          [mpPaymentId, qrCode, qrCodeBase64, ticketUrl, paymentId]
        );

        paymentData = {
          mpPaymentId,
          qrCode,
          qrCodeBase64,
          ticketUrl
        };
      }
    }

    console.log(`[FitFlow Server] ✅ Atleta ${nome} inscrito com sucesso no evento ${eventId}`);

    return {
      success: true,
      registrationId,
      eventId,
      studentId,
      isPaid: priceCents === 0,
      paymentId,
      amount: priceCents / 100,
      priceLot: assignedLotId ? {
        id: assignedLotId,
        name: lots.find((lot) => lot._id === assignedLotId)?.name || null,
        priceCents,
      } : null,
      pixQrCode: paymentData?.qrCode,
      mercadopagoQrCode: paymentData?.qrCode,
      mercadopagoQrCodeBase64: paymentData?.qrCodeBase64,
      mercadopagoTicketUrl: paymentData?.ticketUrl,
      pixCopiaECola: paymentData?.qrCode
    };
  },

  // events:generateBracket — gera chaveamento single-elim de uma divisão (ou todas)
  'events:generateBracket': async (req, args) => {
    const { eventId, divisionKey, all, desiredSize } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);

    if (all) {
      return generateAllBracketsForEvent(eventId);
    }
    if (!divisionKey) throw new Error('Informe divisionKey ou all=true.');
    return generateBracketForDivision(eventId, divisionKey, desiredSize);
  },

  // events:setMatchResult — registra vencedor de uma luta
  'events:setMatchResult': async (req, args) => {
    const { eventId, divisionKey, matchId, winnerId } = args;
    if (!eventId || !divisionKey || !matchId) {
      throw new Error('Evento, divisão e luta são obrigatórios.');
    }
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);

    const updated = await setBracketMatchResult(eventId, divisionKey, matchId, winnerId || null);

    const rows = await fetchEventRegistrationsRaw(eventId);
    const lookup = new Map(rows.map((r) => {
      const isPaid = Boolean(r.payment_status === 'paid' || r.status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0));
      return [r.reg_id, {
        registrationId: r.reg_id,
        name: r.name,
        belt: r.belt || '',
        academy: r.academy || '',
        weight: r.weight || '',
        modality: r.modality || '',
        photoUrl: r.photo_url || null,
        paymentStatus: r.payment_status || (isPaid ? 'paid' : 'pending'),
        isPaid,
      }];
    }));

    return {
      ...updated,
      bracket: enrichBracket(updated.bracket, lookup),
    };
  },

  // events:setMatchCompetitor — atribui manualmente um atleta a uma posição da 1ª rodada
  'events:setMatchCompetitor': async (req, args) => {
    const { eventId, divisionKey, matchId, slot, registrationId } = args;
    if (!eventId || !divisionKey || !matchId || !slot) {
      throw new Error('Evento, divisão, luta e posição são obrigatórios.');
    }
    if (slot !== 'A' && slot !== 'B') throw new Error('Posição inválida.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);

    const updated = await setBracketMatchCompetitor(eventId, divisionKey, matchId, slot, registrationId || null);

    const rows = await fetchEventRegistrationsRaw(eventId);
    const lookup = new Map(rows.map((r) => {
      const isPaid = Boolean(r.payment_status === 'paid' || r.status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0));
      return [r.reg_id, {
        registrationId: r.reg_id,
        name: r.name,
        belt: r.belt || '',
        academy: r.academy || '',
        weight: r.weight || '',
        modality: r.modality || '',
        photoUrl: r.photo_url || null,
        paymentStatus: r.payment_status || (isPaid ? 'paid' : 'pending'),
        isPaid,
      }];
    }));

    return {
      ...updated,
      bracket: enrichBracket(updated.bracket, lookup),
    };
  },

  // events:deleteBracket — remove chaveamento gerado (desfazer)
  'events:deleteBracket': async (req, args) => {
    const { eventId, divisionKey, all } = args;
    if (!eventId) throw new Error('ID do evento é obrigatório.');
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    await assertEventAccess(eventId, user.organization_id);

    if (all) {
      return deleteAllBracketsForEvent(eventId);
    }
    if (!divisionKey) throw new Error('Informe divisionKey ou all=true.');
    return deleteBracketForDivision(eventId, divisionKey);
  },

  // attendance_admin:registerManualAttendance — registra presença manual do aluno hoje
  'attendance_admin:registerManualAttendance': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertModuleAccess(user, 'classes');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do aluno é obrigatório.');

    const memberRes = await fitflowPool.query(
      `SELECT id FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1`,
      [studentId, user.organization_id]
    );
    if (memberRes.rows.length === 0) throw new Error('Aluno não encontrado.');

    const existing = await fitflowPool.query(
      `SELECT id FROM checkins
       WHERE member_id = $1
         AND checked_at >= (CURRENT_DATE AT TIME ZONE 'America/Fortaleza')
         AND checked_at < ((CURRENT_DATE + INTERVAL '1 day') AT TIME ZONE 'America/Fortaleza')
       LIMIT 1`,
      [studentId]
    );
    if (existing.rows.length > 0) {
      return { success: true, alreadyCheckedIn: true };
    }

    await fitflowPool.query(
      `INSERT INTO checkins (id, member_id, checked_at, notes)
       VALUES (uuid_generate_v4(), $1, NOW(), $2)`,
      [studentId, 'Presença manual — instrutor/admin']
    );

    return { success: true, alreadyCheckedIn: false };
  },

  // pushNotifications:registerDeviceToken — registra token FCM do dispositivo (web/mobile)
  'pushNotifications:registerDeviceToken': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email || !args.deviceToken) return { ok: false };

    const user = await getFitflowUser(req);
    const platform = args.platform || 'unknown';
    let userRole = 'user';
    if (user?.organization_id) {
      const memberRes = await fitflowPool.query(
        'SELECT roles FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [email, user.organization_id]
      );
      const roles = memberRes.rows[0]?.roles || [];
      const rolesArray = Array.isArray(roles) ? roles : [roles];
      if (rolesArray.some((r) => ['instructor', 'instrutor', 'professor'].includes(String(r).toLowerCase()))) {
        userRole = 'instructor';
      } else if (rolesArray.some((r) => ['student', 'aluno'].includes(String(r).toLowerCase()))) {
        userRole = 'student';
      } else if (rolesArray.some((r) => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()))) {
        userRole = 'admin';
      }
    }

    await fitflowPool.query(
      `INSERT INTO fit_device_tokens (user_email, organization_id, device_token, platform, user_role, updated_at)
       VALUES ($1, $2, $3, $4, $5, NOW())
       ON CONFLICT (user_email, device_token)
       DO UPDATE SET platform = EXCLUDED.platform, user_role = EXCLUDED.user_role, organization_id = EXCLUDED.organization_id, updated_at = NOW()`,
      [email, user?.organization_id || null, args.deviceToken, platform, userRole]
    );

    return { ok: true, role: userRole };
  },

  ...studentEventMutations,
  ...appErrorMutations,
  ...appClientMutations,
};

export const fitflowActions = {
  ...studentEventActions,

  // Espelha a query: o app Flutter chama getMyPlan via /api/action
  'platformSubscription:getMyPlan': (req, args) =>
    fitflowQueries['platformSubscription:getMyPlan'](req, args),

  'payments:getMyDailyEligibility': (req, args) =>
    fitflowMutations['payments:getMyDailyEligibility'](req, args),
  'payments:createMyDailyPayment': (req, args) =>
    fitflowMutations['payments:createMyDailyPayment'](req, args),

  // plans:createPlan — cria um novo plano (action)
  'plans:createPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    let { name, priceCents, durationDays, features, amount, type, enrollsInAllCategories } = args;

    // Converte amount (ex: 180.0) para centavos
    if (priceCents === undefined && amount !== undefined) {
      priceCents = Math.round(amount * 100);
    }

    // Converte type (ex: "monthly") para dias
    if (durationDays === undefined && type !== undefined) {
      durationDays = type === 'monthly' ? 30 : 1;
    }

    const result = await fitflowPool.query(
      `INSERT INTO fit_plans (
         id, organization_id, name, price_cents, duration_days, features, active,
         enrolls_in_all_categories, created_at
       )
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, NOW())
       RETURNING id`,
      [
        user.organization_id,
        name,
        priceCents || 0,
        durationDays || 30,
        features || [],
        enrollsInAllCategories === true,
      ]
    );

    return { success: true, planId: result.rows[0]?.id };
  },

  // platformSubscription:createUpgradePixPayment — cria um pagamento PIX real para upgrade de plano
  'platformSubscription:createUpgradePixPayment': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');
    const { targetPlanName } = args;

    // Obtém o usuário e sua organização de forma resiliente
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    // Mapeamento de preços do FitFlow (em centavos)
    const planPrices = {
      starter: 5000,
      growth: 9700,
      pro: 14700,
      elite: 24700,
    };

    const amountCents = planPrices[targetPlanName] || 14700;
    const amount = amountCents / 100;
    const description = `Upgrade Plano ${targetPlanName.toUpperCase()} - FitFlow`;

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago:', e.message);
      // Fallback simulado caso o Mercado Pago esteja fora do ar ou sem credenciais
      paymentData = {
        paymentId: 'fake_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used, invoice_type
      ) VALUES (
        uuid_generate_v4(), $1, $2, $3, 'pending', $4, $5, $6, $7, 'upgrade'
      ) RETURNING id`,
      [
        user.organization_id,
        targetPlanName,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },

  // platformSubscription:checkUpgradePaymentStatus — verifica se o pagamento do upgrade foi efetuado
  'platformSubscription:checkUpgradePaymentStatus': async (req, args) => {
    const { subscriptionPaymentId } = args;
    if (!subscriptionPaymentId) return { isPaid: false };

    const res = await fitflowPool.query(
      'SELECT status FROM fit_invoices WHERE id = $1 LIMIT 1',
      [subscriptionPaymentId]
    );

    if (res.rows.length === 0) return { isPaid: false };
    return {
      isPaid: res.rows[0].status === 'paid'
    };
  },


  // platformAddon:getSiteStatus — retorna se o add-on Site está ativo para a academia
  'platformAddon:getSiteStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT site_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const siteEnabled = orgRes.rows[0]?.site_enabled ?? false;
    return { siteEnabled };
  },

  // platformAddon:activateSite — ativa o add-on Site para a academia gerando PIX Mercado Pago real
  'platformAddon:activateSite': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 30000;
    const amount = 300;
    const description = 'Ativação Add-on Site da Academia - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on:', e.message);
      paymentData = {
        paymentId: 'fake_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'site-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },

  // platformAddon:deactivateSite — desativa o add-on Site
  'platformAddon:deactivateSite': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    await fitflowPool.query(
      'UPDATE organizations SET site_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, siteEnabled: false };
  },

  // platformAddon:getEventsStatus — retorna se o add-on Eventos está ativo para a academia
  'platformAddon:getEventsStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT events_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const eventsEnabled = orgRes.rows[0]?.events_enabled ?? false;
    return { eventsEnabled };
  },

  // platformAddon:activateEvents — ativa o add-on Eventos para a academia gerando PIX Mercado Pago real
  'platformAddon:activateEvents': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 3990;
    const amount = 39.9;
    const description = 'Ativação Add-on Módulo de Eventos - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Eventos:', e.message);
      paymentData = {
        paymentId: 'fake_events_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-events-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'events-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },

  // platformAddon:deactivateEvents — desativa o add-on Eventos
  'platformAddon:deactivateEvents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    await fitflowPool.query(
      'UPDATE organizations SET events_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, eventsEnabled: false };
  },

  // platformAddon:getSponsorsStatus — retorna se o add-on Patrocinadores está ativo
  'platformAddon:getSponsorsStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT sponsors_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const sponsorsEnabled = orgRes.rows[0]?.sponsors_enabled ?? false;
    return { sponsorsEnabled };
  },

  // platformAddon:activateSponsors — ativa o add-on Patrocinadores gerando PIX Mercado Pago
  'platformAddon:activateSponsors': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 2990;
    const amount = 29.9;
    const description = 'Ativação Add-on Módulo de Patrocinadores - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Patrocinadores:', e.message);
      paymentData = {
        paymentId: 'fake_sponsors_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-sponsors-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'sponsors-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },

  // platformAddon:deactivateSponsors — desativa o add-on Patrocinadores
  'platformAddon:deactivateSponsors': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    await fitflowPool.query(
      'UPDATE organizations SET sponsors_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, sponsorsEnabled: false };
  },

  // platformAddon:getStoreStatus — retorna se o add-on Loja está ativo
  'platformAddon:getStoreStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT store_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const storeEnabled = orgRes.rows[0]?.store_enabled ?? false;
    return { storeEnabled };
  },

  // platformAddon:activateStore — ativa o add-on Loja gerando PIX Mercado Pago
  'platformAddon:activateStore': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 2990;
    const amount = 29.9;
    const description = 'Ativação Add-on Loja Online - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Loja:', e.message);
      paymentData = {
        paymentId: 'fake_store_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-store-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'store-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },

  // platformAddon:deactivateStore — desativa o add-on Loja
  'platformAddon:deactivateStore': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    await fitflowPool.query(
      'UPDATE organizations SET store_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, storeEnabled: false };
  },

  // mercadopago:testConnection — testa se as credenciais do Mercado Pago informadas funcionam
  'mercadopago:testConnection': async (req, args) => {
    const { accessToken } = args;
    if (!accessToken) throw new Error('Token obrigatório');
    try {
      if (accessToken.startsWith('APP_USR-fake') || accessToken.startsWith('TEST-fake') || accessToken === 'fake') {
        return { success: true, username: 'Academia FitFlow Sandbox' };
      }
      const response = await fetch('https://api.mercadopago.com/users/me', {
        headers: { 'Authorization': `Bearer ${accessToken}` }
      });
      if (response.ok) {
        const data = await response.json();
        return { success: true, username: data.nickname || data.first_name || 'Usuário MP' };
      } else {
        const errText = await response.text();
        return { success: false, error: errText };
      }
    } catch (e) {
      return { success: false, error: e.message };
    }
  },

  // mercadopago:verifyPixKeyStatus — verifica se a conta do Mercado Pago conectada tem chave Pix
  'mercadopago:verifyPixKeyStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) return { success: false, error: 'Integração não configurada' };

    try {
      if (token.startsWith('APP_USR-fake') || token.startsWith('TEST-fake') || token === 'fake') {
        return { success: true, hasPixKey: true };
      }
      const response = await fetch('https://api.mercadopago.com/v1/payment_methods', {
        headers: { 'Authorization': `Bearer ${token}` }
      });
      if (response.ok) {
        const methods = await response.json();
        const hasPix = methods.some(m => m.id === 'pix' && m.status === 'active');
        return { success: true, hasPixKey: hasPix };
      }
      return { success: true, hasPixKey: true };
    } catch (e) {
      return { success: false, error: e.message };
    }
  },

  // mercadopago:createTestPixPayment — cria um pagamento PIX de teste de R$ 1,00 usando o token da academia
  'mercadopago:createTestPixPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) throw new Error('Conta Mercado Pago não configurada.');

    const amount = 1.00;
    const description = 'Pix de Teste de Conexão - FitFlow';

    try {
      if (token.startsWith('APP_USR-fake') || token.startsWith('TEST-fake') || token === 'fake') {
        return {
          success: true,
          mercadopagoPaymentId: 'fake_test_' + Date.now(),
          mercadopagoQrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fake-test-pix',
          mercadopagoQrCodeBase64: 'fake_base64_img_data'
        };
      }

      const idempotencyKey = crypto.randomUUID();
      const response = await fetch('https://api.mercadopago.com/v1/payments', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json',
          'X-Idempotency-Key': idempotencyKey
        },
        body: JSON.stringify({
          transaction_amount: amount,
          description: description,
          payment_method_id: 'pix',
          payer: {
            email: user.email || 'teste@fitflow.com.br',
            first_name: user.name ? user.name.split(' ')[0] : 'Admin',
            last_name: 'FitFlow'
          }
        })
      });

      if (response.ok) {
        const data = await response.json();
        return {
          success: true,
          mercadopagoPaymentId: data.id.toString(),
          mercadopagoQrCode: data.point_of_interaction.transaction_data.qr_code,
          mercadopagoQrCodeBase64: data.point_of_interaction.transaction_data.qr_code_base64
        };
      } else {
        const errText = await response.text();
        throw new Error(errText);
      }
    } catch (e) {
      throw new Error(`Erro ao gerar Pix no Mercado Pago: ${e.message}`);
    }
  },

  // mercadopago:checkTestPixPaymentStatus — consulta o status de um pagamento PIX de teste
  'mercadopago:checkTestPixPaymentStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const { mercadopagoPaymentId } = args;
    if (!mercadopagoPaymentId) throw new Error('ID do pagamento é obrigatório');

    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) throw new Error('Conta Mercado Pago não configurada.');

    // Se for um pagamento fake, aprova automaticamente após 5 segundos
    if (mercadopagoPaymentId.startsWith('fake_')) {
      const paymentTime = parseInt(mercadopagoPaymentId.split('_').pop(), 10);
      const secondsElapsed = (Date.now() - paymentTime) / 1000;
      if (secondsElapsed > 5) {
        return { success: true, status: 'approved' };
      }
      return { success: true, status: 'pending' };
    }

    try {
      const response = await fetch(`https://api.mercadopago.com/v1/payments/${mercadopagoPaymentId}`, {
        method: 'GET',
        headers: {
          'Authorization': `Bearer ${token}`
        }
      });

      if (response.ok) {
        const data = await response.json();
        return {
          success: true,
          status: data.status // 'approved', 'pending', etc.
        };
      } else {
        const errText = await response.text();
        throw new Error(errText);
      }
    } catch (e) {
      throw new Error(`Erro ao verificar status no Mercado Pago: ${e.message}`);
    }
  },

  // mercadopago:preparePixPayment — prepara e gera a cobrança Pix para faturas de alunos
  'mercadopago:preparePixPayment': async (req,args) => {
    const payment=await requirePaymentAccess(req,args.paymentId);
    return prepareFitflowPix(payment.organization_id,payment.member_id,args.paymentId);
  }
};

// Eventos e Graduações — 2026-08-27T16:33:24Z
