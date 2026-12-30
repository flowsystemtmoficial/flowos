// Garantias de schema do FitFlow executadas no carregamento do módulo (ALTER/CREATE IF NOT EXISTS).
// Extraído de routes/fitflow_routes.js (divisão sem mudança de comportamento).

import { prepareFitflowPix } from '../../fitflow_pix.js';
import { fitflowPool } from '../../db_fitflow.js';
import { pool } from '../../db.js';
import { toConvex, getUserEmailFromRequest, JWT_SECRET, getBaseUrl } from '../convex_emu_core.js';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';
import crypto from 'crypto';
import { createPixPayment } from '../../mercadopago.js';
import { isValidEmail } from '../../lib/email_validator.js';
import { ensureNextMonthlyPayment, syncMemberPaymentStatus, applyMemberMembershipStatus, memberPaymentStatusSql, buildMembersOrderBy, toMemberCreatedAtMs, PAYMENT_PENDING_WINDOW_SQL, PAYMENT_LATE_WINDOW_SQL, getTodayDateOnly } from '../../fitflow_billing_helpers.js';
import { appErrorQueries, appErrorMutations } from '../fitflow_error_logs.js';
import { appClientQueries, appClientMutations } from '../fitflow_app_clients.js';
import { createStudentEventHandlers } from '../fitflow_student_events.js';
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
} from '../../fitflow_fga_billing_helpers.js';
import {
  onboardFitflowCt,
  getOnboardingChecklistForOrg,
  updateOnboardingChecklistItem,
  ONBOARDING_CHECKLIST_TEMPLATE,
} from '../../fitflow_ct_onboarding.js';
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
} from '../../fitflow_notifications.js';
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
} from '../../lib/bracket_service.js';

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

fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS belt VARCHAR(30)').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna belt em members:', err.message);
});
fitflowPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS belt_degrees SMALLINT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna belt_degrees em members:', err.message);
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
