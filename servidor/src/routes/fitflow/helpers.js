// Helpers compartilhados pelos handlers do FitFlow.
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

export function normalizeUuidList(value) {
  if (!Array.isArray(value)) return [];
  return [...new Set(value.map((id) => String(id || '').trim()).filter(Boolean))];
}

export function parseFitflowBirthDate(value, { required = false } = {}) {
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

export function memberIsInstructor(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['instructor', 'instrutor', 'professor'].includes(r));
}

export function memberIsAdmin(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['admin', 'owner', 'dono'].includes(r));
}

export function memberIsStudent(roles) {
  const normalized = (Array.isArray(roles) ? roles : [roles || 'student']).map((r) => String(r).toLowerCase());
  return normalized.some((r) => ['student', 'aluno'].includes(r));
}

export const PLATFORM_PLAN_LIMITS = {
  starter: { maxStudents: 50, maxInstructors: 3 },
  basico: { maxStudents: 50, maxInstructors: 3 },
  growth: { maxStudents: 100, maxInstructors: 5 },
  pro: { maxStudents: 200, maxInstructors: 10 },
  elite: { maxStudents: null, maxInstructors: null },
  'white-label': { maxStudents: null, maxInstructors: null },
};

export function normalizePlatformPlanName(planName) {
  const plan = String(planName || 'basico').toLowerCase().trim();
  if (plan === 'basico') return 'starter';
  if (plan === 'white-label') return 'elite';
  return plan;
}

export function getPlatformPlanLimits(planName) {
  const key = normalizePlatformPlanName(planName);
  return PLATFORM_PLAN_LIMITS[key] || PLATFORM_PLAN_LIMITS.basico;
}

export async function getOrganizationPlatformPlan(organizationId) {
  const orgRes = await fitflowPool.query(
    'SELECT platform_plan FROM organizations WHERE id = $1 LIMIT 1',
    [organizationId]
  );
  return orgRes.rows[0]?.platform_plan || 'basico';
}

export async function countActiveStudentsForOrg(organizationId) {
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

export async function countActiveInstructorsForOrg(organizationId) {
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

export async function assertStudentQuotaAvailable(organizationId, { increment = 1 } = {}) {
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

export async function assertInstructorQuotaAvailable(organizationId, { increment = 1, excludeMemberId = null } = {}) {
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

export function mapFitInvoiceForClient(inv) {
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

export function memberCanTeachClass(roles) {
  return memberIsInstructor(roles) || memberIsAdmin(roles);
}

export async function ensureOrganizationAdminMemberRecords(organizationId) {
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

export async function syncMemberStaffUserRecord({ organizationId, email, name, roles, username }) {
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

export async function syncMemberStudentCategories(orgId, memberId, categoryIds) {
  const ids = normalizeUuidList(categoryIds);
  await fitflowPool.query(
    `UPDATE members
     SET category_id = $1, category_ids = $2::jsonb, updated_at = NOW()
     WHERE id = $3 AND organization_id = $4`,
    [ids[0] || null, JSON.stringify(ids), memberId, orgId]
  );
}

export function mapPlanRow(row) {
  const plan = toConvex(row);
  plan.amount = (row.price_cents || 0) / 100.0;
  plan.type = row.duration_days === 1 ? 'daily' : 'monthly';
  plan.enrollsInAllCategories = row.enrolls_in_all_categories === true;
  return plan;
}

export async function planEnrollsInAllCategories(planId) {
  if (!planId) return false;
  const res = await fitflowPool.query(
    'SELECT enrolls_in_all_categories FROM fit_plans WHERE id = $1 LIMIT 1',
    [planId]
  );
  return res.rows[0]?.enrolls_in_all_categories === true;
}

export async function listOrganizationCategoryIds(orgId) {
  const res = await fitflowPool.query(
    `SELECT id FROM categories
     WHERE organization_id = $1 AND active = true
     ORDER BY name ASC`,
    [orgId]
  );
  return res.rows.map((row) => String(row.id));
}

export async function resolveMemberCategoryIds(orgId, planId, options = {}) {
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

export async function syncAllCategoriesPlanMembers(orgId, planId) {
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

export async function enrollAllCategoriesPlanMembersInCategory(orgId, categoryId) {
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

export async function syncInstructorCategories(orgId, memberId, instructorCategoryIds, instructorName) {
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

export async function fetchCategoryNamesByIds(orgId, categoryIds) {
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

export async function resolveMemberCategoryNames(orgId, member) {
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

export function mapCategoryListRow(r) {
  const conv = toConvex(r);
  conv.teacher = r.teacher_name || r.teacher || 'Sem Instrutor';
  conv.instructorPhotoUrl = r.instructor_photo_url || null;
  conv.iconType = r.icon_type || null;
  return conv;
}

export async function listActiveCategories(orgId) {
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

export function generateTempPassword(length = 8) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
  let out = '';
  for (let i = 0; i < length; i++) {
    out += chars[Math.floor(Math.random() * chars.length)];
  }
  return out;
}

export const INSTRUCTOR_ADMIN_MODULES = ['members', 'classes', 'events', 'profile', 'notifications'];

export function resolveAdminModules(memberRoles) {
  const roles = Array.isArray(memberRoles) ? memberRoles : [memberRoles || 'student'];
  const normalized = roles.map((r) => String(r).toLowerCase());
  if (normalized.some((r) => ['admin', 'owner', 'dono'].includes(r))) return null;
  if (normalized.some((r) => ['instructor', 'instrutor', 'professor'].includes(r))) {
    return [...INSTRUCTOR_ADMIN_MODULES];
  }
  return null;
}

export function adminModulesMatch(expected, current) {
  const a = Array.isArray(expected) ? [...expected].sort() : null;
  const b = Array.isArray(current) ? [...current].sort() : null;
  if (a === null && (b === null || b.length === 0)) return true;
  if (a === null || b === null) return false;
  if (a.length !== b.length) return false;
  return a.every((m, i) => m === b[i]);
}

export function syncAdminModulesIfNeeded(user, rolesArray) {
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

export function getAdminModules(user) {
  const modules = user?.admin_modules;
  return Array.isArray(modules) ? modules : null;
}

export function assertModuleAccess(user, moduleId) {
  if (!hasRestrictedAdminAccess(user)) return;
  const modules = getAdminModules(user);
  if (!modules || !modules.includes(moduleId)) {
    throw new Error('Você não tem permissão para acessar este módulo.');
  }
}

const FITFLOW_MANAGER_ROLES = /^(admin|manager|fitflow_admin|fitflow_manager|owner|dono)$/i;

/** Dono/gestor da academia (ou admin da plataforma). Aluno e instrutor não entram. */
export function isFitflowManager(user) {
  return Boolean(
    user?.isGlobalAdmin || user?.isOrgAdminMember || FITFLOW_MANAGER_ROLES.test(String(user?.role || '')),
  );
}

/** Qualquer pessoa da equipe (gestor ou instrutor com módulos). Aluno não entra. */
export function isFitflowStaff(user) {
  return isFitflowManager(user) || hasRestrictedAdminAccess(user);
}

/** Dono/gestor, ou equipe com o módulo liberado em `admin_modules`. */
export function canUseStaffModule(user, moduleId) {
  if (hasRestrictedAdminAccess(user)) {
    const modules = getAdminModules(user);
    return modules.includes(moduleId) || modules.includes('*');
  }
  return isFitflowManager(user);
}

export function assertStaffModule(user, moduleId, message) {
  if (!canUseStaffModule(user, moduleId)) {
    throw new Error(message || 'Você não tem permissão para esta ação.');
  }
}

/** Escrita reservada a dono/gestor sem restrição de módulos. */
export function assertRestrictedWriteAccess(user, message) {
  if (hasRestrictedAdminAccess(user) || !isFitflowManager(user)) {
    throw new Error(message || 'Você não tem permissão para esta ação.');
  }
}

export function assertEventsWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para editar eventos.');
}

export function assertMemberWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para alterar membros.');
}

export function buildUploadUrl(req, storageId) {
  if (!storageId) return null;
  return `${getBaseUrl(req)}/uploads/${storageId}`;
}

export async function createStoreOrderWithPayment({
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

export async function mapStoreOrderForAdmin(orderRow) {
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

export function assertCategoryWriteAccess(user) {
  assertRestrictedWriteAccess(user, 'Você não tem permissão para alterar turmas.');
  const role = String(user?.role || '').toLowerCase();
  if (role === 'student' || role === 'member' || role === 'aluno') {
    throw new Error('Você não tem permissão para alterar turmas.');
  }
}

export function canViewMemberBilling(user) {
  return !hasRestrictedAdminAccess(user);
}

export function stripMemberFinancialFields(member) {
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

export async function upsertFitflowUserForAuth({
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

export async function findFitflowLocalUser({ normalizedEmail, authId, organizationId = null }) {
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

export async function findMemberByEmailAndOrg(email, organizationId) {
  if (!email || !organizationId) return null;
  const res = await fitflowPool.query(
    `SELECT * FROM members
     WHERE LOWER(email) = $1 AND organization_id = $2
     LIMIT 1`,
    [String(email).toLowerCase().trim(), organizationId]
  );
  return res.rows[0] || null;
}

export async function syncLocalUserForOrganization({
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

export function resolveUserRoleFromMember(localUser, member) {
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

export function hasRestrictedAdminAccess(user) {
  const modules = user?.admin_modules;
  return Array.isArray(modules) && modules.length > 0;
}

export function assertCanManageEventLifecycle(user) {
  assertEventsWriteAccess(user);
}

const ACCOUNT_NOT_MANAGEABLE =
  'Esta conta de acesso não é exclusiva desta academia. Peça ao próprio usuário para redefinir a senha.';

/**
 * `auth_users` é compartilhada por todos os produtos: a academia só pode mexer no
 * login (senha, username) de uma conta FitFlow que não tenha vínculo fora dela.
 */
export async function isAuthAccountOwnedByOrg(authUser, organizationId) {
  if (!authUser?.id || !organizationId) return false;
  if (!/^fitflow/i.test(String(authUser.role || ''))) return false;
  if (authUser.app && authUser.app !== 'fitflow') return false;

  const orgRes = await fitflowPool.query(
    'SELECT slug, subdomain FROM organizations WHERE id = $1 LIMIT 1',
    [organizationId],
  );
  const slugs = [orgRes.rows[0]?.slug, orgRes.rows[0]?.subdomain]
    .filter(Boolean)
    .map((s) => String(s).trim().toLowerCase());
  const foreignSlug = (slug) => Boolean(slug) && !slugs.includes(String(slug).trim().toLowerCase());

  if (foreignSlug(authUser.organization_slug)) return false;

  const access = await pool.query(
    'SELECT app, organization_slug FROM user_app_access WHERE user_id = $1',
    [authUser.id],
  );
  if (access.rows.some((r) => r.app !== 'fitflow' || foreignSlug(r.organization_slug))) return false;

  const email = String(authUser.email || '').trim().toLowerCase();
  const elsewhere = await fitflowPool.query(
    `SELECT 1 FROM members WHERE LOWER(email) = $1 AND organization_id <> $2
     UNION ALL
     SELECT 1 FROM users WHERE (LOWER(email) = $1 OR token_identifier = $3) AND organization_id <> $2
     LIMIT 1`,
    [email, organizationId, String(authUser.id)],
  );
  return elsewhere.rows.length === 0;
}

export async function findAuthAccountByEmail(email) {
  const res = await pool.query(
    'SELECT id, email, username, role, app, organization_slug FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
    [String(email || '').trim().toLowerCase()],
  );
  return res.rows[0] || null;
}

/**
 * Quem pode trocar a senha de `email` em nome da academia. Devolve a conta (ou null
 * se o e-mail não tem login). Sem `actor` só vale o vínculo da conta com a academia.
 */
export async function assertCanSetMemberPassword(email, { organizationId, actor = null } = {}) {
  const account = await findAuthAccountByEmail(email);
  if (!account) return null;
  if (actor?.isGlobalAdmin) return account;

  const normalizedEmail = String(account.email || '').trim().toLowerCase();
  if (actor && normalizedEmail === String(actor.email || '').trim().toLowerCase()) return account;

  if (!(await isAuthAccountOwnedByOrg(account, organizationId))) {
    throw new Error(ACCOUNT_NOT_MANAGEABLE);
  }

  // Instrutor redefine senha de aluno, nunca de gestor ou de outro instrutor.
  if (actor && !isFitflowManager(actor)) {
    const staff = await fitflowPool.query(
      `SELECT 1 FROM members
        WHERE organization_id = $1 AND LOWER(email) = $2
          AND roles::text[] && ARRAY['admin','owner','dono','instructor','instrutor','professor']::text[]
       UNION ALL
       SELECT 1 FROM users
        WHERE organization_id = $1 AND LOWER(email) = $2
          AND (role::text ILIKE 'admin' OR role::text ILIKE 'manager')
       LIMIT 1`,
      [organizationId, normalizedEmail],
    );
    if (account.role !== 'fitflow_user' || staff.rows.length > 0) {
      throw new Error('Você não tem permissão para alterar a senha deste usuário.');
    }
  }
  return account;
}

export async function ensureMemberAppAccess({ email, name, password, organizationId, memberRoles, orgSubdomain, username, photoUrl }) {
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

  await assertCanSetMemberPassword(normalizedEmail, { organizationId });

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

export async function syncMemberUsername({ email, organizationId, username, memberName, memberRoles }) {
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

  const account = await findAuthAccountByEmail(normalizedEmail);
  if (account && !(await isAuthAccountOwnedByOrg(account, organizationId))) {
    // Reenviar o mesmo username ao salvar o cadastro não é uma troca.
    if (String(account.username || '').toLowerCase() === uTrim) return;
    throw new Error(ACCOUNT_NOT_MANAGEABLE);
  }

  const authRes = { rows: account ? [account] : [] };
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

export async function updateMemberPassword(email, password, { requireChange = false, organizationId, actor } = {}) {
  if (!actor) throw new Error('Não autorizado.');
  const account = await assertCanSetMemberPassword(email, { organizationId, actor });
  if (!account) throw new Error('Este membro não possui conta de acesso ao app.');
  const normalizedEmail = String(email).toLowerCase().trim();
  const passwordHash = await bcrypt.hash(String(password).trim(), 12);
  const result = await pool.query(
    `UPDATE auth_users
     SET password_hash = $1, needs_password_change = $2, updated_at = NOW()
     WHERE id = $3
     RETURNING id`,
    [passwordHash, requireChange, account.id]
  );
  if (result.rowCount === 0) {
    throw new Error('Este membro não possui conta de acesso ao app.');
  }
}


export function isFlowosGlobalAdminFromReq(req) {
  const authHeader = req.headers['authorization'];
  if (!authHeader?.startsWith('Bearer ')) return false;
  try {
    const payload = jwt.verify(authHeader.substring(7), JWT_SECRET);
    return payload.role === 'flowos_admin';
  } catch (_) {
    return false;
  }
}

export async function resolveOrgIdFromSlug(slug) {
  const normalized = String(slug || '').trim().toLowerCase();
  if (!normalized || normalized === 'fitflow') return null;
  const res = await fitflowPool.query(
    'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
    [normalized]
  );
  return res.rows[0]?.id || null;
}

export async function applyActingOrganization(req, user, isGlobalAdmin) {
  if (!user) return user;
  const slugOrgId = await resolveOrgIdFromSlug(req.headers['x-org-slug']);
  if (slugOrgId) {
    if (isGlobalAdmin || user.organization_id === slugOrgId) {
      user.organization_id = slugOrgId;
    }
  }
  return user;
}


export async function requirePaymentAccess(req,paymentId) {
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
export async function getFitflowUser(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;

  const isGlobalAdmin = isFlowosGlobalAdminFromReq(req);

  // Slug da organização white label enviado pelo app via header X-Org-Slug.
  // Usado como fallback quando o usuário ainda não está sincronizado localmente.
  const orgSlugFromHeader = req.headers['x-org-slug'] || null;

  // 1. Busca na tabela local do Fitflow
  const result = await fitflowPool.query(
    'SELECT * FROM users WHERE LOWER(email) = LOWER($1) LIMIT 1',
    [email]
  );
  let user = result.rows[0];

  // 2. Se o usuário não existe na tabela local do Fitflow, vamos buscar e sincronizar suas permissões no banco global do FGA
  if (!user) {
    try {
      const authUserRes = await pool.query(
        'SELECT id, username, role, app, organization_slug FROM auth_users WHERE email = $1 LIMIT 1',
        [email]
      );
      const authUser = authUserRes.rows[0];
      
      if (authUser) {
        // Busca o acesso ao FitFlow deste usuário na tabela global user_app_access
        const accessRes = await pool.query(
          "SELECT role, organization_slug FROM user_app_access WHERE user_id = $1 AND app = 'fitflow' LIMIT 1",
          [authUser.id]
        );
        const access = accessRes.rows[0]
          || (authUser.app === 'fitflow' && authUser.organization_slug
            ? { role: authUser.role, organization_slug: authUser.organization_slug }
            : null);
        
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
              [authUser.id.toString(), email.split('@')[0], email, access.role === 'fitflow_admin' ? 'Admin' : access.role === 'fitflow_manager' ? 'Manager' : 'Employee', org.id]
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

  // 3. Cadastro de membro em uma única academia também é vínculo (entra sem papel de gestor,
  // a não ser que o próprio cadastro diga que é admin).
  if (!user && !isGlobalAdmin) {
    const links = await fitflowPool.query(
      'SELECT DISTINCT organization_id FROM members WHERE LOWER(email) = LOWER($1) LIMIT 2',
      [email]
    );
    if (links.rows.length === 1) {
      const authUser = (await pool.query(
        'SELECT id, username FROM auth_users WHERE LOWER(email) = LOWER($1) LIMIT 1',
        [email]
      )).rows[0];
      if (authUser) {
        user = await syncLocalUserForOrganization({
          authUser,
          normalizedEmail: email.toLowerCase(),
          organizationId: links.rows[0].organization_id,
        });
      }
    }
  }

  // O admin da plataforma atua na academia enviada em X-Org-Slug.
  if (isGlobalAdmin) {
    const slugOrgId = await resolveOrgIdFromSlug(orgSlugFromHeader);
    if (!user) {
      user = {
        id: 'flowos-admin',
        name: email.split('@')[0],
        email,
        organization_id: slugOrgId,
        role: 'Admin',
      };
    } else if (!user.organization_id) {
      user.organization_id = slugOrgId;
    }
    user.isGlobalAdmin = true;
  } else if (!user?.organization_id) {
    // Sem usuário/vínculo FitFlow: acesso negado.
    return null;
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

  if (user && !isFitflowManager(user) && user.organization_id) {
    const staffMember = await fitflowPool.query(
      `SELECT roles FROM members
        WHERE organization_id = $1 AND LOWER(email) = LOWER($2)
        LIMIT 1`,
      [user.organization_id, user.email]
    );
    const roles = staffMember.rows[0]?.roles;
    if (roles && memberIsAdmin(roles)) {
      user.isOrgAdminMember = true;
    } else if (roles && memberIsInstructor(roles) && !hasRestrictedAdminAccess(user)) {
      user.admin_modules = [...INSTRUCTOR_ADMIN_MODULES];
    }
  }

  return user || null;
}

export async function resolveMemberBillingAmounts({ planId, monthlyAmount, discountAmount }) {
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

export async function ensureInitialMonthlyPayment({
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

export function formatDateOnly(value) {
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

export function normalizeDateOnlyInput(value) {
  return formatDateOnly(value);
}

export function mapPaymentForClient(row) {
  const conv = toConvex(row);
  conv.dueDate = formatDateOnly(row.due_date);
  if (row.paid_at) conv.paidAt = formatDateOnly(row.paid_at);
  conv.expectedAmount = (row.expected_amount || 0) / 100.0;
  conv.paidAmount = (row.paid_amount || 0) / 100.0;
  return conv;
}

export async function assertMemberInOrg(memberId, organizationId) {
  const res = await fitflowPool.query(
    'SELECT id, partnership_approval_status FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [memberId, organizationId]
  );
  if (res.rows.length === 0) throw new Error('Membro não encontrado.');
  return res.rows[0];
}

export async function applyPartnershipApproved(memberId, organizationId) {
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

export async function clearPartnership(memberId, organizationId, status = 'none') {
  await fitflowPool.query(
    `UPDATE members
     SET partnership_approval_status = $1, updated_at = NOW()
     WHERE id = $2 AND organization_id = $3`,
    [status, memberId, organizationId]
  );
  await syncMemberPaymentStatus(memberId);
}

export async function resolveOpemEvent() {
  const eventRes = await fitflowPool.query(
    `SELECT id, organization_id, price_cents, title, starts_at, ends_at
     FROM fit_events
     WHERE title ILIKE '%OPEN ITAPIPOCA%' OR title ILIKE '%OPEM ITAPIPOCA%'
     LIMIT 1`
  );
  return eventRes.rows[0] || null;
}

export async function resolveOpemMemberOrg() {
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

export function isOpemEventTitle(title) {
  const normalized = String(title || '').toUpperCase();
  return normalized.includes('OPEN ITAPIPOCA') || normalized.includes('OPEM ITAPIPOCA');
}

export async function resolveMemberOrgForEvent(eventRow) {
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

export function mapPriceLotRow(r) {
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

export function computeLotAvailability(lot, now = Date.now()) {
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

export async function fetchEventPriceLots(eventId) {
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

export function pickCurrentLot(lots, now = Date.now()) {
  return lots.find((lot) => computeLotAvailability(lot, now) === 'active') || null;
}

export async function resolveAuthEmailFromIdentifier(identifier) {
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

export function isProvisionalPhoneEmail(email) {
  return String(email || '').toLowerCase().endsWith('@phone.fitflow.local');
}

export function isSyntheticMemberEmail(email) {
  const value = String(email || '').toLowerCase().trim();
  return value.endsWith('@member.fitflow') || value.endsWith('@phone.fitflow.local');
}

/** E-mail visível ao admin — esconde provisórios usados só para auth. */
export function publicMemberEmail(email) {
  return isSyntheticMemberEmail(email) ? null : (email || null);
}

export function generateUsernameFromName(fullName) {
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

export async function allocateUniqueUsername(fullName) {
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

export function buildMemberAuthEmail(username, organizationId) {
  const normalizedUsername = String(username || '').trim().toLowerCase().replace(/[^a-z0-9._]/g, '');
  const orgKey = String(organizationId || '').replace(/-/g, '');
  if (!normalizedUsername || !orgKey) return null;
  return `${normalizedUsername}.${orgKey}@member.fitflow`;
}

export async function isUsernameTaken(username, excludeUsername = null) {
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

export async function suggestAvailableUsernames(baseUsername) {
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

export const {
  studentEventQueries,
  studentEventMutations,
  studentEventActions,
} = createStudentEventHandlers({ getFitflowUser, findMemberByEmailAndOrg });
