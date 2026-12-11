import bcrypt from 'bcrypt';
import { fitflowPool } from './db_fitflow.js';
import { pool } from './db.js';
import {
  requireFlowosAdmin,
  generateSetupInvoice,
  getEcosystemPricing,
  isFgaBillableCt,
} from './fitflow_fga_billing_helpers.js';

export const ONBOARDING_CHECKLIST_TEMPLATE = [
  { id: 'org_created', label: 'Organização criada no banco FitFlow', automated: true },
  { id: 'contract_set', label: 'Contrato FGA configurado (ciclo e valores)', automated: true },
  { id: 'admin_created', label: 'Administrador do CT criado (fitflow_admin)', automated: true },
  { id: 'branding_saved', label: 'Branding white-label salvo', automated: true },
  { id: 'field_install', label: 'Instalação presencial no CT', automated: false },
  { id: 'admin_login', label: 'Login do admin validado no app', automated: false },
  { id: 'mp_configured', label: 'Mercado Pago do CT configurado (cobrança alunos)', automated: false },
  { id: 'plans_classes', label: 'Planos e turmas criados', automated: false },
  { id: 'first_students', label: 'Primeiros alunos cadastrados', automated: false },
  { id: 'fga_adhesion', label: 'Adesão FGA paga (se contrato comercial)', automated: false },
  { id: 'training_done', label: 'Treinamento do administrador concluído', automated: false },
];

function normalizeSlug(slug) {
  return String(slug || '').toLowerCase().trim().replace(/[^a-z0-9-]/g, '');
}

function resolveContract(contractType, pricing, overrides = {}) {
  const type = contractType || 'commercial_pilot';
  if (type === 'partnership') {
    return {
      lifecycleStatus: 'partnership',
      setupFeeCents: 0,
      contractedMonthlyCents: 0,
      billingDay: null,
      adhesionPaidAt: null,
      generateSetupInvoice: false,
    };
  }
  const setupFeeCents = overrides.setupFeeCents ?? pricing.setupCents;
  const contractedMonthlyCents = overrides.contractedMonthlyCents ?? pricing.monthlyCents;
  const billingDay = overrides.billingDay ?? 10;
  return {
    lifecycleStatus: type === 'commercial_active' ? 'active' : 'pilot',
    setupFeeCents,
    contractedMonthlyCents,
    billingDay,
    adhesionPaidAt: null,
    generateSetupInvoice: setupFeeCents > 0,
  };
}

async function createFitflowCtAdmin({
  organizationId,
  slug,
  adminName,
  adminEmail,
  adminUsername,
  adminPassword,
}) {
  const normalizedEmail = adminEmail.toLowerCase().trim();
  const username = (adminUsername || normalizedEmail.split('@')[0]).toLowerCase().trim();

  const existingAuth = await pool.query(
    'SELECT id FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
    [normalizedEmail]
  );
  if (existingAuth.rows.length > 0) {
    throw new Error('Este e-mail já está cadastrado. Use outro admin ou vincule manualmente.');
  }

  const usernameConflict = await pool.query(
    'SELECT id FROM auth_users WHERE username = $1 LIMIT 1',
    [username]
  );
  if (usernameConflict.rows.length > 0) {
    throw new Error('Username já em uso. Escolha outro.');
  }

  const passwordHash = await bcrypt.hash(adminPassword, 12);
  const authRes = await pool.query(
    `INSERT INTO auth_users (
       username, email, password_hash, role, app, organization_slug,
       active, needs_password_change, created_at, updated_at
     ) VALUES ($1, $2, $3, 'fitflow_admin', 'fitflow', $4, true, false, NOW(), NOW())
     RETURNING id`,
    [username, normalizedEmail, passwordHash, slug]
  );
  const authId = authRes.rows[0].id;

  await fitflowPool.query(
    `INSERT INTO users (id, token_identifier, name, email, role, organization_id, username, created_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, 'Admin', $4, $5, NOW())`,
    [authId.toString(), adminName || username, normalizedEmail, organizationId, username]
  );

  await pool.query(
    `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
     VALUES ($1, 'fitflow', 'fitflow_admin', $2, NOW())`,
    [authId, slug]
  );

  return { authId, email: normalizedEmail, username };
}

export async function onboardFitflowCt(req, args) {
  requireFlowosAdmin(req);

  const {
    name,
    slug,
    businessType,
    ownerName,
    phone,
    contractType,
    setupFeeCents,
    contractedMonthlyCents,
    billingDay,
    lifecycleNotes,
    adminName,
    adminEmail,
    adminUsername,
    adminPassword,
    branding,
  } = args;

  if (!name?.trim()) throw new Error('Nome do CT é obrigatório.');
  if (!slug?.trim()) throw new Error('Slug do CT é obrigatório.');
  if (!adminEmail?.trim()) throw new Error('E-mail do administrador é obrigatório.');
  if (!adminPassword || String(adminPassword).length < 6) {
    throw new Error('Senha do administrador deve ter ao menos 6 caracteres.');
  }

  const normalizedSlug = normalizeSlug(slug);
  if (!normalizedSlug) throw new Error('Slug inválido.');

  const existingOrg = await fitflowPool.query(
    'SELECT id FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
    [normalizedSlug]
  );
  if (existingOrg.rows.length > 0) {
    throw new Error(`Já existe um CT com o slug "${normalizedSlug}".`);
  }

  const pricing = await getEcosystemPricing();
  const contract = resolveContract(contractType, pricing, {
    setupFeeCents,
    contractedMonthlyCents,
    billingDay,
  });

  const ctCode = Math.floor(1000 + Math.random() * 9000).toString();
  const insertOrgRes = await fitflowPool.query(
    `INSERT INTO organizations (
       id, name, slug, owner_name, phone, subdomain, status, ct_code, business_type,
       lifecycle_status, setup_fee_cents, contracted_monthly_cents, billing_day,
       adhesion_paid_at, lifecycle_notes, created_at
     ) VALUES (
       uuid_generate_v4(), $1, $2, $3, $4, $2, 'active', $5, $6,
       $7, $8, $9, $10, $11, $12, NOW()
     ) RETURNING id, slug, ct_code`,
    [
      name.trim(),
      normalizedSlug,
      ownerName?.trim() || adminName?.trim() || 'Administrador',
      phone?.trim() || null,
      ctCode,
      businessType || 'academia',
      contract.lifecycleStatus,
      contract.setupFeeCents,
      contract.contractedMonthlyCents,
      contract.billingDay,
      contract.adhesionPaidAt,
      lifecycleNotes?.trim() || null,
    ]
  );

  const orgId = insertOrgRes.rows[0].id;
  let brandingSaved = false;

  if (branding && Object.keys(branding).length > 0) {
    const fields = [];
    const values = [];
    let idx = 1;
    const map = {
      appName: 'app_name',
      primaryColor: 'primary_color',
      secondaryColor: 'secondary_color',
      logoUrl: 'logo_url',
      loginVideoUrl: 'login_video_url',
      packageId: 'package_id',
      versionName: 'version_name',
      versionCode: 'version_code',
      serverUrl: 'server_url',
    };
    for (const [key, col] of Object.entries(map)) {
      if (branding[key] !== undefined && branding[key] !== null && branding[key] !== '') {
        fields.push(`${col} = $${idx++}`);
        values.push(branding[key]);
      }
    }
    if (fields.length > 0) {
      values.push(orgId);
      await fitflowPool.query(
        `UPDATE organizations SET ${fields.join(', ')} WHERE id = $${idx}`,
        values
      );
      brandingSaved = true;
    }
  }

  if (contract.generateSetupInvoice) {
    const org = await fitflowPool.query('SELECT * FROM organizations WHERE id = $1', [orgId]);
    if (isFgaBillableCt(org.rows[0])) {
      try {
        await generateSetupInvoice(orgId);
      } catch (e) {
        console.error('[FitFlow Onboard] Erro ao gerar fatura de adesão:', e.message);
      }
    }
  }

  const admin = await createFitflowCtAdmin({
    organizationId: orgId,
    slug: normalizedSlug,
    adminName,
    adminEmail,
    adminUsername,
    adminPassword,
  });

  const checklistState = {};
  for (const item of ONBOARDING_CHECKLIST_TEMPLATE) {
    checklistState[item.id] = item.automated
      ? (item.id === 'branding_saved' ? brandingSaved : true)
      : false;
  }
  if (contract.lifecycleStatus === 'partnership') {
    checklistState.fga_adhesion = true;
  }

  await fitflowPool.query(
    `UPDATE organizations SET onboarding_checklist = $1::jsonb WHERE id = $2`,
    [JSON.stringify(checklistState), orgId]
  ).catch(async () => {
    await fitflowPool.query(
      'ALTER TABLE organizations ADD COLUMN IF NOT EXISTS onboarding_checklist JSONB DEFAULT \'{}\'::jsonb'
    );
    await fitflowPool.query(
      `UPDATE organizations SET onboarding_checklist = $1::jsonb WHERE id = $2`,
      [JSON.stringify(checklistState), orgId]
    );
  });

  return {
    organizationId: orgId,
    slug: normalizedSlug,
    ctCode: insertOrgRes.rows[0].ct_code,
    lifecycleStatus: contract.lifecycleStatus,
    adminEmail: admin.email,
    adminUsername: admin.username,
    checklist: ONBOARDING_CHECKLIST_TEMPLATE,
    checklistState,
  };
}

export async function getOnboardingChecklistForOrg(orgId) {
  const res = await fitflowPool.query(
    'SELECT onboarding_checklist, slug, lifecycle_status FROM organizations WHERE id = $1 LIMIT 1',
    [orgId]
  );
  const row = res.rows[0];
  if (!row) return null;
  return {
    slug: row.slug,
    lifecycleStatus: row.lifecycle_status,
    checklist: ONBOARDING_CHECKLIST_TEMPLATE,
    checklistState: row.onboarding_checklist || {},
  };
}

export async function updateOnboardingChecklistItem(orgId, itemId, done) {
  const current = await getOnboardingChecklistForOrg(orgId);
  if (!current) throw new Error('CT não encontrado.');
  const state = { ...(current.checklistState || {}) };
  state[itemId] = !!done;
  await fitflowPool.query(
    'UPDATE organizations SET onboarding_checklist = $1::jsonb WHERE id = $2',
    [JSON.stringify(state), orgId]
  );
  return { checklistState: state };
}
