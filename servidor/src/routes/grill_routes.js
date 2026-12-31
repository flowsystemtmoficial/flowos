import { offlineAgeMs, offlineOperator } from '../grill/offline_context.js';
import { grillPool } from '../db_grill.js';
import {
  CAIXA_JA_ABERTO_MSG,
  normalizeCaixaId,
  normalizeOpenedAt,
  openingComparison,
  translateOpenCaixaError,
} from '../grill/caixa_opening.js';
import { unauthorizedError } from '../grill/auth_error.js';
import { operatorName } from '../grill/operator_name.js';
import { businessDateSql, normalizeBusinessDate } from '../grill/business_day.js';
import { assertCashier, canHandleMoney } from '../grill/cashier_rules.js';
import { normalizeCancelReasonText } from '../grill/store_catalogs.js';
import {
  CATEGORY_HIDDEN_SQL,
  assertCategoryNameFree,
  ensureMenuCategoriesTable,
  normalizeCategoryName,
  renameCategory,
} from '../grill/menu_categories.js';
import { pool } from '../db.js';
import { toConvex, getGrillUserFromRequest, getUserEmailFromRequest, JWT_SECRET } from './convex_emu_core.js';
import { createPixPayment } from '../mercadopago.js';
import { syncPlatformAccessFromGtInvoice } from '../billing_helpers.js';
import { GRILL_PLAN_ENUM } from '../grill_plans.js';
import { currentGrillPrices } from '../grill/plan_prices.js';
import { buildGrillOperation } from '../mentor/grill-operation.js';
import jwt from 'jsonwebtoken';
import {
  grillPdvQueries,
  grillPdvMutations,
  closeTableWithSale,
  closeCaixaWithSummary,
} from './grill_pdv_routes.js';
import { ensureGrillPdvSchema, requireOpenCaixa, getOpenCaixa, listTablePaymentRows } from './grill_pdv_schema.js';
import { normalizeGrillSlug } from '../grill/web_slug.js';
import {
  normalizeOptionGroups, parseOptionGroups, normalizeOptionGroupDef, buildItemProjection, importLegacyGroups,
} from '../grill/menu_options.js';
import { createGrillAdminHandlers, enrichRestaurantList, ensureGrillAdminSchema } from '../grill/platform_admin.js';
import { recordHeartbeat, recordErrors, buildPdvOverview } from './grill_pdv_telemetry.js';
import { createGrillPanelSchema } from '../grill/panel_schema.js';
import { createGrillTicketHandlers } from '../grill/support_tickets.js';
import { createGrillCatalog } from '../grill/plan_catalog.js';
import { createGrillDatabase } from '../grill/database.js';
import { createGrillAppClients } from '../grill/app_clients.js';
import { createGrillSitesOverview } from '../grill/sites_overview.js';
import { readServiceFeePercent } from '../grill/service_fee.js';
import {
  isGrillOrgAdmin,
  normalizePermissions,
  parseStoredPermissions,
  validateNewPassword,
  restrictToOrgAdmin,
} from '../grill/employee_access.js';

// ─── Helpers de billing para GrillFlow ────────────────────────────────────────

async function upsertGrillGtClient(email, displayName) {
  const existing = await pool.query(
    'SELECT id, name FROM gt_clients WHERE email = $1 LIMIT 1',
    [email]
  );
  if (existing.rows.length > 0) {
    return existing.rows[0].id;
  }
  const tempDoc = `GT_${email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);
  const result = await pool.query(
    `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, '', 'active', 'GrillFlow user', NOW(), NOW())
     RETURNING id`,
    [displayName || email.split('@')[0], tempDoc, email]
  );
  console.log(`[GrillBilling] gt_client criado automaticamente para ${email}`);
  return result.rows[0].id;
}

// Guard das ações de plataforma (organizações e usuários de todos os clientes GrillFlow).
// Mesmos papéis de plataforma do ImobGrowth (IMOB_ADMIN_ROLES): o painel Triforce usa alinhamento_admin.
export const GRILL_PLATFORM_ADMIN_ROLES = new Set(['admin', 'flowos_admin', 'alinhamento_admin']);

// O papel primário em auth_users pode ser outro (ex.: tracker_user) enquanto o acesso de
// plataforma vem de user_app_access (flowos/alinhamento), como no ImobGrowth.
async function hasPlatformAdminAppAccess(email) {
  if (!email) return false;
  const res = await pool.query(
    `SELECT 1
       FROM user_app_access a
       JOIN auth_users u ON u.id = a.user_id
      WHERE LOWER(u.email) = LOWER($1)
        AND a.app IN ('flowos', 'alinhamento')
        AND a.role = ANY($2)
      LIMIT 1`,
    [email, ['flowos_admin', 'alinhamento_admin']],
  );
  return res.rows.length > 0;
}

export async function requireGrillPlatformAdmin(req) {
  const grillUser = await getGrillUserFromRequest(req);
  const allowed =
    !!grillUser &&
    (GRILL_PLATFORM_ADMIN_ROLES.has(grillUser.role) ||
      (await hasPlatformAdminAppAccess(grillUser.email)));
  if (!allowed) {
    const err = new Error('Acesso restrito ao administrador da plataforma.');
    err.statusCode = 403;
    throw err;
  }
  return grillUser;
}

async function fetchGrillAuthRow(email) {
  if (!email) return null;
  const result = await pool.query(
    'SELECT id, username, name, phone, photo_url, grill_os_plan, grill_os_paid_until, role FROM auth_users WHERE email = $1 LIMIT 1',
    [email.toLowerCase().trim()]
  );
  const row = result.rows[0] || null;
  if (row) {
    // Consulta separada: se a coluna ainda não existir, o login segue com o padrão do cargo.
    try {
      const perms = await pool.query('SELECT grill_permissions FROM auth_users WHERE id = $1', [row.id]);
      row.grill_permissions = perms.rows[0]?.grill_permissions ?? null;
    } catch {
      row.grill_permissions = null;
    }
  }
  return row;
}

// Foto cadastrada no funcionário, para quem não tem foto na conta. Nunca derruba o login.
async function fetchEmployeeAvatar(orgSlug, email) {
  try {
    const result = await grillPool.query(
      `SELECT nome, login_email, avatar_url FROM grill_employees
        WHERE organization_slug = $1 AND COALESCE(avatar_url, '') <> ''`,
      [orgSlug]
    );
    const target = String(email || '').toLowerCase();
    const slugLower = orgSlug.toLowerCase();
    // Mesmo critério de grill:getEmployees: login_email, ou e-mail derivado do nome nas contas antigas.
    const match = result.rows.find((r) => {
      if (r.login_email) return String(r.login_email).toLowerCase() === target;
      const guess = generateUsernameFromName(r.nome);
      return !!guess && `${guess}@${slugLower}.com` === target;
    });
    const url = match?.avatar_url || null;
    // Placeholder gravado pelo app web quando não há foto.
    return url && !url.includes('i.pravatar.cc') ? url : null;
  } catch (err) {
    console.error('[GrillFlow Server] Erro ao buscar foto do funcionário:', err.message);
    return null;
  }
}

function buildGrillUserProfile(grillUser, authRow, planFields) {
  return {
    email: grillUser.email,
    role: grillUser.role,
    name: authRow?.name || null,
    phone: authRow?.phone || '',
    username: authRow?.username || null,
    photoUrl: authRow?.photo_url || null,
    // null = padrão do cargo; lista = só esses módulos (admin ignora no cliente).
    permissions: parseStoredPermissions(authRow?.grill_permissions),
    ...planFields,
  };
}

function buildGrillPlanFields(authRow) {
  const paidUntil = authRow?.grill_os_paid_until ? new Date(authRow.grill_os_paid_until).getTime() : null;
  return {
    grillOsPlan: authRow?.grill_os_plan || 'GrillOsPlan.pdvOnly',
    grillOsPlanExpired: paidUntil != null ? paidUntil < Date.now() : false,
    grillOsPaidUntil: paidUntil,
  };
}

function mapCargoToAuthRole(cargo) {
  const normalized = (cargo || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '');
  if (normalized.includes('gerente')) return 'grill_admin';
  if (normalized.includes('caixa')) return 'grill_caixa';
  if (normalized.includes('churrasqueiro') || normalized.includes('cozinha')) return 'grill_cozinheiro';
  return 'grill_garcom';
}

function authAppLabel(app) {
  switch (app) {
    case 'fitflow': return 'FitFlow';
    case 'grillflow': return 'GrillFlow';
    case 'barberflow': return 'Agenda OS';
    case 'guardian':
    case 'tracker': return 'Sentinela GPS';
    case 'flowos': return 'FlowOS';
    default: return app || 'outro produto';
  }
}

function generateUsernameFromName(fullName) {
  const parts = (fullName || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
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
  return base.replace(/[^a-z0-9.]/g, '');
}

/**
 * Exige administrador da organização e resolve o login (auth_users) do colaborador, sempre
 * dentro da mesma organização. Nunca alcança contas de outra loja nem de plataforma.
 */
async function resolveManagedEmployeeAccount(req, employeeId) {
  const grillUser = await getGrillUserFromRequest(req);
  if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
  if (!isGrillOrgAdmin(grillUser.role)) {
    const err = new Error('Apenas administradores podem gerenciar usuários.');
    err.statusCode = 403;
    throw err;
  }
  if (!employeeId) throw new Error('Colaborador é obrigatório.');

  const empRes = await grillPool.query(
    'SELECT id, nome, login_email, ativo FROM grill_employees WHERE id = $1 AND organization_slug = $2 LIMIT 1',
    [employeeId, grillUser.orgSlug]
  );
  const emp = empRes.rows[0];
  if (!emp) throw new Error('Colaborador não encontrado.');

  const account = await findEmployeeAccount(grillUser.orgSlug, emp);
  if (!account) throw new Error('Este colaborador ainda não tem login.');
  return { grillUser, employee: emp, account };
}

/** Login (auth_users) do funcionário, só dentro da própria loja; `null` se não tiver. */
async function findEmployeeAccount(orgSlug, emp) {
  const slugLower = orgSlug.toLowerCase();
  const guess = generateUsernameFromName(emp.nome);
  const email = (emp.login_email || (guess ? `${guess}@${slugLower}.com` : '')).toLowerCase();
  if (!email) return null;

  // E-mail deduzido do nome que já está vinculado a outro funcionário não é deste.
  if (!emp.login_email) {
    const linked = await grillPool.query(
      'SELECT 1 FROM grill_employees WHERE organization_slug = $1 AND LOWER(login_email) = $2 AND id <> $3 LIMIT 1',
      [orgSlug, email, emp.id]
    );
    if (linked.rows.length > 0) return null;
  }

  const authRes = await pool.query(
    `SELECT id, email, role, app, organization_slug, active FROM auth_users
      WHERE LOWER(email) = $1 AND app = 'grillflow' AND LOWER(COALESCE(organization_slug, '')) = $2
      LIMIT 1`,
    [email, slugLower]
  );
  const account = authRes.rows[0];
  // Login desativado sem vínculo é sobra de um funcionário removido, não deste.
  if (!account || (!emp.login_email && account.active === false)) return null;
  return String(account.role || '').startsWith('grill_') ? account : null;
}

/**
 * Funcionário e login que acompanha a ficha dele. A conta de quem está operando e a do dono
 * nunca são alteradas pela tela de equipe.
 */
async function employeeWithSyncableAccount(grillUser, employeeId) {
  const empRes = await grillPool.query(
    'SELECT id, nome, login_email, ativo FROM grill_employees WHERE id = $1 AND organization_slug = $2 LIMIT 1',
    [employeeId, grillUser.orgSlug]
  );
  const employee = empRes.rows[0] || null;
  let account = employee ? await findEmployeeAccount(grillUser.orgSlug, employee) : null;
  if (account) {
    const email = String(account.email).toLowerCase();
    const owner = await grillPool.query(
      "SELECT 1 FROM grill_users WHERE LOWER(email) = $1 AND role = 'owner' LIMIT 1",
      [email]
    );
    if (email === String(grillUser.email).toLowerCase() || owner.rows.length > 0) account = null;
  }
  return { employee, account };
}

function isGarcomCargo(cargo) {
  const normalized = (cargo || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '');
  return normalized.includes('garcom');
}

function isCaixaCargo(cargo) {
  const normalized = (cargo || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '');
  return normalized.includes('caixa');
}

function mapGrillOrganizationRow(r) {
  return {
    _id: r.id,
    name: r.name,
    slug: r.slug,
    created_at: r.created_at,
    logoUrl: r.logo_url || '',
    primaryColor: r.primary_color || '#FF4500',
    secondaryColor: r.secondary_color || '#FFB300',
    appName: r.app_name || r.name,
    packageId: r.package_id || `com.grillflow.${r.slug}_app`,
    versionName: r.version_name || '1.0.0',
    versionCode: r.version_code ?? 1,
    loginVideoUrl: r.login_video_url || '',
  };
}

// Garantir colunas de whitelabel na tabela organizations
grillPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS app_name VARCHAR(100)').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna app_name em organizations:', err.message);
});
grillPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS package_id VARCHAR(100)').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna package_id em organizations:', err.message);
});
grillPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS primary_color VARCHAR(7) DEFAULT '#FF4500'").catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna primary_color em organizations:', err.message);
});
grillPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS secondary_color VARCHAR(7) DEFAULT '#FFB300'").catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna secondary_color em organizations:', err.message);
});
grillPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS logo_url VARCHAR(512)').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna logo_url em organizations:', err.message);
});
grillPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS login_video_url VARCHAR(512)').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna login_video_url em organizations:', err.message);
});
grillPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_name VARCHAR(20) DEFAULT '1.0.0'").catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna version_name em organizations:', err.message);
});
grillPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_code INTEGER DEFAULT 1').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna version_code em organizations:', err.message);
});

// Permissões por usuário (Usuários e permissões). Aditivo e idempotente; NULL = padrão do cargo.
pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS grill_permissions JSONB').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna grill_permissions em auth_users:', err.message);
});
grillPool.query('ALTER TABLE grill_employees ADD COLUMN IF NOT EXISTS login_email VARCHAR(255)').catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir coluna login_email em grill_employees:', err.message);
});

// Colunas de gestão do Growth Restaurante (status, cobrança, contato). Aditivo e idempotente.
ensureGrillAdminSchema(grillPool).catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir colunas de gestão em organizations:', err.message);
});

const grillAdmin = createGrillAdminHandlers({ grillPool, pool, requireAdmin: requireGrillPlatformAdmin });

// Painel de gestão do ChefGrowth: chamados, precificação e banco de dados.
const grillPanelReady = createGrillPanelSchema({ grillPool, pool });
grillPanelReady().catch(err => {
  console.error('[GrillFlow Server] Erro ao garantir tabelas do painel:', err.message);
});
const panelDeps = { grillPool, pool, requireAdmin: requireGrillPlatformAdmin, ready: grillPanelReady };
const grillTickets = createGrillTicketHandlers({ ...panelDeps, getUser: getGrillUserFromRequest });
export const grillCatalog = createGrillCatalog(panelDeps);
const grillDb = createGrillDatabase(panelDeps);
const grillSites = createGrillSitesOverview(panelDeps);
const grillAppClients = createGrillAppClients({ ...panelDeps, getUser: getGrillUserFromRequest });

function optionGroupRowToDto(r) {
  return {
    id: r.id,
    nome: r.nome,
    tipo: r.tipo,
    obrigatorio: r.obrigatorio === true,
    min: Number(r.min) || 0,
    max: Number(r.max) || 0,
    ativo: r.ativo !== false,
    opcoes: parseOptionGroups(r.opcoes),
    produtoIds: parseOptionGroups(r.produto_ids).map(String),
  };
}

/** Reconstrói grill_menu_items.option_groups (lido pelo PDV) dos produtos afetados a partir dos grupos globais. */
async function reprojectOptionGroups(client, orgSlug, productIds) {
  const ids = [...productIds].map(String).filter(Boolean);
  if (ids.length === 0) return;
  const { rows } = await client.query('SELECT * FROM grill_option_groups WHERE organization_slug = $1', [orgSlug]);
  const groups = rows.map(optionGroupRowToDto);
  for (const id of ids) {
    await client.query(
      'UPDATE grill_menu_items SET option_groups = $1::jsonb, updated_at = NOW() WHERE id::text = $2 AND organization_slug = $3',
      [JSON.stringify(buildItemProjection(groups, id)), id, orgSlug]
    );
  }
}

/** Produtos que já aparecem em alguma venda da loja: pelo id ou, em vendas sem id, pelo nome. */
async function soldMenuItems(orgSlug) {
  const { rows } = await grillPool.query(
    `SELECT DISTINCT si.menu_item_id::text AS id,
            CASE WHEN si.menu_item_id IS NULL THEN lower(trim(si.product_name)) END AS nome
       FROM grill_sale_items si
       JOIN grill_sales s ON s.id = si.sale_id
      WHERE s.organization_slug = $1`,
    [orgSlug]
  );
  const ids = new Set(rows.map((r) => r.id).filter(Boolean));
  const names = new Set(rows.map((r) => r.nome).filter(Boolean));
  return {
    has: (item) => ids.has(String(item.id)) || names.has(String(item.nome ?? '').trim().toLowerCase()),
  };
}

export const grillQueries = {
  ...grillAdmin.queries,
  ...grillTickets.queries,
  ...grillCatalog.queries,
  ...grillAppClients.queries,
  ...grillSites.queries,
  'grill_billing:getPrices': async () => currentGrillPrices(grillPool),
  'grill:adminDbTables': grillDb.adminDbTables,
  'grill:adminDbRows': grillDb.adminDbRows,
  'grill:adminDbDeletePreview': grillDb.adminDbDeletePreview,
  'grill:getUserContext': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser) {
      throw unauthorizedError('Não autenticado');
    }

    const authRow = await fetchGrillAuthRow(grillUser.email);
    const planFields = buildGrillPlanFields(authRow);

    const isGlobalGrillAdmin =
      (grillUser.role === 'admin' || grillUser.role === 'grill_admin') && !grillUser.orgSlug;

    if (isGlobalGrillAdmin) {
      return {
        user: {
          ...buildGrillUserProfile({ ...grillUser, role: 'admin' }, authRow, planFields),
          role: 'admin',
        },
        organization: null,
      };
    }
    if (!grillUser.orgSlug) {
      return {
        user: {
          ...buildGrillUserProfile({ ...grillUser, role: null }, authRow, planFields),
          role: null,
        },
        organization: null,
      };
    }

    await ensureGrillAdminSchema(grillPool);
    const orgRes = await grillPool.query(
      'SELECT id, name, slug, status FROM organizations WHERE slug = $1 LIMIT 1',
      [grillUser.orgSlug]
    );
    const org = orgRes.rows[0] || null;
    // Restaurante suspenso pelo admin da plataforma (Triforce › Clientes): app bloqueado.
    if (org?.status === 'suspended' && !GRILL_PLATFORM_ADMIN_ROLES.has(grillUser.role)) {
      const err = new Error('Conta suspensa. Fale com o suporte para reativar o acesso.');
      err.statusCode = 403;
      throw err;
    }
    const profile = buildGrillUserProfile(grillUser, authRow, planFields);
    if (!profile.photoUrl) {
      profile.photoUrl = await fetchEmployeeAvatar(grillUser.orgSlug, grillUser.email);
    }
    return {
      user: profile,
      orgSlug: grillUser.orgSlug,
      organization: org
        ? { _id: org.id, name: org.name, slug: org.slug }
        : { _id: null, name: grillUser.orgSlug, slug: grillUser.orgSlug },
    };
  },

  'grill_billing:getSubscription': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw unauthorizedError('Não autenticado.');

    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      return { _id: null, status: 'inactive', isFirstAccess: true, hasPendingInvoice: false, daysOverdue: 0, hasInstallationInvoice: false, isBlocked: false };
    }
    const clientId = clientRes.rows[0].id;

    const subRes = await pool.query(
      "SELECT * FROM gt_subscriptions WHERE client_id = $1 AND status = 'active' ORDER BY expires_at DESC LIMIT 1",
      [clientId]
    );
    const sub = subRes.rows.length > 0 ? toConvex(subRes.rows[0]) : null;

    const overdueRes = await pool.query(
      `SELECT due_date FROM gt_invoices WHERE client_id = $1 AND status = 'pending' ORDER BY due_date ASC LIMIT 1`,
      [clientId]
    );
    let isBlocked = false;
    let daysOverdue = 0;
    const hasPendingInvoice = overdueRes.rows.length > 0;
    let pendingDueDate = null;
    if (hasPendingInvoice && overdueRes.rows[0].due_date) {
      const dueDate = new Date(overdueRes.rows[0].due_date);
      const diff = Math.floor((Date.now() - dueDate.getTime()) / 86400000);
      daysOverdue = diff > 0 ? diff : 0;
      isBlocked = diff >= 3;
      pendingDueDate = dueDate.getTime();
    }

    const authRow = await fetchGrillAuthRow(email);
    const planExpired = buildGrillPlanFields(authRow).grillOsPlanExpired;
    if (planExpired) isBlocked = true;

    const paidRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1",
      [clientId]
    );
    const isFirstAccess = paidRes.rows.length === 0;
    const firstInvRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND notes LIKE '%grillflow%' ORDER BY created_at DESC LIMIT 1",
      [clientId]
    );
    const hasInstallationInvoice = firstInvRes.rows.length > 0 || hasPendingInvoice;
    if (isFirstAccess && planExpired) isBlocked = true;

    return sub
      ? { ...sub, isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice }
      : { _id: null, status: 'inactive', isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice };
  },

  'grill_billing:getInvoices': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw unauthorizedError('Não autenticado.');
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) return [];
    const clientId = clientRes.rows[0].id;
    const invRes = await pool.query(
      `SELECT * FROM gt_invoices WHERE client_id = $1 ORDER BY due_date DESC NULLS LAST, created_at DESC`,
      [clientId]
    );
    return invRes.rows.map(row => toConvex(row));
  },

  'grill:getTables': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    const result = await grillPool.query(
      `SELECT t.*,
              (SELECT MIN(o.created_at) FROM grill_orders o
                WHERE o.table_id = t.id AND o.status IN ('preparando', 'entregue')) AS opened_at
       FROM grill_tables t WHERE t.organization_slug = $1 ORDER BY t.table_number ASC`,
      [grillUser.orgSlug]
    );
    return result.rows.map(r => ({
      ...toConvex(r),
      openedAt: r.opened_at ? new Date(r.opened_at).getTime() : null,
    }));
  },

  'grill:getActiveOrders': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    const result = await grillPool.query(
      `SELECT o.* FROM grill_orders o
       INNER JOIN grill_tables t ON t.id = o.table_id
       WHERE t.organization_slug = $1
         AND o.status IN ('preparando', 'entregue')
       ORDER BY o.created_at ASC`,
      [grillUser.orgSlug]
    );
    const enriched = [];
    for (const row of result.rows) {
      const order = toConvex(row);
      const tableRes = await grillPool.query('SELECT table_number FROM grill_tables WHERE id = $1', [row.table_id]);
      order.tableNumber = tableRes.rows[0]?.table_number ?? null;
      enriched.push(order);
    }
    return enriched;
  },

  // Pedidos de mesa cancelados (histórico). Somente leitura, escopo por organização.
  'grill:orders:listCancelled': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    const days = Math.min(Math.max(Number(args?.days) || 1, 1), 90);
    const limit = Math.min(Math.max(Number(args?.limit) || 200, 1), 500);
    const businessDate = normalizeBusinessDate(args?.businessDate);
    await ensureGrillPdvSchema(); // garante o valor 'cancelado' no enum OrderStatus
    const when = 'COALESCE(o.updated_at, o.created_at)';
    const period = businessDate
      ? `${businessDateSql('c', when)} = $2::date`
      : `${when} >= NOW() - ($2 || ' days')::interval`;
    const result = await grillPool.query(
      `SELECT o.id, o.items, o.created_at, o.updated_at, o.cancel_reason, o.cancelled_by,
              o.cancel_waiter_name, o.cancel_ident, t.table_number,
              c.id AS shift_id, c.opened_by_name AS shift_operator,
              (EXTRACT(EPOCH FROM c.opened_at) * 1000)::bigint AS shift_opened_ms
       FROM grill_orders o
       INNER JOIN grill_tables t ON t.id = o.table_id
       LEFT JOIN grill_caixas c ON c.id = o.cancel_caixa_id
       WHERE t.organization_slug = $1
         AND o.status = 'cancelado'
         AND ${period}
       ORDER BY ${when} DESC
       LIMIT $3`,
      [grillUser.orgSlug, businessDate ?? String(days), limit]
    );
    return result.rows.map((r) => ({
      _id: r.id,
      id: r.id,
      tableNumber: r.table_number,
      items: r.items,
      ident: r.cancel_ident || null,
      waiterName: r.cancel_waiter_name || null,
      cancelReason: r.cancel_reason || null,
      cancelledBy: r.cancelled_by || null,
      createdAt: r.created_at ? new Date(r.created_at).getTime() : null,
      cancelledAt: (r.updated_at || r.created_at) ? new Date(r.updated_at || r.created_at).getTime() : null,
      shiftId: r.shift_id || null,
      shiftOperator: r.shift_operator || null,
      shiftOpenedAt: r.shift_opened_ms == null ? null : Number(r.shift_opened_ms),
    }));
  },

  'grill:getMenuItems': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    await ensureGrillPdvSchema(); // garante a coluna option_groups antes do SELECT *
    const { categoria } = args || {};
    const includeInactive = args?.includeInactive === true;
    await ensureMenuCategoriesTable();
    // Venda: item pausado ou de categoria oculta não aparece. No cadastro vem tudo, com a marca.
    const ativoClause = includeInactive ? '' : ` AND ativo = true AND NOT ${CATEGORY_HIDDEN_SQL}`;
    const columns = `*, ${CATEGORY_HIDDEN_SQL} AS categoria_oculta`;
    let query, params;
    if (categoria && categoria !== 'Todos') {
      query = `SELECT ${columns} FROM grill_menu_items WHERE organization_slug = $1 AND categoria = $2${ativoClause} ORDER BY nome ASC`;
      params = [grillUser.orgSlug, categoria];
    } else {
      query = `SELECT ${columns} FROM grill_menu_items WHERE organization_slug = $1${ativoClause} ORDER BY categoria, nome ASC`;
      params = [grillUser.orgSlug];
    }
    const result = await grillPool.query(query, params);
    // Só o cadastro pede (includeSales): marca quem já foi vendido e, por isso, não pode ser excluído.
    const sold = args?.includeSales === true ? await soldMenuItems(grillUser.orgSlug) : null;
    return result.rows.map(r => {
      const item = toConvex(r);
      item.optionGroups = parseOptionGroups(r.option_groups);
      if (sold) item.vendido = sold.has(r);
      return item;
    });
  },

  'grill:getOptionGroups': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    await ensureGrillPdvSchema();
    const org = grillUser.orgSlug;
    let { rows } = await grillPool.query('SELECT * FROM grill_option_groups WHERE organization_slug = $1', [org]);
    if (rows.length === 0) {
      // Primeira abertura: transforma os grupos embutidos nos produtos em grupos globais (idempotente).
      const items = await grillPool.query(
        `SELECT id, option_groups FROM grill_menu_items WHERE organization_slug = $1 AND jsonb_array_length(COALESCE(option_groups, '[]'::jsonb)) > 0`,
        [org]
      );
      for (const g of importLegacyGroups(items.rows)) {
        await grillPool.query(
          `INSERT INTO grill_option_groups (organization_slug, nome, tipo, obrigatorio, min, max, ativo, opcoes, produto_ids)
           VALUES ($1, $2, $3, $4, $5, $6, true, $7::jsonb, $8::jsonb)`,
          [org, g.nome, g.tipo, g.obrigatorio, g.min, g.max, JSON.stringify(g.opcoes), JSON.stringify(g.produtoIds)]
        );
      }
      ({ rows } = await grillPool.query('SELECT * FROM grill_option_groups WHERE organization_slug = $1', [org]));
    }
    return rows.map(optionGroupRowToDto).sort((a, b) => a.nome.localeCompare(b.nome, 'pt-BR'));
  },

  'grill:getMenuCategories': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];

    await ensureMenuCategoriesTable();

    const existing = await grillPool.query(
      'SELECT 1 FROM grill_menu_categories WHERE organization_slug = $1 LIMIT 1',
      [grillUser.orgSlug]
    );
    // Loja que só tem itens: cria as categorias a partir deles (não recria as ocultas).
    if (existing.rows.length === 0) {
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
    }

    const { rows } = await grillPool.query(
      'SELECT * FROM grill_menu_categories WHERE organization_slug = $1 AND ativo = true ORDER BY ordem ASC, nome ASC',
      [grillUser.orgSlug]
    );
    return rows.map(r => ({ _id: r.id, nome: r.nome }));
  },

  // Tela de cadastro: todas as categorias (ativas e inativas) na ordem definida pelo usuário.
  'grill:getMenuCategoriesAdmin': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    await ensureMenuCategoriesTable();
    // Garante categorias para lojas que só têm itens.
    await grillQueries['grill:getMenuCategories'](req, {});
    const { rows } = await grillPool.query(
      `SELECT c.*,
              (SELECT COUNT(*) FROM grill_menu_items i
                WHERE i.organization_slug = c.organization_slug AND i.categoria = c.nome)::int AS produtos
         FROM grill_menu_categories c
        WHERE c.organization_slug = $1
        ORDER BY c.ordem ASC, c.nome ASC`,
      [grillUser.orgSlug]
    );
    return rows.map(r => ({ _id: r.id, nome: r.nome, ativo: r.ativo !== false, ordem: Number(r.ordem) || 0, produtos: r.produtos }));
  },

  'grill:setMenuCategoryActive': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    await ensureMenuCategoriesTable();
    await grillPool.query(
      'UPDATE grill_menu_categories SET ativo = $1, updated_at = NOW() WHERE id::text = $2 AND organization_slug = $3',
      [args?.ativo !== false, String(args?.id ?? ''), grillUser.orgSlug]
    );
    return null;
  },

  // Recebe a lista completa de ids na nova ordem.
  'grill:reorderMenuCategories': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    await ensureMenuCategoriesTable();
    const ids = Array.isArray(args?.ids) ? args.ids.map(String) : [];
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      for (let i = 0; i < ids.length; i += 1) {
        await client.query(
          'UPDATE grill_menu_categories SET ordem = $3 WHERE id::text = $1 AND organization_slug = $2',
          [ids[i], grillUser.orgSlug, i + 1]
        );
      }
      await client.query('COMMIT');
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
    return null;
  },

  'grill:createMenuCategory': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    await ensureMenuCategoriesTable();
    const nome = normalizeCategoryName(args?.nome);
    await assertCategoryNameFree(grillUser.orgSlug, nome);
    await grillPool.query(
      `INSERT INTO grill_menu_categories (organization_slug, nome, ordem)
       VALUES ($1::varchar, $2, (SELECT COALESCE(MAX(ordem), 0) + 1 FROM grill_menu_categories WHERE organization_slug = $1::varchar))`,
      [grillUser.orgSlug, nome]
    );
    return null;
  },

  'grill:updateMenuCategory': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    await ensureMenuCategoriesTable();
    await renameCategory(grillUser.orgSlug, String(args?.id ?? ''), args?.nome);
    return null;
  },

  'grill:removeMenuCategory': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    const { id } = args;
    const used = await grillPool.query(
      `SELECT COUNT(*)::int AS total
         FROM grill_menu_categories c
         JOIN grill_menu_items i ON i.organization_slug = c.organization_slug AND i.categoria = c.nome
        WHERE c.id = $1 AND c.organization_slug = $2
          AND NOT EXISTS (SELECT 1 FROM grill_menu_categories d
                           WHERE d.organization_slug = c.organization_slug AND d.nome = c.nome AND d.id <> c.id)`,
      [id, grillUser.orgSlug]
    );
    if (used.rows[0].total > 0) {
      const err = new Error('A categoria tem produtos e não pode ser excluída. Use Ocultar.');
      err.statusCode = 409;
      throw err;
    }
    await grillPool.query('DELETE FROM grill_menu_categories WHERE id = $1 AND organization_slug = $2', [id, grillUser.orgSlug]);
    return null;
  },

  'grill:listOrganizations': async (req, args) => {
    await requireGrillPlatformAdmin(req);
    const { rows } = await grillPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
    return rows.map(mapGrillOrganizationRow);
  },

  // Restaurantes GrillFlow como clientes do Growth Restaurante (Triforce). Só admin da plataforma.
  'grill:adminListRestaurants': async (req) => {
    await requireGrillPlatformAdmin(req);
    const operation = await buildGrillOperation({ grillflow: grillPool, guardian: pool });
    return { ...operation, restaurantes: await enrichRestaurantList({ grillPool }, operation.restaurantes) };
  },

  // Tela Growth Restaurante PDV: PCs por versão, erros e logs. Só admin da plataforma.
  'grill:adminPdvOverview': async (req, args = {}) => {
    await requireGrillPlatformAdmin(req);
    return buildPdvOverview(grillPool, args);
  },

  'grill:getStrategicData': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return null;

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

    return {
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
  },

  'grill:getEmployees': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    const result = await grillPool.query(
      'SELECT * FROM grill_employees WHERE organization_slug = $1 ORDER BY nome ASC',
      [grillUser.orgSlug]
    );
    const employees = result.rows.map(r => toConvex(r));
    // Login e permissões só para administradores da organização (tela Usuários e permissões).
    if (!isGrillOrgAdmin(grillUser.role)) return employees;

    const slugLower = grillUser.orgSlug.toLowerCase();
    const emailOf = (r) => {
      if (r.login_email) return String(r.login_email).toLowerCase();
      const guess = generateUsernameFromName(r.nome);
      return guess ? `${guess}@${slugLower}.com` : null;
    };
    const emails = [...new Set(result.rows.map(emailOf).filter(Boolean))];
    const accounts = new Map();
    if (emails.length > 0) {
      let authRes;
      try {
        authRes = await pool.query(
          'SELECT username, LOWER(email) AS email, active, grill_permissions FROM auth_users WHERE LOWER(email) = ANY($1)',
          [emails]
        );
      } catch {
        authRes = await pool.query(
          'SELECT username, LOWER(email) AS email, active FROM auth_users WHERE LOWER(email) = ANY($1)',
          [emails]
        );
      }
      for (const a of authRes.rows) accounts.set(a.email, a);
    }
    // Contas que a tela Equipe não altera: a de quem está operando e a do dono.
    const owners = await grillPool.query(
      "SELECT LOWER(email) AS email FROM grill_users WHERE LOWER(email) = ANY($1) AND role = 'owner'",
      [emails]
    );
    const untouchable = new Set([String(grillUser.email).toLowerCase(), ...owners.rows.map((o) => o.email)]);
    // E-mail deduzido do nome só vale se não for de outro funcionário nem sobra de um removido.
    const linked = new Set(result.rows.map((r) => String(r.login_email || '').toLowerCase()).filter(Boolean));
    return result.rows.map((r, i) => {
      let account = accounts.get(emailOf(r)) || null;
      if (account && !r.login_email && (linked.has(account.email) || account.active === false)) account = null;
      return {
        ...employees[i],
        protectedAccount: !!account && untouchable.has(account.email),
        hasAccount: !!account,
        email: account ? account.email : null,
        username: account?.username || null,
        permissions: account ? parseStoredPermissions(account.grill_permissions) : null,
      };
    });
  },

  'grill:getEmployeeDetail': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');

    const { id } = args;
    if (!id) throw new Error('ID do funcionário é obrigatório.');

    const empRes = await grillPool.query(
      'SELECT * FROM grill_employees WHERE id = $1 AND organization_slug = $2 LIMIT 1',
      [id, grillUser.orgSlug]
    );
    if (empRes.rows.length === 0) throw new Error('Funcionário não encontrado.');
    const emp = empRes.rows[0];

    const username = generateUsernameFromName(emp.nome);
    const orgSlugLower = grillUser.orgSlug.toLowerCase();
    const emailGuess = username ? `${username}@${orgSlugLower}.com` : null;

    let authAccount = null;
    if (username) {
      const authRes = await pool.query(
        `SELECT id, username, email, role, active, needs_password_change, created_at
         FROM auth_users
         WHERE organization_slug = $1 AND app = 'grillflow'
           AND (email = $2 OR username = $3 OR email LIKE $4)
         ORDER BY created_at DESC
         LIMIT 1`,
        [grillUser.orgSlug, emailGuess, username, `${username}%@${orgSlugLower}.com`]
      );
      if (authRes.rows.length > 0) {
        const row = authRes.rows[0];
        authAccount = {
          id: row.id,
          username: row.username,
          email: row.email,
          role: row.role,
          active: row.active,
          needsPasswordChange: row.needs_password_change,
          createdAt: row.created_at ? new Date(row.created_at).getTime() : null,
        };
      }
    }

    const roleStats = {};

    if (isGarcomCargo(emp.cargo)) {
      const tablesRes = await grillPool.query(
        `SELECT id, table_number, status, current_total, waiter_name, updated_at
         FROM grill_tables
         WHERE organization_slug = $1
           AND waiter_name ILIKE $2
           AND status::text NOT IN ('livre')
         ORDER BY table_number ASC`,
        [grillUser.orgSlug, emp.nome]
      );

      const tableIds = tablesRes.rows.map((r) => r.id);
      let openOrders = [];
      if (tableIds.length > 0) {
        const ordersRes = await grillPool.query(
          `SELECT o.id, o.table_id, o.items, o.status, o.created_at, t.table_number, t.waiter_name
           FROM grill_orders o
           JOIN grill_tables t ON t.id = o.table_id
           WHERE o.table_id = ANY($1::uuid[])
             AND o.status IN ('preparando', 'entregue')
           ORDER BY o.created_at DESC
           LIMIT 30`,
          [tableIds]
        );
        openOrders = ordersRes.rows;
      }

      const settingsRes = await grillPool.query(
        'SELECT service_fee_percent, service_fee_enabled FROM grill_org_settings WHERE organization_slug = $1 LIMIT 1',
        [grillUser.orgSlug]
      );
      const settings = settingsRes.rows[0] || { service_fee_percent: 10, service_fee_enabled: true };
      const feePct = readServiceFeePercent(settings.service_fee_percent);
      const feeEnabled = settings.service_fee_enabled !== false;

      const totalEmAberto = tablesRes.rows.reduce((sum, row) => sum + Number(row.current_total || 0), 0);
      const taxaEstimada = feeEnabled ? totalEmAberto * (feePct / 100) : 0;

      roleStats.garcom = {
        mesasAtivas: tablesRes.rows.length,
        totalEmAberto,
        taxaServicoEstimada: taxaEstimada,
        pedidosPendentes: openOrders.filter((o) => o.status === 'preparando').length,
        pedidosEntregues: openOrders.filter((o) => o.status === 'entregue').length,
        mesas: tablesRes.rows.map((r) => ({
          _id: r.id,
          tableNumber: r.table_number,
          status: r.status,
          currentTotal: Number(r.current_total || 0),
          waiterName: r.waiter_name,
          updatedAt: r.updated_at ? new Date(r.updated_at).getTime() : null,
        })),
        pedidos: openOrders.map((o) => ({
          _id: o.id,
          tableId: o.table_id,
          tableNumber: o.table_number,
          status: o.status,
          items: o.items,
          itemCount: Array.isArray(o.items) ? o.items.length : 0,
          createdAt: o.created_at ? new Date(o.created_at).getTime() : null,
        })),
      };
    }

    if (isCaixaCargo(emp.cargo) && authAccount?.email) {
      const salesRes = await grillPool.query(
        `SELECT COUNT(*)::int AS sales_count,
                COALESCE(SUM(total), 0)::float AS total,
                COALESCE(SUM(service_fee), 0)::float AS service_fees
         FROM grill_sales
         WHERE organization_slug = $1
           AND closed_by = $2
           AND created_at >= NOW() - INTERVAL '30 days'`,
        [grillUser.orgSlug, authAccount.email]
      );
      const caixaRes = await grillPool.query(
        `SELECT COUNT(*)::int AS sessions
         FROM grill_caixas
         WHERE organization_slug = $1
           AND closed_by = $2
           AND closed_at >= NOW() - INTERVAL '30 days'`,
        [grillUser.orgSlug, authAccount.email]
      );
      roleStats.caixa = {
        salesCount: salesRes.rows[0]?.sales_count || 0,
        total: Number(salesRes.rows[0]?.total || 0),
        serviceFees: Number(salesRes.rows[0]?.service_fees || 0),
        caixaSessions: caixaRes.rows[0]?.sessions || 0,
      };
    }

    return {
      employee: toConvex(emp),
      authAccount,
      roleStats,
    };
  },

  'grill:getFinanceData': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return null;
    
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
    
    const weekData = [0, 0, 0, 0, 0, 0, 0];
    const weekExpensesData = [0, 0, 0, 0, 0, 0, 0];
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
         const day = txDate.getDay();
         let convertedDay = day - 1;
         if (convertedDay < 0) convertedDay = 6;
         
         if (r.type === 'income') weekData[convertedDay] += r.amount;
         else if (r.type === 'expense') weekExpensesData[convertedDay] += r.amount;
      }
    }

    const balance = totalRevenue - totalExpenses;
    
    return {
       balance,
       totalRevenue,
       totalExpenses,
       recentTransactions: recentTransactions.slice(0, 10),
       chart: {
          income: weekData,
          expenses: weekExpensesData
       }
    };
  },

  'grill:getCaixa': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');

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

    // Frente de caixa do operador; sem caixa próprio, o mais recente da loja.
    const caixa = await getOpenCaixa(grillUser.orgSlug, grillUser.email);
    return caixa ? toConvex(caixa) : null;
  }
};

export const grillMutations = {
  ...grillTickets.mutations,
  ...grillCatalog.mutations,
  ...grillAppClients.mutations,
  'grill:adminDbSave': grillDb.adminDbSave,
  'grill:adminDbDelete': grillDb.adminDbDelete,
  ...grillAdmin.mutations,
  // Telemetria do PDV desktop: versão instalada (heartbeat) e erros/avisos do AppLog. Org vem do JWT.
  'grill:pdvHeartbeat': async (req, args = {}) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    return recordHeartbeat(grillPool, grillUser.orgSlug, args);
  },

  'grill:pdvReportErrors': async (req, args = {}) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw new Error('Unauthorized');
    return recordErrors(grillPool, grillUser.orgSlug, args);
  },

  // Reset de senha do login do restaurante pelo admin da plataforma (Triforce › Clientes).
  'grill:adminResetPassword': async (req, args = {}) => {
    await requireGrillPlatformAdmin(req);
    const slug = String(args.slug || '').trim();
    if (!slug) throw new Error('slug é obrigatório.');
    const found = await pool.query(
      `SELECT id FROM auth_users
        WHERE organization_slug = $1 AND app = 'grillflow' AND active = true
        ORDER BY (role IN ('admin','owner','grill_admin')) DESC, created_at ASC LIMIT 1`,
      [slug],
    );
    if (!found.rows[0]) throw new Error('Este restaurante não tem usuário de login.');
    const bcrypt = (await import('bcrypt')).default;
    const { generateTempPassword } = await import('../temp_password.js');
    const tempPassword = generateTempPassword();
    const hash = await bcrypt.hash(tempPassword, 12);
    const upd = await pool.query(
      `UPDATE auth_users SET password_hash = $1, needs_password_change = true,
              reset_code = NULL, reset_code_expires = NULL
        WHERE id = $2 RETURNING email`,
      [hash, found.rows[0].id],
    );
    return { email: upd.rows[0].email, tempPassword };
  },

  'grill:openTable': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await requireOpenCaixa(grillUser.orgSlug);
    const { tableNumber, waiterName } = args;
    const result = await grillPool.query(
      `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, waiter_name, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, $3, NOW(), NOW())
       ON CONFLICT (organization_slug, table_number)
       DO UPDATE SET status = 'ocupada', waiter_name = COALESCE($3, grill_tables.waiter_name), updated_at = NOW()
       RETURNING id`,
      [grillUser.orgSlug, tableNumber, waiterName || null]
    );
    return result.rows[0].id;
  },

  'grill:setTableWaiter': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { tableNumber, waiterName } = args;
    const name = typeof waiterName === 'string' && waiterName.trim() ? waiterName.trim() : null;
    const result = await grillPool.query(
      `UPDATE grill_tables SET waiter_name = $3, updated_at = NOW(),
       version = COALESCE(version, 0) + 1
       WHERE organization_slug = $1 AND table_number = $2
       RETURNING id`,
      [grillUser.orgSlug, tableNumber, name]
    );
    if (result.rows.length === 0) throw new Error('Mesa não encontrada');
    return true;
  },

  'grill:cancelTable': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const caixa = await requireOpenCaixa(grillUser.orgSlug, grillUser.email);

    const { tableNumber } = args;
    if (tableNumber == null) throw new Error('Informe o número da mesa');

    const tableRes = await grillPool.query(
      'SELECT id, waiter_name, ident FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, tableNumber]
    );
    if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');
    const tableId = tableRes.rows[0].id;

    // Dinheiro já recebido em pagamentos parciais: só descarta se o operador confirmou.
    const partials = await listTablePaymentRows(tableId);
    // Garçom só libera mesa vazia (aberta por engano); com pedido ou pagamento, só o caixa.
    if (!canHandleMoney(grillUser.role)) {
      const active = await grillPool.query(
        `SELECT 1 FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue') LIMIT 1`,
        [tableId]
      );
      if (active.rows.length > 0 || partials.length > 0) assertCashier(grillUser);
    }
    if (partials.length > 0 && args.discardPayments !== true) {
      throw new Error('Esta mesa tem pagamentos parciais registrados. Confirme o descarte para cancelar.');
    }
    const cancelReason = normalizeCancelReasonText(args.reason);
    await grillPool.query(
      `UPDATE grill_orders SET status = 'cancelado', updated_at = NOW(), cancel_reason = $2,
         cancelled_by = $3, cancel_waiter_name = $4, cancel_ident = $5, cancel_caixa_id = $6
       WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
      [tableId, cancelReason, await operatorName(grillUser.email),
        tableRes.rows[0].waiter_name || null, tableRes.rows[0].ident || null, caixa.id]
    );
    // Só descarta os pagamentos depois que os pedidos foram cancelados.
    await grillPool.query('DELETE FROM grill_table_payments WHERE table_id = $1', [tableId]);
    await grillPool.query(
      `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL,
         guest_count = 0, ident = NULL, updated_at = NOW(),
       version = COALESCE(version, 0) + 1
       WHERE id = $1`,
      [tableId]
    );
    await grillPool.query(
      `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
       WHERE organization_slug = $1 AND status::text = $2`,
      [grillUser.orgSlug, 'agrupada_' + tableNumber]
    );
    return true;
  },

  'grill:closeTable': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    assertCashier(grillUser);
    await ensureGrillPdvSchema();
    await requireOpenCaixa(grillUser.orgSlug);

    const hasPaymentArgs = args.paymentMethodId || args.paymentMethodName || args.paymentType;
    // Mesa com pagamentos parciais sempre fecha como venda (mesmo sem forma final: saldo zerado).
    let hasPartials = false;
    if (!hasPaymentArgs) {
      const t = await grillPool.query(
        'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, args.tableNumber]
      );
      hasPartials = (await listTablePaymentRows(t.rows[0]?.id)).length > 0;
    }
    // PDV novo informa o valor pago que viu: sempre fecha como venda, conferindo esse valor.
    if (hasPaymentArgs || hasPartials || args.expectedPaid != null) {
      return closeTableWithSale(grillUser, args);
    }

    const { tableNumber } = args;
    const tableRes = await grillPool.query(
      `SELECT id, waiter_name FROM grill_tables
       WHERE organization_slug = $1 AND table_number = $2 LIMIT 1`,
      [grillUser.orgSlug, tableNumber]
    );
    if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');
    if (!(tableRes.rows[0].waiter_name || '').trim()) {
      throw new Error('Defina o garçom da mesa antes de finalizar');
    }

    await grillPool.query(
      `UPDATE grill_orders SET status = 'pago'
       WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
      [tableRes.rows[0].id]
    );
    await grillPool.query(
      `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
       WHERE organization_slug = $1 AND table_number = $2`,
      [grillUser.orgSlug, tableNumber]
    );
    await grillPool.query(
      `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
       WHERE organization_slug = $1 AND status::text = $2`,
      [grillUser.orgSlug, 'agrupada_' + tableNumber]
    );
    return true;
  },

  'grill:mergeTables': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await requireOpenCaixa(grillUser.orgSlug);
    // Aceita aliases do app Flutter e do desktop C#
    const sourceTableNumber = Number(
      args.sourceTableNumber ?? args.sourceTable ?? args.source
    );
    const targetTableNumber = Number(
      args.targetTableNumber ?? args.targetTable ?? args.target
    );
    if (!Number.isFinite(sourceTableNumber) || !Number.isFinite(targetTableNumber)) {
      throw new Error('Informe a mesa origem e a mesa destino');
    }
    if (sourceTableNumber === targetTableNumber) {
      throw new Error('Escolha uma mesa destino diferente da origem');
    }

    await ensureGrillPdvSchema(); // colunas ident e guest_count
    const sourceRes = await grillPool.query(
      'SELECT id, current_total, waiter_name, status, ident, guest_count FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, sourceTableNumber]
    );
    if (sourceRes.rows.length === 0) throw new Error('Mesa origem não encontrada');
    const source = sourceRes.rows[0];
    const sourceStatus = String(source.status || '');
    if (sourceStatus === 'livre' || sourceStatus.startsWith('agrupada')) {
      throw new Error('Mesa origem precisa estar ocupada para juntar');
    }
    if ((await listTablePaymentRows(source.id)).length > 0) {
      throw new Error('A mesa origem tem pagamentos parciais. Finalize ou remova os pagamentos antes de fundir.');
    }

    // "Trocar mesa": destino livre recebe o atendimento inteiro e a origem fica livre.
    // Sem o argumento (ou destino ocupado), segue agrupando as duas.
    if (args.moveIfFree === true) {
      const existing = await grillPool.query(
        'SELECT status::text AS status FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, targetTableNumber]
      );
      if (existing.rows.length === 0 || existing.rows[0].status === 'livre') {
        const moved = await grillPool.query(
          `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, waiter_name, ident, guest_count, created_at, updated_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW(), NOW())
           ON CONFLICT (organization_slug, table_number)
           DO UPDATE SET status = EXCLUDED.status, current_total = EXCLUDED.current_total,
             waiter_name = EXCLUDED.waiter_name, ident = EXCLUDED.ident, guest_count = EXCLUDED.guest_count,
             updated_at = NOW()
           RETURNING id`,
          [grillUser.orgSlug, targetTableNumber, source.status, Number(source.current_total) || 0,
            source.waiter_name || null, source.ident || null, source.guest_count || 0]
        );
        await grillPool.query(
          `UPDATE grill_orders SET table_id = $1 WHERE table_id = $2 AND status IN ('preparando', 'entregue')`,
          [moved.rows[0].id, source.id]
        );
        await grillPool.query(
          `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, ident = NULL,
             guest_count = 0, updated_at = NOW(), version = COALESCE(version, 0) + 1
           WHERE id = $1`,
          [source.id]
        );
        // Mesas que estavam agrupadas na origem passam a apontar para a nova.
        await grillPool.query(
          `UPDATE grill_tables SET status = $3, updated_at = NOW()
           WHERE organization_slug = $1 AND status::text = $2`,
          [grillUser.orgSlug, 'agrupada_' + sourceTableNumber, 'agrupada_' + targetTableNumber]
        );
        return true;
      }
    }

    const targetRes = await grillPool.query(
      `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, waiter_name, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, $3, NOW(), NOW())
       ON CONFLICT (organization_slug, table_number)
       DO UPDATE SET
         status = 'ocupada',
         waiter_name = COALESCE(grill_tables.waiter_name, EXCLUDED.waiter_name),
         updated_at = NOW()
       RETURNING id, waiter_name`,
      [grillUser.orgSlug, targetTableNumber, source.waiter_name || null]
    );
    const targetId = targetRes.rows[0].id;
    const sourceId = source.id;
    const sourceTotal = Number(source.current_total) || 0;

    await grillPool.query(
      `UPDATE grill_orders SET table_id = $1 WHERE table_id = $2 AND status IN ('preparando', 'entregue')`,
      [targetId, sourceId]
    );

    await grillPool.query(
      `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
      [sourceTotal, targetId]
    );

    await grillPool.query(
      `UPDATE grill_tables SET status = $1, current_total = 0, waiter_name = NULL, updated_at = NOW() WHERE id = $2`,
      ['agrupada_' + targetTableNumber, sourceId]
    );

    return true;
  },

  'grill:placeOrder': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await requireOpenCaixa(grillUser.orgSlug);
    const { tableNumber, items } = args;
    const tableRes = await grillPool.query(
      'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, tableNumber]
    );
    if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');
    const tableId = tableRes.rows[0].id;

    // Garante imageUrl no JSON do pedido (clientes antigos não enviavam).
    const enrichedItems = [];
    for (const item of items || []) {
      const copy = { ...item };
      if (!copy.imageUrl && (copy.id || copy.nome)) {
        const menuRes = copy.id
          ? await grillPool.query(
              'SELECT image_url FROM grill_menu_items WHERE id = $1 AND organization_slug = $2 LIMIT 1',
              [copy.id, grillUser.orgSlug]
            )
          : await grillPool.query(
              'SELECT image_url FROM grill_menu_items WHERE nome = $1 AND organization_slug = $2 LIMIT 1',
              [copy.nome, grillUser.orgSlug]
            );
        if (menuRes.rows[0]?.image_url) {
          copy.imageUrl = menuRes.rows[0].image_url;
        }
      }
      enrichedItems.push(copy);
    }
    
    const orderRes = await grillPool.query(
      `INSERT INTO grill_orders (id, table_id, items, status, created_at)
       VALUES (uuid_generate_v4(), $1, $2, 'preparando',
         COALESCE(NOW() - $3::double precision * INTERVAL '1 millisecond', NOW()))
       RETURNING id`,
      [tableId, JSON.stringify(enrichedItems), offlineAgeMs()]
    );
    const total = enrichedItems.reduce((sum, i) => sum + (i.preco * i.qtd), 0);
    await grillPool.query(
      `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
      [total, tableId]
    );

    // App do garçom: a comanda nasce junto com o pedido, então pedido recusado não imprime.
    if (args.kitchenPrint && typeof args.kitchenPrint === 'object') {
      try {
        await ensureGrillPdvSchema();
        await grillPool.query(
          `INSERT INTO grill_print_jobs (id, organization_slug, job_type, payload, status, created_by, created_at)
           VALUES (uuid_generate_v4(), $1, 'kitchen', $2::jsonb, 'pending', $3, NOW())`,
          [
            grillUser.orgSlug,
            JSON.stringify({ ...args.kitchenPrint, orderId: orderRes.rows[0].id }),
            grillUser.email || null,
          ]
        );
      } catch (err) {
        // O pedido já está gravado: falhar aqui faria o app reenviar e duplicar os itens.
        console.error('[Grill] Comanda de cozinha não enfileirada:', err.message);
      }
    }
    return orderRes.rows[0].id;
  },

  'grill:removeOrderItem': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    assertCashier(grillUser);
    await requireOpenCaixa(grillUser.orgSlug);
    const { tableNumber, itemName, itemPrice, lineId } = args;
    
    const tableRes = await grillPool.query(
      'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, tableNumber]
    );
    if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');
    const tableId = tableRes.rows[0].id;

    const ordersRes = await grillPool.query(
      `SELECT id, items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue') ORDER BY created_at DESC`,
      [tableId]
    );

    let itemRemoved = false;
    for (const row of ordersRes.rows) {
      let items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
      let foundIndex = -1;
      if (lineId) {
        foundIndex = items.findIndex((i) => i.lineId === lineId);
      }
      if (foundIndex === -1 && itemName) {
        foundIndex = items.findIndex(i => i.nome === itemName);
      }
      
      if (foundIndex !== -1) {
        // O PDV envia `quantidade` e `qtd`: os dois precisam andar juntos.
        const qty = Number(items[foundIndex].qtd ?? items[foundIndex].quantidade) || 1;
        if (qty > 1) {
          items[foundIndex].qtd = qty - 1;
          items[foundIndex].quantidade = qty - 1;
        } else {
          items.splice(foundIndex, 1);
        }
        
        await grillPool.query(
          'UPDATE grill_orders SET items = $1, updated_at = NOW() WHERE id = $2',
          [JSON.stringify(items), row.id]
        );
        itemRemoved = true;
        break;
      }
    }

    if (itemRemoved) {
      await grillPool.query(
        `UPDATE grill_tables SET current_total = GREATEST(current_total - $1, 0), updated_at = NOW(),
         version = COALESCE(version, 0) + 1 WHERE id = $2`,
        [itemPrice, tableId]
      );
    }
    return true;
  },

  // Edita a observação de um item já enviado à cozinha (ex.: "sem cebola").
  'grill:setOrderItemNote': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await requireOpenCaixa(grillUser.orgSlug);
    const { tableNumber, lineId } = args;
    if (!lineId) throw new Error('Item sem identificador: remova e lance novamente para editar.');
    const note = typeof args.note === 'string' && args.note.trim() ? args.note.trim().slice(0, 300) : null;

    const tableRes = await grillPool.query(
      'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, tableNumber]
    );
    if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');

    const ordersRes = await grillPool.query(
      `SELECT id, items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
      [tableRes.rows[0].id]
    );
    for (const row of ordersRes.rows) {
      const items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
      const idx = (items || []).findIndex((i) => i.lineId === lineId);
      if (idx === -1) continue;
      if (note) items[idx].observacao = note;
      else delete items[idx].observacao;
      await grillPool.query(
        'UPDATE grill_orders SET items = $1, updated_at = NOW() WHERE id = $2',
        [JSON.stringify(items), row.id]
      );
      return true;
    }
    throw new Error('Item não encontrado na mesa.');
  },

  'grill:createMenuItem': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const { nome, descricao, preco, categoria, imageUrl, estoqueAtual, estoqueMinimo, custo, ativo } = args;
    const optionGroups = normalizeOptionGroups(args.optionGroups);
    if (categoria) {
      await ensureMenuCategoriesTable();
      const existingCat = await grillPool.query(
        'SELECT 1 FROM grill_menu_categories WHERE organization_slug = $1 AND nome = $2 LIMIT 1',
        [grillUser.orgSlug, categoria]
      );
      if (existingCat.rows.length === 0) {
        await grillPool.query(
          `INSERT INTO grill_menu_categories (organization_slug, nome, ordem)
           VALUES ($1::varchar, $2, (SELECT COALESCE(MAX(ordem), 0) + 1 FROM grill_menu_categories WHERE organization_slug = $1::varchar))`,
          [grillUser.orgSlug, categoria]
        );
      }
    }
    const result = await grillPool.query(
      `INSERT INTO grill_menu_items (id, organization_slug, nome, descricao, preco, categoria, image_url, ativo, estoque_atual, estoque_minimo, custo, option_groups, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11::jsonb, NOW(), NOW())
       RETURNING id`,
      [grillUser.orgSlug, nome, descricao || null, preco, categoria, imageUrl || null, ativo !== false, estoqueAtual || 0, estoqueMinimo || 0, custo || 0, JSON.stringify(optionGroups)]
    );
    return result.rows[0].id;
  },

  'grill:updateMenuItem': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const { id, nome, descricao, preco, categoria, imageUrl, estoqueAtual, estoqueMinimo, custo, ativo } = args;
    // Ausente = não mexe (apps antigos não enviam o campo); lista vazia = limpa os grupos.
    const optionGroups = args.optionGroups === undefined ? null : JSON.stringify(normalizeOptionGroups(args.optionGroups));
    // Estoque alterado no cadastro entra no histórico de movimentações.
    if (estoqueAtual !== undefined && estoqueAtual !== null) {
      await grillPool.query(
        `INSERT INTO grill_stock_movements (organization_slug, menu_item_id, movement_type, quantity, notes, created_by)
         SELECT organization_slug, id, 'ajuste', $3::numeric - COALESCE(estoque_atual, 0)::numeric, 'Ajuste no cadastro do item', $4
         FROM grill_menu_items
         WHERE id = $1 AND organization_slug = $2 AND COALESCE(estoque_atual, 0)::numeric <> $3::numeric`,
        [id, grillUser.orgSlug, estoqueAtual, grillUser.email]
      );
    }
    await grillPool.query(
      `UPDATE grill_menu_items SET nome = $1, descricao = $2, preco = $3, categoria = $4, image_url = $5,
       estoque_atual = COALESCE($6, estoque_atual), estoque_minimo = COALESCE($7, estoque_minimo),
       custo = COALESCE($8, custo),
       ativo = COALESCE($9, ativo),
       option_groups = COALESCE($10::jsonb, option_groups),
       updated_at = NOW()
       WHERE id = $11 AND organization_slug = $12`,
      [
        nome, descricao || null, preco, categoria, imageUrl || null,
        estoqueAtual, estoqueMinimo, custo,
        typeof ativo === 'boolean' ? ativo : null,
        optionGroups,
        id, grillUser.orgSlug,
      ]
    );
    return id;
  },

  'grill:toggleMenuItemStatus': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const { id } = args;
    if (!id) throw new Error('id é obrigatório.');
    const result = await grillPool.query(
      `UPDATE grill_menu_items SET ativo = NOT ativo, updated_at = NOW()
       WHERE id = $1 AND organization_slug = $2
       RETURNING ativo`,
      [id, grillUser.orgSlug]
    );
    if (result.rows.length === 0) throw new Error('Item não encontrado.');
    return { id, ativo: result.rows[0].ativo };
  },

  'grill:saveOptionGroup': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const org = grillUser.orgSlug;
    const def = normalizeOptionGroupDef(args);
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      let id = args.id || null;
      let affected = new Set(def.produtoIds);
      if (id) {
        const prev = await client.query('SELECT produto_ids FROM grill_option_groups WHERE id::text = $1 AND organization_slug = $2', [id, org]);
        if (prev.rows.length === 0) throw new Error('Grupo não encontrado.');
        for (const p of parseOptionGroups(prev.rows[0].produto_ids)) affected.add(String(p));
        await client.query(
          `UPDATE grill_option_groups SET nome = $1, tipo = $2, obrigatorio = $3, min = $4, max = $5, ativo = $6,
             opcoes = $7::jsonb, produto_ids = $8::jsonb, updated_at = NOW()
           WHERE id::text = $9 AND organization_slug = $10`,
          [def.nome, def.tipo, def.obrigatorio, def.min, def.max, def.ativo, JSON.stringify(def.opcoes), JSON.stringify(def.produtoIds), id, org]
        );
      } else {
        const ins = await client.query(
          `INSERT INTO grill_option_groups (organization_slug, nome, tipo, obrigatorio, min, max, ativo, opcoes, produto_ids)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9::jsonb) RETURNING id`,
          [org, def.nome, def.tipo, def.obrigatorio, def.min, def.max, def.ativo, JSON.stringify(def.opcoes), JSON.stringify(def.produtoIds)]
        );
        id = ins.rows[0].id;
      }
      await reprojectOptionGroups(client, org, affected);
      await client.query('COMMIT');
      return id;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  'grill:removeOptionGroup': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const org = grillUser.orgSlug;
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const del = await client.query(
        'DELETE FROM grill_option_groups WHERE id::text = $1 AND organization_slug = $2 RETURNING produto_ids',
        [String(args?.id ?? ''), org]
      );
      if (del.rows.length > 0) {
        await reprojectOptionGroups(client, org, new Set(parseOptionGroups(del.rows[0].produto_ids).map(String)));
      }
      await client.query('COMMIT');
      return true;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  'grill:removeMenuItem': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const found = await grillPool.query(
      'SELECT id, nome FROM grill_menu_items WHERE id = $1 AND organization_slug = $2',
      [args.id, grillUser.orgSlug]
    );
    if (found.rows.length > 0 && (await soldMenuItems(grillUser.orgSlug)).has(found.rows[0])) {
      const err = new Error('Produto já vendido não pode ser excluído. Desative-o.');
      err.statusCode = 409;
      throw err;
    }
    await grillPool.query(
      'DELETE FROM grill_menu_items WHERE id = $1 AND organization_slug = $2',
      [args.id, grillUser.orgSlug]
    );
    return true;
  },

  'grill:createEmployee': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { nome, cargo, avatarUrl, corCargo } = args;
    const result = await grillPool.query(
      `INSERT INTO grill_employees (id, organization_slug, nome, cargo, ativo, avatar_url, cor_cargo, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, true, $4, $5, NOW(), NOW())
       RETURNING id`,
      [grillUser.orgSlug, nome, cargo, avatarUrl || null, corCargo || null]
    );
    return result.rows[0].id;
  },

  'grill:editEmployee': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { id, nome, cargo, avatarUrl, corCargo } = args;
    const { account } = await employeeWithSyncableAccount(grillUser, id);
    if (account && cargo) {
      // O acesso segue o cargo: rebaixar um gerente tira o painel.
      await pool.query('UPDATE auth_users SET role = $1 WHERE id = $2', [mapCargoToAuthRole(cargo), account.id]);
    }
    // Grava o vínculo para renomear não soltar o login das contas antigas.
    // Foto e cor só mudam se vierem no pedido: o painel web não envia esses campos.
    await grillPool.query(
      `UPDATE grill_employees SET nome = $1, cargo = $2,
              avatar_url = CASE WHEN $8::boolean THEN $3 ELSE avatar_url END,
              cor_cargo = CASE WHEN $9::boolean THEN $4 ELSE cor_cargo END,
              login_email = COALESCE($7, login_email), updated_at = NOW()
       WHERE id = $5 AND organization_slug = $6`,
      [nome, cargo, avatarUrl || null, corCargo || null, id, grillUser.orgSlug, account?.email || null,
        avatarUrl !== undefined, corCargo !== undefined]
    );
    return id;
  },

  'grill:removeEmployee': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { account } = await employeeWithSyncableAccount(grillUser, args.id);
    // Desativa o login antes de apagar a ficha: sem ela não há como achá-lo depois.
    if (account) await pool.query('UPDATE auth_users SET active = false WHERE id = $1', [account.id]);
    await grillPool.query(
      'DELETE FROM grill_employees WHERE id = $1 AND organization_slug = $2',
      [args.id, grillUser.orgSlug]
    );
    return true;
  },

  'grill:toggleEmployeeStatus': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { employee, account } = await employeeWithSyncableAccount(grillUser, args.id);
    if (!employee) return true;
    const ativo = employee.ativo === false;
    if (account) await pool.query('UPDATE auth_users SET active = $1 WHERE id = $2', [ativo, account.id]);
    await grillPool.query(
      // O vínculo gravado mantém o login deste funcionário enquanto ele está desativado.
      `UPDATE grill_employees SET ativo = $1, login_email = COALESCE($4, login_email), updated_at = NOW()
       WHERE id = $2 AND organization_slug = $3`,
      [ativo, args.id, grillUser.orgSlug, account?.email || null]
    );
    return true;
  },

  // permissions: lista de módulos liberados, ou null para voltar ao padrão do cargo.
  'grill:setEmployeePermissions': async (req, args) => {
    const { account } = await resolveManagedEmployeeAccount(req, args?.employeeId);
    const permissions = normalizePermissions(args?.permissions);
    await pool.query(
      'UPDATE auth_users SET grill_permissions = $1::jsonb WHERE id = $2',
      [permissions == null ? null : JSON.stringify(permissions), account.id]
    );
    return { permissions };
  },

  'grill:createUser': async (req, args) => {
    await requireGrillPlatformAdmin(req);
    const { email, organizationSlug, role, firebaseUid } = args;
    const result = await grillPool.query(
      `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, NOW(), NOW())
       ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = $4, firebase_uid = COALESCE($2, grill_users.firebase_uid), updated_at = NOW()
       RETURNING id`,
      [email, firebaseUid || null, organizationSlug, role || 'employee']
    );
    return result.rows[0].id;
  },

  'grill:createOrganization': async (req, args) => {
    await requireGrillPlatformAdmin(req);
    const { name } = args;
    const slug = normalizeGrillSlug(args.slug);
    const result = await grillPool.query(
      `INSERT INTO organizations (id, name, slug, ecosystem, created_at)
       VALUES (uuid_generate_v4(), $1, $2, 'grill_flow', NOW())
       ON CONFLICT (slug) DO UPDATE SET name = $1
       RETURNING id`,
      [name, slug]
    );
    return result.rows[0].id;
  },

  'grill:removeOrganization': async (req, args) => {
    await requireGrillPlatformAdmin(req);
    const { id } = args;
    const orgResult = await grillPool.query('DELETE FROM organizations WHERE id = $1 RETURNING slug', [id]);
    if (orgResult.rows.length > 0) {
      const slug = orgResult.rows[0].slug;
      await grillPool.query('DELETE FROM grill_tables WHERE organization_slug = $1', [slug]);
      await grillPool.query('DELETE FROM grill_users WHERE organization_slug = $1', [slug]);
      await grillPool.query('DELETE FROM grill_menu_items WHERE organization_slug = $1', [slug]);
      await grillPool.query('DELETE FROM grill_employees WHERE organization_slug = $1', [slug]);
      await grillPool.query('DELETE FROM grill_transactions WHERE organization_slug = $1', [slug]);
    }
    return true;
  },

  'grill:addTransaction': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { type, amount, description, category } = args;
    const result = await grillPool.query(
      `INSERT INTO grill_transactions (id, organization_slug, type, amount, description, category, date)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW())
       RETURNING id`,
      [grillUser.orgSlug, type, amount, description, category || null]
    );
    return result.rows[0].id;
  },

  'grill:abrirCaixa': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const { initialBalance } = args;
    // O operador vem do login (o cliente manda openedBy nulo): é ele que identifica a frente de caixa.
    const openedBy = offlineOperator() || grillUser.email || args.openedBy || null;
    const openingNotes = String(args.notes ?? '').trim().slice(0, 500) || null;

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

    await ensureGrillPdvSchema(); // garante a coluna opening_notes antes do INSERT

    // Reenvio da mesma abertura (resposta perdida e fila offline): devolve o caixa já criado.
    const clientId = normalizeCaixaId(args.id);
    if (clientId) {
      const same = await grillPool.query(
        'SELECT * FROM grill_caixas WHERE id = $1 AND organization_slug = $2',
        [clientId, grillUser.orgSlug]
      );
      if (same.rowCount > 0) return toConvex(same.rows[0]);
    }

    if (openedBy) {
      const mine = await grillPool.query(
        `SELECT 1 FROM grill_caixas WHERE organization_slug = $1 AND status = 'aberto' AND LOWER(opened_by) = LOWER($2) LIMIT 1`,
        [grillUser.orgSlug, openedBy]
      );
      if (mine.rowCount > 0) throw new Error(CAIXA_JA_ABERTO_MSG);
    }

    const amount = Number(initialBalance) || 0;
    const last = await grillPool.query(
      `SELECT current_balance, closing_counted FROM grill_caixas
       WHERE organization_slug = $1 AND status = 'fechado' ORDER BY closed_at DESC LIMIT 1`,
      [grillUser.orgSlug]
    );
    const { previousBalance, openingDifference } = openingComparison(amount, last.rows[0]);
    const openedAt = normalizeOpenedAt(args.openedAt);

    const result = await grillPool.query(
      `INSERT INTO grill_caixas (id, organization_slug, status, opened_by, opened_at, initial_balance, current_balance,
                                 opening_notes, previous_balance, opening_difference, opened_by_name)
       VALUES (COALESCE($5::uuid, uuid_generate_v4()), $1, 'aberto', $2,
               COALESCE(to_timestamp($6::double precision / 1000.0), NOW()), $3, $3, $4, $7, $8, $9)
       RETURNING *`,
      [grillUser.orgSlug, openedBy, amount, openingNotes, clientId, openedAt, previousBalance, openingDifference,
        await operatorName(openedBy)]
    ).catch((err) => {
      throw translateOpenCaixaError(err);
    });
    return toConvex(result.rows[0]);
  },

  'grill:fecharCaixa': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const { id } = args;
    return closeCaixaWithSummary(grillUser, { id, counted: args.counted, notes: args.notes });
    // (o fechamento só olha o caixa pelo id: cada frente fecha a sua)
  },

  'grill:organizations:updateBranding': async (req, args) => {
    const {
      organizationId, name, slug, primaryColor, secondaryColor, logoUrl,
      appName, packageId, versionName, versionCode, loginVideoUrl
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
    if (loginVideoUrl !== undefined) {
      fields.push(`login_video_url = $${idx++}`);
      values.push(loginVideoUrl);
    }

    if (fields.length === 0) return { success: true };

    values.push(organizationId);
    const queryStr = `UPDATE organizations SET ${fields.join(', ')} WHERE id = $${idx}`;
    await grillPool.query(queryStr, values);
    return { success: true };
  },

  'grill_billing:createPayment': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw unauthorizedError('Não autenticado.');

    const { plan, existingInvoiceId } = args;
    if (!plan && !existingInvoiceId) throw new Error('Plano ou fatura existente é obrigatório.');

    let displayName = email.split('@')[0];
    try {
      const authRes = await pool.query('SELECT username FROM auth_users WHERE email = $1 LIMIT 1', [email]);
      if (authRes.rows[0]?.username) displayName = authRes.rows[0].username;
    } catch (_) {}

    const clientId = await upsertGrillGtClient(email, displayName);

    if (existingInvoiceId) {
      const invoiceRes = await pool.query(
        "SELECT * FROM gt_invoices WHERE id = $1 AND client_id = $2 LIMIT 1",
        [existingInvoiceId, clientId]
      );
      if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada.');
      const invoice = invoiceRes.rows[0];
      if (invoice.qr_code && invoice.qr_code_base64 && invoice.updated_at &&
          (Date.now() - new Date(invoice.updated_at).getTime() < 30 * 60 * 1000)) {
        return toConvex(invoice);
      }
      const amount = parseFloat(invoice.amount);
      const planName = invoice.notes?.startsWith('grillflow:premium') ? 'Plano Premium' : 'Plano Básico';
      const description = `${planName} - GrillFlow`;
      const paymentData = await createPixPayment(amount, description, email, displayName);
      const updateRes = await pool.query(
        `UPDATE gt_invoices SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
         WHERE id = $5 RETURNING *`,
        [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, invoice.id]
      );
      return toConvex(updateRes.rows[0]);
    }

    const amount = (await currentGrillPrices(grillPool))[plan];
    if (!amount) throw new Error(`Plano inválido: ${plan}`);
    const planName = plan === 'premium' ? 'Plano Premium' : 'Plano Básico';
    const description = `${planName} - GrillFlow`;

    const existingRes = await pool.query(
      `SELECT * FROM gt_invoices WHERE client_id = $1 AND status = 'pending'
       AND notes = $2 AND ABS(amount - $3::numeric) < 0.005 AND created_at > NOW() - INTERVAL '30 minutes'
       ORDER BY created_at DESC LIMIT 1`,
      [clientId, `grillflow:${plan}`, amount]
    );
    if (existingRes.rows.length > 0) {
      const existingInvoice = existingRes.rows[0];
      if (!existingInvoice.qr_code) {
        const paymentData = await createPixPayment(amount, description, email, displayName);
        const updateRes = await pool.query(
          `UPDATE gt_invoices SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
           WHERE id = $5 RETURNING *`,
          [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, existingInvoice.id]
        );
        return toConvex(updateRes.rows[0]);
      }
      return toConvex(existingInvoice);
    }

    const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);
    const paymentData = await createPixPayment(amount, description, email, displayName);
    const insertRes = await pool.query(
      `INSERT INTO gt_invoices (
        id, client_id, amount, status, payment_method, payment_id, qr_code, qr_code_base64,
        mp_account_used, invoice_type, is_first_invoice, due_date, notes, created_at, updated_at
      ) VALUES (
        uuid_generate_v4(), $1, $2, 'pending', 'pix', $3, $4, $5, $6, 'monthly', false, $7, $8, NOW(), NOW()
      ) RETURNING *`,
      [
        clientId, amount,
        paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed,
        dueDate, `grillflow:${plan}`
      ]
    );
    console.log(`[GrillBilling] Fatura PIX criada para ${email} — Plano: ${planName} — R$${amount}`);
    return toConvex(insertRes.rows[0]);
  },

  'grill_billing:activatePlan': async (req, args) => {
    const { invoiceId } = args;
    if (!invoiceId) throw new Error('invoiceId é obrigatório.');

    const invoiceRes = await pool.query(
      `SELECT i.*, c.email as client_email FROM gt_invoices i
       JOIN gt_clients c ON i.client_id = c.id
       WHERE i.id = $1 LIMIT 1`,
      [invoiceId]
    );
    if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada.');
    const invoice = invoiceRes.rows[0];
    if (invoice.status !== 'paid') {
      throw new Error('Fatura ainda não está paga.');
    }
    const result = await syncPlatformAccessFromGtInvoice(invoice);
    return { success: true, ...result };
  },

  'grill:printJobs:enqueue': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const jobType = (args.jobType || args.type || '').toString().trim().toLowerCase();
    if (jobType !== 'kitchen' && jobType !== 'receipt') {
      throw new Error('Tipo de impressão inválido. Use kitchen ou receipt.');
    }
    const payload = args.payload && typeof args.payload === 'object' ? args.payload : {};
    const result = await grillPool.query(
      `INSERT INTO grill_print_jobs (id, organization_slug, job_type, payload, status, created_by, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3::jsonb, 'pending', $4, NOW())
       RETURNING *`,
      [grillUser.orgSlug, jobType, JSON.stringify(payload), grillUser.email || null]
    );
    return toConvex(result.rows[0]);
  },

  'grill:printJobs:claim': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    await ensureGrillPdvSchema();
    const limit = Math.min(Math.max(Number(args.limit) || 5, 1), 20);
    // Pendência velha não sai de repente quando o PC é ligado.
    await grillPool.query(
      `UPDATE grill_print_jobs
       SET status = 'expired', error = COALESCE(error, 'expirou sem imprimir')
       WHERE organization_slug = $1 AND status IN ('pending', 'printing')
         AND created_at < NOW() - INTERVAL '6 hours'`,
      [grillUser.orgSlug]
    );
    const result = await grillPool.query(
      `UPDATE grill_print_jobs
       SET status = 'printing', claimed_at = NOW(), attempts = attempts + 1
       WHERE id IN (
         SELECT id FROM grill_print_jobs
         WHERE organization_slug = $1
           AND (
             (status = 'pending' AND (claimed_at IS NULL OR claimed_at < NOW() - INTERVAL '30 seconds'))
             OR (status = 'printing' AND claimed_at < NOW() - INTERVAL '2 minutes' AND attempts < 5)
           )
         ORDER BY created_at ASC
         LIMIT $2
         FOR UPDATE SKIP LOCKED
       )
       RETURNING *`,
      [grillUser.orgSlug, limit]
    );
    return result.rows.map(toConvex);
  },

  'grill:printJobs:ack': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado');
    const id = args.id;
    if (!id) throw new Error('id é obrigatório.');
    const ok = args.status !== 'failed';
    await grillPool.query(
      `UPDATE grill_print_jobs
       SET status = CASE WHEN $3::boolean THEN 'printed' WHEN attempts < 5 THEN 'pending' ELSE 'failed' END,
           error = $4,
           claimed_at = NOW(),
           printed_at = CASE WHEN $3::boolean THEN NOW() END
       WHERE id = $1 AND organization_slug = $2 AND status = 'printing'`,
      [id, grillUser.orgSlug, ok, ok ? null : (args.error || 'falha ao imprimir')]
    );
    return { success: true };
  },
};

export const grillActions = {
  'adminAuth:createEmployeeAccount': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) {
      throw unauthorizedError('Não autenticado ou organização não associada.');
    }

    const { name, username, password, cargo, avatarUrl, corCargo, employeeId } = args;
    if (!name?.trim()) {
      throw new Error('Nome é obrigatório.');
    }
    if (!username || !password) {
      throw new Error('Usuário e senha são obrigatórios.');
    }

    const usernameNorm = username.toLowerCase().trim();
    // Sem "@": o login busca por usuário ou e-mail, e um e-mail aqui travaria a conta do dono dele.
    if (!/^[a-z0-9._-]{3,60}$/.test(usernameNorm)) {
      throw new Error('O usuário deve ter de 3 a 60 caracteres: letras sem acento, números, ponto, hífen ou sublinhado.');
    }
    const email = `${usernameNorm}@${grillUser.orgSlug.toLowerCase()}.com`;

    let employeeResultId = employeeId || null;
    if (employeeResultId) {
      const existing = await grillPool.query(
        'SELECT id, nome, login_email, ativo FROM grill_employees WHERE id = $1 AND organization_slug = $2 LIMIT 1',
        [employeeResultId, grillUser.orgSlug]
      );
      const employee = existing.rows[0];
      if (!employee) {
        throw new Error('Colaborador não encontrado.');
      }
      if (employee.ativo === false) {
        throw new Error('Este funcionário está desativado. Ative-o antes de criar o login.');
      }
      const current = await findEmployeeAccount(grillUser.orgSlug, employee);
      if (current && current.active !== false) {
        throw new Error('Este funcionário já tem login. Atualize a tela e use "Nova senha".');
      }
    }

    const bcrypt = (await import('bcrypt')).default;
    const BCRYPT_ROUNDS = 12;
    const passwordHash = await bcrypt.hash(validateNewPassword(password), BCRYPT_ROUNDS);

    const roleInAuth = mapCargoToAuthRole(cargo);

    const userExists = await pool.query(
      `SELECT id, username, email, app, role, active, organization_slug FROM auth_users
        WHERE LOWER(email) = $1 OR LOWER(username) = $2`,
      [email, usernameNorm]
    );
    // Login desativado desta loja (funcionário removido) pode ser reaproveitado, se nenhuma ficha o usa.
    let reusable = null;
    if (userExists.rows.length === 1) {
      const match = userExists.rows[0];
      if (
        match.active === false && match.app === 'grillflow' &&
        String(match.role || '').startsWith('grill_') &&
        String(match.email).toLowerCase() === email &&
        String(match.organization_slug || '').toLowerCase() === grillUser.orgSlug.toLowerCase()
      ) {
        const linked = await grillPool.query(
          `SELECT 1 FROM grill_employees
            WHERE organization_slug = $1 AND LOWER(login_email) = $2 AND id::text <> $3 LIMIT 1`,
          [grillUser.orgSlug, email, String(employeeResultId || '')]
        );
        if (linked.rows.length === 0) reusable = match;
      }
    }
    if (userExists.rows.length > 0 && !reusable) {
      const match = userExists.rows[0];
      if ((match.username || '').toLowerCase() === usernameNorm) {
        throw new Error(`O usuário "${usernameNorm}" já está em uso no ${authAppLabel(match.app)}. Escolha outro.`);
      }
      throw new Error('Este e-mail já está em uso.');
    }

    let authUserId = reusable?.id;
    if (reusable) {
      await pool.query(
        `UPDATE auth_users SET username = $1, password_hash = $2, role = $3, active = true,
                needs_password_change = true, grill_permissions = NULL, refresh_token = NULL
          WHERE id = $4`,
        [usernameNorm, passwordHash, roleInAuth, reusable.id]
      );
    } else {
      const insertedAuth = await pool.query(
        `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
         VALUES ($1, $2, $3, $4, 'grillflow', $5, $6, true, true)
         RETURNING id`,
        [
          usernameNorm,
          email,
          passwordHash,
          roleInAuth,
          grillUser.orgSlug,
          grillUser.email,
        ]
      );
      authUserId = insertedAuth.rows[0].id;
    }

    // A conta fica em outro banco: se a ficha falhar, ela é desfeita para o usuário não ficar preso.
    let resolvedEmployeeId = employeeResultId;
    let client;
    try {
      client = await grillPool.connect();
      await client.query('BEGIN');
      await client.query(
        `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, 'employee', NOW(), NOW())
         ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = 'employee', firebase_uid = COALESCE($2, grill_users.firebase_uid), updated_at = NOW()`,
        [email, authUserId.toString(), grillUser.orgSlug]
      );

      if (resolvedEmployeeId) {
        await client.query(
          `UPDATE grill_employees
           SET nome = $1, cargo = $2, avatar_url = COALESCE($3, avatar_url), cor_cargo = COALESCE($4, cor_cargo), updated_at = NOW()
           WHERE id = $5 AND organization_slug = $6`,
          [name.trim(), cargo || 'Garçom', avatarUrl || null, corCargo || null, resolvedEmployeeId, grillUser.orgSlug]
        );
      } else {
        const employeeResult = await client.query(
          `INSERT INTO grill_employees (id, organization_slug, nome, cargo, ativo, avatar_url, cor_cargo, created_at, updated_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, true, $4, $5, NOW(), NOW())
           RETURNING id`,
          [
            grillUser.orgSlug,
            name.trim(),
            cargo || 'Garçom',
            avatarUrl || null,
            corCargo || null,
          ]
        );
        resolvedEmployeeId = employeeResult.rows[0].id;
      }

      // Vínculo explícito funcionário → login (contas antigas usam o e-mail derivado do nome).
      await client.query(
        'UPDATE grill_employees SET login_email = $1 WHERE id = $2 AND organization_slug = $3',
        [email, resolvedEmployeeId, grillUser.orgSlug]
      );
      await client.query('COMMIT');
    } catch (error) {
      if (client) await client.query('ROLLBACK').catch(() => {});
      // Conta nova é apagada; conta reaproveitada volta a ficar desativada.
      await pool.query(
        reusable
          ? 'UPDATE auth_users SET active = false WHERE id = $1'
          : 'DELETE FROM auth_users WHERE id = $1',
        [authUserId]
      ).catch((undoError) => console.error('[Grill] Login sem ficha não desfeito:', authUserId, undoError.message));
      throw error;
    } finally {
      client?.release();
    }

    console.log(`[Convex Emu] Employee Account created: ${usernameNorm} / ${email} (Auth ID: ${authUserId})`);
    return {
      uid: authUserId.toString(),
      employeeId: resolvedEmployeeId,
      username: usernameNorm,
      email,
      role: roleInAuth,
    };
  },

  'adminAuth:changeEmployeePassword': async (req, args) => {
    const authHeader = req.headers['authorization'];
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw unauthorizedError('Não autenticado.');
    }
    const token = authHeader.substring(7);
    let userId;
    try {
      const payload = jwt.verify(token, JWT_SECRET);
      userId = payload.sub;
    } catch (e) {
      throw new Error('Token inválido ou expirado.');
    }

    // 400, não 401: senha errada não é sessão vencida e não deve disparar renovação de token.
    const invalid = (message) => Object.assign(new Error(message), { statusCode: 400 });
    const newPassword = String(args?.newPassword ?? '');
    if (newPassword.length < 6) {
      throw invalid('A nova senha deve ter no mínimo 6 caracteres.');
    }

    const bcrypt = (await import('bcrypt')).default;
    const BCRYPT_ROUNDS = 12;
    const found = await pool.query(
      'SELECT password_hash, needs_password_change FROM auth_users WHERE id = $1 AND active = true LIMIT 1',
      [userId]
    );
    const user = found.rows[0];
    if (!user) throw unauthorizedError('Não autenticado.');
    // Só o primeiro acesso dispensa a senha atual: quem pega uma sessão aberta não toma a conta.
    if (!user.needs_password_change) {
      const current = String(args?.currentPassword ?? '');
      if (!current) throw invalid('Informe a senha atual.');
      if (!(await bcrypt.compare(current, user.password_hash))) throw invalid('Senha atual incorreta.');
    }
    if (await bcrypt.compare(newPassword, user.password_hash)) {
      throw invalid('A nova senha precisa ser diferente da atual.');
    }
    const passwordHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);

    await pool.query(
      'UPDATE auth_users SET password_hash = $1, needs_password_change = false WHERE id = $2',
      [passwordHash, userId]
    );

    console.log(`[Convex Emu] Password changed successfully for user ID: ${userId}`);
    return {};
  },

  // Admin da loja redefine a senha de um colaborador; ele troca a senha no próximo login.
  'adminAuth:resetEmployeePassword': async (req, args) => {
    const { grillUser, employee, account } = await resolveManagedEmployeeAccount(req, args?.employeeId);
    if (employee.ativo === false) {
      throw new Error('Este funcionário está desativado. Ative-o antes de redefinir a senha.');
    }
    // A senha do dono só é trocada por ele mesmo ou pelo suporte da plataforma.
    const accountEmail = String(account.email).toLowerCase();
    if (accountEmail !== String(grillUser.email).toLowerCase()
      && !['admin', 'flowos_admin', 'alinhamento_admin'].includes(grillUser.role)) {
      const owner = await grillPool.query(
        "SELECT 1 FROM grill_users WHERE LOWER(email) = $1 AND role = 'owner' LIMIT 1",
        [accountEmail]
      );
      if (owner.rows.length > 0) throw new Error('A senha do dono não pode ser redefinida pela tela de equipe.');
    }
    const newPassword = validateNewPassword(args?.newPassword);

    const bcrypt = (await import('bcrypt')).default;
    const passwordHash = await bcrypt.hash(newPassword, 12);
    // Ficha ativa com login desativado (sobra antiga): redefinir a senha reativa o acesso.
    await pool.query(
      'UPDATE auth_users SET password_hash = $1, needs_password_change = true, active = true WHERE id = $2',
      [passwordHash, account.id]
    );
    console.log(`[Convex Emu] Password reset by admin for auth user ${account.id}`);
    return { email: account.email };
  },
};

// Gestão da loja: barrada aqui para garçom, caixa e cozinha.
restrictToOrgAdmin(grillQueries, getGrillUserFromRequest);
restrictToOrgAdmin(grillMutations, getGrillUserFromRequest);
restrictToOrgAdmin(grillActions, getGrillUserFromRequest);
