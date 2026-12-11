import jwt from 'jsonwebtoken';
import { fitflowPool } from './db_fitflow.js';
import { pool } from './db.js';
import { JWT_SECRET } from './routes/convex_emu_core.js';
import { createPixPayment } from './mercadopago.js';

export const FGA_LATE_GRACE_DAYS = 3;
export const FGA_SETUP_GRACE_DAYS = 7;

const ECOSYSTEM_KEYS = ['fitflow', 'fit_flow'];

export function getFgaExcludedOrgSlugs() {
  const slugs = new Set(['padrao']);
  const opem = (process.env.OPEM_ORGANIZATION_SLUG || 'opemitapipoca').toLowerCase().trim();
  if (opem) slugs.add(opem);
  for (const raw of (process.env.FGA_EXCLUDED_ORG_SLUGS || '').split(',')) {
    const slug = raw.trim().toLowerCase();
    if (slug) slugs.add(slug);
  }
  return slugs;
}

export function isFgaManagedCt(org) {
  if (!org) return false;
  const slug = String(org.slug || org.subdomain || '').toLowerCase();
  if (getFgaExcludedOrgSlugs().has(slug)) return false;
  const businessType = String(org.business_type || '').toLowerCase();
  const lifecycle = String(org.lifecycle_status || '').toLowerCase();
  if (businessType === 'event' || businessType === 'system') return false;
  if (lifecycle === 'event' || lifecycle === 'system') return false;
  return true;
}

export function isFgaBillableCt(org) {
  if (!isFgaManagedCt(org)) return false;
  const lifecycle = String(org.lifecycle_status || '').toLowerCase();
  return lifecycle !== 'partnership';
}

export function requireFlowosAdmin(req) {
  const authHeader = req.headers?.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    throw new Error('Não autorizado.');
  }
  try {
    const payload = jwt.verify(authHeader.substring(7), JWT_SECRET);
    if (payload.role !== 'flowos_admin' && payload.role !== 'alinhamento_admin') {
      throw new Error('Não autorizado.');
    }
    return payload;
  } catch (e) {
    if (e.message === 'Não autorizado.') throw e;
    throw new Error('Não autorizado.');
  }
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

function getTodayDateOnly() {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

function daysBetweenDateOnly(fromDateOnly, toDateOnly) {
  const [fy, fm, fd] = fromDateOnly.split('-').map(Number);
  const [ty, tm, td] = toDateOnly.split('-').map(Number);
  const fromMs = Date.UTC(fy, fm - 1, fd);
  const toMs = Date.UTC(ty, tm - 1, td);
  return Math.floor((toMs - fromMs) / (24 * 60 * 60 * 1000));
}

function addMonthsToReferenceMonth(referenceMonth, months = 1) {
  const [year, month] = referenceMonth.split('-').map(Number);
  const date = new Date(year, month - 1 + months, 1);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
}

function currentReferenceMonth() {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
}

function resolveInvoiceType(row) {
  if (row.invoice_type) return row.invoice_type;
  const plan = String(row.plan_name || '').toLowerCase();
  if (plan.includes('addon')) return 'addon';
  if (plan === 'setup' || plan === 'adesao') return 'setup';
  if (plan === 'monthly' || plan === 'mensalidade') return 'monthly';
  return 'upgrade';
}

export async function getEcosystemPricing() {
  for (const key of ECOSYSTEM_KEYS) {
    const res = await pool.query(
      'SELECT monthly_price, setup_fee FROM ecosystem_configs WHERE ecosystem = $1 LIMIT 1',
      [key]
    );
    if (res.rows[0]) {
      const monthly = parseFloat(res.rows[0].monthly_price) || 129.9;
      const setup = parseFloat(res.rows[0].setup_fee) || 0;
      return {
        monthlyCents: Math.round(monthly * 100),
        setupCents: Math.round(setup * 100),
      };
    }
  }
  return { monthlyCents: 12990, setupCents: 0 };
}

export async function getOrganizationById(orgId) {
  const res = await fitflowPool.query('SELECT * FROM organizations WHERE id = $1 LIMIT 1', [orgId]);
  return res.rows[0] || null;
}

export function mapOrgRowForAdmin(row, extras = {}) {
  if (!row) return null;
  return {
    _id: row.id,
    id: row.id,
    name: row.name,
    slug: row.slug || row.subdomain,
    subdomain: row.subdomain,
    status: row.status,
    platformPlan: row.platform_plan || 'basico',
    lifecycleStatus: row.lifecycle_status || 'active',
    contractedMonthlyCents: row.contracted_monthly_cents || 0,
    setupFeeCents: row.setup_fee_cents || 0,
    billingDay: row.billing_day || 10,
    adhesionPaidAt: row.adhesion_paid_at,
    pilotEndsAt: row.pilot_ends_at,
    lifecycleNotes: row.lifecycle_notes,
    closedAt: row.closed_at,
    createdAt: row.created_at,
    businessType: row.business_type,
    ownerName: row.owner_name || null,
    phone: row.phone || null,
    logoUrl: row.logo_url || null,
    primaryColor: row.primary_color || null,
    secondaryColor: row.secondary_color || null,
    appName: row.app_name || null,
    packageId: row.package_id || null,
    versionName: row.version_name || null,
    versionCode: row.version_code || null,
    loginVideoUrl: row.login_video_url || null,
    ...extras,
  };
}

export async function generateSetupInvoice(orgId) {
  const org = await getOrganizationById(orgId);
  if (!org) throw new Error('Organização não encontrada.');
  if (!isFgaBillableCt(org)) return null;

  const existing = await fitflowPool.query(
    `SELECT id FROM fit_invoices
     WHERE organization_id = $1 AND invoice_type = 'setup' AND status IN ('pending', 'paid')
     LIMIT 1`,
    [orgId]
  );
  if (existing.rows.length > 0) {
    return existing.rows[0].id;
  }

  const pricing = await getEcosystemPricing();
  const amountCents = org.setup_fee_cents > 0 ? org.setup_fee_cents : pricing.setupCents;
  if (amountCents <= 0) return null;

  const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);
  const insertRes = await fitflowPool.query(
    `INSERT INTO fit_invoices (
       id, organization_id, plan_name, amount_cents, status,
       invoice_type, due_date, created_at, updated_at
     ) VALUES (
       uuid_generate_v4(), $1, 'setup', $2, 'pending',
       'setup', $3, NOW(), NOW()
     ) RETURNING id`,
    [orgId, amountCents, dueDate]
  );
  return insertRes.rows[0]?.id || null;
}

export async function generateMonthlyInvoice(orgId, referenceMonth = currentReferenceMonth()) {
  const org = await getOrganizationById(orgId);
  if (!org) throw new Error('Organização não encontrada.');
  if (!isFgaBillableCt(org)) return null;

  const lifecycle = org.lifecycle_status || 'active';
  if (!['active', 'pilot'].includes(lifecycle)) return null;

  const existing = await fitflowPool.query(
    `SELECT id FROM fit_invoices
     WHERE organization_id = $1 AND invoice_type = 'monthly' AND reference_month = $2
     LIMIT 1`,
    [orgId, referenceMonth]
  );
  if (existing.rows.length > 0) return existing.rows[0].id;

  const pricing = await getEcosystemPricing();
  const amountCents = org.contracted_monthly_cents > 0
    ? org.contracted_monthly_cents
    : pricing.monthlyCents;
  if (amountCents <= 0) return null;

  const billingDay = Math.min(Math.max(Number(org.billing_day) || 10, 1), 28);
  const [year, month] = referenceMonth.split('-').map(Number);
  const lastDay = new Date(year, month, 0).getDate();
  const day = Math.min(billingDay, lastDay);
  const dueDate = new Date(year, month - 1, day, 23, 59, 59);

  const insertRes = await fitflowPool.query(
    `INSERT INTO fit_invoices (
       id, organization_id, plan_name, amount_cents, status,
       invoice_type, due_date, reference_month, created_at, updated_at
     ) VALUES (
       uuid_generate_v4(), $1, 'monthly', $2, 'pending',
       'monthly', $3, $4, NOW(), NOW()
     ) RETURNING id`,
    [orgId, amountCents, dueDate, referenceMonth]
  );
  return insertRes.rows[0]?.id || null;
}

export async function generateNextMonthlyAfterPayment(invoice) {
  if (!invoice?.organization_id) return null;
  const ref = invoice.reference_month || currentReferenceMonth();
  const nextMonth = addMonthsToReferenceMonth(ref, 1);
  return generateMonthlyInvoice(invoice.organization_id, nextMonth);
}

export async function generateMonthlyInvoicesBatch({ billingDay = null } = {}) {
  const today = new Date();
  const day = billingDay ?? today.getDate();
  const referenceMonth = currentReferenceMonth();

  const excluded = [...getFgaExcludedOrgSlugs()];
  const orgsRes = await fitflowPool.query(
    `SELECT id FROM organizations
     WHERE lifecycle_status IN ('active', 'pilot')
       AND status = 'active'
       AND business_type NOT IN ('event', 'system')
       AND lifecycle_status NOT IN ('event', 'system')
       AND LOWER(COALESCE(slug, '')) <> ALL($2::text[])
       AND COALESCE(billing_day, 10) = $1`,
    [day, excluded]
  );

  let created = 0;
  for (const row of orgsRes.rows) {
    const id = await generateMonthlyInvoice(row.id, referenceMonth);
    if (id) created += 1;
  }
  return { created, referenceMonth, billingDay: day };
}

export async function getFitflowSubscription(orgId) {
  const org = await getOrganizationById(orgId);
  if (!org) {
    return {
      isBlocked: true,
      daysOverdue: 0,
      hasPendingSetup: false,
      hasPendingMonthly: false,
      lifecycleStatus: 'closed',
      pendingInvoiceId: null,
    };
  }

  if (!isFgaManagedCt(org)) {
    return {
      isBlocked: false,
      daysOverdue: 0,
      hasPendingSetup: false,
      hasPendingMonthly: false,
      lifecycleStatus: org.lifecycle_status || 'event',
      pendingInvoiceId: null,
      blockReason: null,
      adhesionPaidAt: org.adhesion_paid_at,
      pilotEndsAt: org.pilot_ends_at,
    };
  }

  if (!isFgaBillableCt(org)) {
    return {
      isBlocked: false,
      daysOverdue: 0,
      hasPendingSetup: false,
      hasPendingMonthly: false,
      lifecycleStatus: org.lifecycle_status || 'partnership',
      pendingInvoiceId: null,
      blockReason: null,
      adhesionPaidAt: null,
      pilotEndsAt: org.pilot_ends_at,
      isPartnership: true,
    };
  }

  const lifecycleStatus = org.lifecycle_status || 'active';
  const todayOnly = getTodayDateOnly();

  if (lifecycleStatus === 'closed' || lifecycleStatus === 'paused' || org.status === 'inactive') {
    return {
      isBlocked: true,
      daysOverdue: 0,
      hasPendingSetup: false,
      hasPendingMonthly: false,
      lifecycleStatus,
      pendingInvoiceId: null,
      blockReason: lifecycleStatus === 'paused' ? 'paused' : 'inactive',
    };
  }

  const pendingRes = await fitflowPool.query(
    `SELECT * FROM fit_invoices
     WHERE organization_id = $1 AND status = 'pending'
     ORDER BY due_date ASC NULLS LAST, created_at ASC`,
    [orgId]
  );

  let hasPendingSetup = false;
  let hasPendingMonthly = false;
  let daysOverdue = 0;
  let pendingInvoiceId = null;
  let blockReason = null;

  for (const inv of pendingRes.rows) {
    const type = resolveInvoiceType(inv);
    const dueDateOnly = formatDateOnly(inv.due_date);
    const overdue = dueDateOnly ? daysBetweenDateOnly(dueDateOnly, todayOnly) : 0;

    if (type === 'setup') {
      hasPendingSetup = true;
      if (!pendingInvoiceId) pendingInvoiceId = inv.id;
      if (overdue > FGA_SETUP_GRACE_DAYS) {
        daysOverdue = Math.max(daysOverdue, overdue);
        blockReason = 'setup_overdue';
      }
    } else if (type === 'monthly') {
      hasPendingMonthly = true;
      if (!pendingInvoiceId) pendingInvoiceId = inv.id;
      if (overdue > FGA_LATE_GRACE_DAYS) {
        daysOverdue = Math.max(daysOverdue, overdue);
        blockReason = 'monthly_overdue';
      }
    }
  }

  const adhesionRequired = !org.adhesion_paid_at && (org.setup_fee_cents || 0) > 0;
  const setupUnpaid = hasPendingSetup && !org.adhesion_paid_at;

  let isBlocked = false;
  if (blockReason === 'monthly_overdue') {
    isBlocked = true;
  } else if (blockReason === 'setup_overdue' && lifecycleStatus !== 'pilot') {
    isBlocked = true;
  } else if (lifecycleStatus === 'active' && adhesionRequired && setupUnpaid) {
    const setupInv = pendingRes.rows.find((i) => resolveInvoiceType(i) === 'setup');
    const due = setupInv ? formatDateOnly(setupInv.due_date) : null;
    if (due && daysBetweenDateOnly(due, todayOnly) > FGA_SETUP_GRACE_DAYS) {
      isBlocked = true;
      blockReason = 'setup_overdue';
    }
  }

  return {
    isBlocked,
    daysOverdue,
    hasPendingSetup,
    hasPendingMonthly,
    lifecycleStatus,
    pendingInvoiceId,
    blockReason,
    adhesionPaidAt: org.adhesion_paid_at,
    pilotEndsAt: org.pilot_ends_at,
  };
}

export async function processFitflowInvoicePaid(invoice) {
  const type = resolveInvoiceType(invoice);

  if (type === 'setup') {
    await fitflowPool.query(
      `UPDATE organizations SET adhesion_paid_at = NOW() WHERE id = $1`,
      [invoice.organization_id]
    );
    return;
  }

  if (type === 'monthly') {
    await generateNextMonthlyAfterPayment(invoice);
    return;
  }

  if (invoice.plan_name === 'site-addon') {
    await fitflowPool.query(
      'UPDATE organizations SET site_enabled = TRUE WHERE id = $1',
      [invoice.organization_id]
    );
    return;
  }
  if (invoice.plan_name === 'events-addon') {
    await fitflowPool.query(
      'UPDATE organizations SET events_enabled = TRUE WHERE id = $1',
      [invoice.organization_id]
    );
    return;
  }
  if (invoice.plan_name === 'sponsors-addon') {
    await fitflowPool.query(
      'UPDATE organizations SET sponsors_enabled = TRUE WHERE id = $1',
      [invoice.organization_id]
    );
    return;
  }
  if (invoice.plan_name === 'store-addon') {
    await fitflowPool.query(
      'UPDATE organizations SET store_enabled = TRUE WHERE id = $1',
      [invoice.organization_id]
    );
    return;
  }

  if (type === 'upgrade' && invoice.plan_name) {
    await fitflowPool.query(
      'UPDATE organizations SET platform_plan = $1 WHERE id = $2',
      [invoice.plan_name, invoice.organization_id]
    );
  }
}

export async function createPixForInvoice(invoice, email, name) {
  const amount = (invoice.amount_cents || 0) / 100;
  const type = resolveInvoiceType(invoice);
  const description = type === 'setup'
    ? 'Adesão FitFlow - FGA OS'
    : type === 'monthly'
      ? `Mensalidade FitFlow ${invoice.reference_month || ''}`.trim()
      : `FitFlow - ${invoice.plan_name}`;

  let paymentData;
  try {
    paymentData = await createPixPayment(amount, description, email, name || 'Cliente FitFlow');
  } catch (e) {
    console.error('[FitFlow FGA Billing] Erro ao criar PIX:', e.message);
    paymentData = {
      paymentId: `fake_${Date.now()}`,
      qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback',
      qrCodeBase64: 'fake_base64_data',
      mpAccountUsed: 0,
    };
  }

  await fitflowPool.query(
    `UPDATE fit_invoices
     SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
     WHERE id = $5`,
    [
      paymentData.paymentId,
      paymentData.qrCode,
      paymentData.qrCodeBase64,
      paymentData.mpAccountUsed,
      invoice.id,
    ]
  );

  return {
    subscriptionPaymentId: invoice.id,
    mercadopagoQrCode: paymentData.qrCode,
    mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
    amountCents: invoice.amount_cents,
    isPaid: false,
  };
}

export async function getFitflowBillingDashboard() {
  const excluded = [...getFgaExcludedOrgSlugs()];
  const orgsRes = await fitflowPool.query(
    `SELECT lifecycle_status, COUNT(*)::int AS count
     FROM organizations
     WHERE business_type != 'event'
       AND lifecycle_status != 'event'
       AND LOWER(COALESCE(slug, '')) <> ALL($1::text[])
     GROUP BY lifecycle_status`,
    [excluded]
  );
  const lifecycleCounts = { active: 0, pilot: 0, partnership: 0, paused: 0, closed: 0 };
  for (const row of orgsRes.rows) {
    const key = row.lifecycle_status || 'active';
    lifecycleCounts[key] = row.count;
  }

  const mrrRes = await fitflowPool.query(
    `SELECT COALESCE(SUM(contracted_monthly_cents), 0)::int AS mrr_cents
     FROM organizations
     WHERE lifecycle_status IN ('active', 'pilot')
       AND status = 'active'
       AND business_type NOT IN ('event', 'system')
       AND lifecycle_status NOT IN ('event', 'system')
       AND LOWER(COALESCE(slug, '')) <> ALL($1::text[])`,
    [excluded]
  );
  const mrrCents = mrrRes.rows[0]?.mrr_cents || 0;

  const monthStart = new Date();
  monthStart.setDate(1);
  monthStart.setHours(0, 0, 0, 0);

  const revenueRes = await fitflowPool.query(
    `SELECT
       COALESCE(SUM(CASE WHEN invoice_type = 'setup' THEN amount_cents ELSE 0 END), 0)::int AS setup_cents,
       COALESCE(SUM(CASE WHEN invoice_type = 'monthly' THEN amount_cents ELSE 0 END), 0)::int AS monthly_cents,
       COUNT(*) FILTER (WHERE status = 'pending')::int AS pending_count
     FROM fit_invoices
     WHERE status = 'paid' AND paid_at >= $1`,
    [monthStart]
  );

  let overdueCount = 0;
  const activeOrgs = await fitflowPool.query(
    `SELECT id FROM organizations
     WHERE lifecycle_status IN ('active', 'pilot')
       AND status = 'active'
       AND business_type NOT IN ('event', 'system')
       AND lifecycle_status NOT IN ('event', 'system')
       AND LOWER(COALESCE(slug, '')) <> ALL($1::text[])`,
    [excluded]
  );
  for (const org of activeOrgs.rows) {
    const sub = await getFitflowSubscription(org.id);
    if (sub.isBlocked) overdueCount += 1;
  }

  return {
    mrrCents,
    mrr: mrrCents / 100,
    lifecycleCounts,
    revenueThisMonth: {
      setupCents: revenueRes.rows[0]?.setup_cents || 0,
      monthlyCents: revenueRes.rows[0]?.monthly_cents || 0,
      setup: (revenueRes.rows[0]?.setup_cents || 0) / 100,
      monthly: (revenueRes.rows[0]?.monthly_cents || 0) / 100,
    },
    pendingInvoices: revenueRes.rows[0]?.pending_count || 0,
    overdueCount,
  };
}

export async function listOrganizationsAdmin() {
  const { rows } = await fitflowPool.query(
    `SELECT o.*,
            (SELECT COUNT(*)::int FROM fit_app_clients c WHERE c.organization_id = o.id) AS install_count,
            (SELECT status FROM fit_invoices i
             WHERE i.organization_id = o.id AND i.invoice_type = 'setup'
             ORDER BY i.created_at DESC LIMIT 1) AS setup_invoice_status,
            (SELECT status FROM fit_invoices i
             WHERE i.organization_id = o.id AND i.invoice_type = 'monthly' AND i.status = 'pending'
             ORDER BY i.due_date ASC LIMIT 1) AS monthly_invoice_status
     FROM organizations o
     ORDER BY o.created_at DESC`
  );

  const result = [];
  for (const row of rows) {
    if (!isFgaManagedCt(row)) continue;
    const sub = await getFitflowSubscription(row.id);
    result.push(mapOrgRowForAdmin(row, {
      installCount: row.install_count || 0,
      setupInvoiceStatus: row.setup_invoice_status,
      monthlyInvoiceStatus: row.monthly_invoice_status,
      isBlocked: sub.isBlocked,
      isOverdue: sub.isBlocked && !!sub.blockReason?.includes('overdue'),
    }));
  }
  return result;
}
