// Handlers FitFlow — members (14 queries, 16 mutations).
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
import {
  normalizeUuidList,
  parseFitflowBirthDate,
  memberIsInstructor,
  memberIsAdmin,
  memberIsStudent,
  PLATFORM_PLAN_LIMITS,
  normalizePlatformPlanName,
  getPlatformPlanLimits,
  getOrganizationPlatformPlan,
  countActiveStudentsForOrg,
  countActiveInstructorsForOrg,
  assertStudentQuotaAvailable,
  assertInstructorQuotaAvailable,
  mapFitInvoiceForClient,
  memberCanTeachClass,
  ensureOrganizationAdminMemberRecords,
  syncMemberStaffUserRecord,
  syncMemberStudentCategories,
  mapPlanRow,
  planEnrollsInAllCategories,
  listOrganizationCategoryIds,
  resolveMemberCategoryIds,
  syncAllCategoriesPlanMembers,
  enrollAllCategoriesPlanMembersInCategory,
  syncInstructorCategories,
  fetchCategoryNamesByIds,
  resolveMemberCategoryNames,
  mapCategoryListRow,
  listActiveCategories,
  generateTempPassword,
  INSTRUCTOR_ADMIN_MODULES,
  resolveAdminModules,
  adminModulesMatch,
  syncAdminModulesIfNeeded,
  getAdminModules,
  assertModuleAccess,
  assertRestrictedWriteAccess,
  assertEventsWriteAccess,
  assertMemberWriteAccess,
  buildUploadUrl,
  createStoreOrderWithPayment,
  mapStoreOrderForAdmin,
  assertCategoryWriteAccess,
  canViewMemberBilling,
  stripMemberFinancialFields,
  upsertFitflowUserForAuth,
  findFitflowLocalUser,
  findMemberByEmailAndOrg,
  syncLocalUserForOrganization,
  resolveUserRoleFromMember,
  hasRestrictedAdminAccess,
  assertCanManageEventLifecycle,
  ensureMemberAppAccess,
  syncMemberUsername,
  updateMemberPassword,
  isFlowosGlobalAdminFromReq,
  resolveOrgIdFromSlug,
  applyActingOrganization,
  requirePaymentAccess,
  getFitflowUser,
  assertStaffModule,
  isFitflowStaff,
  canUseStaffModule,
  assertCanSetMemberPassword,
  resolveMemberBillingAmounts,
  ensureInitialMonthlyPayment,
  formatDateOnly,
  normalizeDateOnlyInput,
  mapPaymentForClient,
  assertMemberInOrg,
  applyPartnershipApproved,
  clearPartnership,
  resolveOpemEvent,
  resolveOpemMemberOrg,
  isOpemEventTitle,
  resolveMemberOrgForEvent,
  mapPriceLotRow,
  computeLotAvailability,
  fetchEventPriceLots,
  pickCurrentLot,
  resolveAuthEmailFromIdentifier,
  isProvisionalPhoneEmail,
  isSyntheticMemberEmail,
  publicMemberEmail,
  generateUsernameFromName,
  allocateUniqueUsername,
  buildMemberAuthEmail,
  isUsernameTaken,
  suggestAvailableUsernames,
  studentEventQueries,
  studentEventMutations,
  studentEventActions,
} from './helpers.js';

// Graduação do aluno: faixa em texto livre (varia por arte marcial) e graus de 0 a 10. Vazio limpa.
const cleanBelt = (value) => String(value ?? '').trim().slice(0, 30) || null;
function cleanBeltDegrees(value) {
  if (value === null || value === undefined || value === '') return null;
  const n = Number(value);
  if (!Number.isInteger(n) || n < 0 || n > 10) throw new Error('Informe os graus da faixa entre 0 e 10.');
  return n;
}

export const membersQueries = {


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
    assertStaffModule(user, 'members');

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
    result.belt = member.belt || '';
    result.beltDegrees = member.belt_degrees ?? null;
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


  // members:listAllActiveStudents — lista os alunos ativos
  'members:listAllActiveStudents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id || !isFitflowStaff(user)) return [];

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


  // attendance:listByStudentId — presenças/check-ins do aluno
  'attendance:listByStudentId': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id || !isFitflowStaff(user)) return [];

    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      `SELECT c.* FROM checkins c
       INNER JOIN members m ON m.id = c.member_id
       WHERE c.member_id = $1 AND m.organization_id = $2
       ORDER BY c.checked_at DESC`,
      [studentId, user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },


  // attendance:getMyAttendance — presenças/check-ins do aluno logado
  'attendance:getMyAttendance': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) return [];

    // O mesmo e-mail pode ter cadastro em várias academias: busca só na academia da sessão.
    const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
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
    assertStaffModule(user, 'classes');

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
    assertStaffModule(user, 'classes');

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


  // members:getDashboardStats
  'members:getDashboardStats': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id || !isFitflowStaff(user)) {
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
      belt: memberRow?.belt || '',
      beltDegrees: memberRow?.belt_degrees ?? null,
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
    if (!user || !user.organization_id || !isFitflowStaff(user)) return { activeCount: 0, lateCount: 0 };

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


  // members:listPendingWithPayments
  'members:listPendingWithPayments': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id || !canUseStaffModule(user, 'finance')) return [];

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
    if (!user || !user.organization_id || !canUseStaffModule(user, 'finance')) return [];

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


  // members:listByCTPaginated
  'members:listByCTPaginated': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return { page: [], isDone: true, continueCursor: null };
    }
    assertStaffModule(user, 'members');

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
    if (!user || !user.organization_id || !isFitflowStaff(user)) return [];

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
};

export const membersMutations = {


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
    // E-mail de um cadastro sem login também conta: assumi-lo herdaria o papel dele.
    const takenByMember = await fitflowPool.query(
      'SELECT id FROM members WHERE LOWER(email) = $1 LIMIT 1',
      [newEmail]
    );
    if (taken.rows.length > 0 || takenByMember.rows.length > 0) {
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

        const orgId = user.organization_id || user.organizationId;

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

    const { name, email, phone, cpf, birthDate, planId, categoryId, categoryIds, instructorCategoryIds, notes, roles, imageStorageId, instagram, whatsapp, modalities, password, createAppAccess, isPartnership, username, monthlyAmount, discountAmount, dueDay, belt, beltDegrees } = args;

    const normalizedEmail = email && String(email).trim()
      ? String(email).trim().toLowerCase()
      : null;
    const resolvedUsername = username && String(username).trim()
      ? String(username).trim().toLowerCase()
      : null;
    const contactPhone = whatsapp || phone || null;

    const formattedBirthDate = parseFitflowBirthDate(birthDate);
    const memberRoles = roles || ['student'];
    const memberBelt = cleanBelt(belt);
    const memberBeltDegrees = cleanBeltDegrees(beltDegrees);
    // Só gera e-mail sintético (@member.fitflow) quando há login no app.
    const shouldCreateAppAccess = createAppAccess === true && Boolean(resolvedUsername);
    const memberEmail = normalizedEmail
      || (shouldCreateAppAccess ? buildMemberAuthEmail(resolvedUsername, organizationId) : null);
    const memberDueDay = Math.min(Math.max(Number(dueDay) || 10, 1), 28);

    // Antes de gravar: não reaproveitar login que não é desta academia.
    if (shouldCreateAppAccess) {
      await assertCanSetMemberPassword(memberEmail, { organizationId });
    }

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
       (id, organization_id, name, email, phone, whatsapp, modalities, cpf, birth_date, enrollment_date, status, plan_id, category_id, notes, roles, photo_url, payment_status, monthly_amount, discount_amount, final_amount, due_day, instagram, belt, belt_degrees, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), 'active', $9, $10, $11, $12, $13, 'pending', $14, $15, $16, $17, $18, $19, $20, NOW(), NOW())
       RETURNING id`,
      [organizationId, name, memberEmail, contactPhone, contactPhone, JSON.stringify(modalities || []), cpf, formattedBirthDate, planId, categoryId, notes, memberRoles, photoUrl, monthlyCents, discountCents, finalCents, memberDueDay,instagram?String(instagram).trim().slice(0,100):null, memberBelt, memberBeltDegrees]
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

    const { id, name, email, phone, cpf, birthDate, planId, categoryId, categoryIds, instructorCategoryIds, notes, status, roles, imageStorageId, whatsapp, modalities, password, username, monthlyAmount, discountAmount, dueDay, belt, beltDegrees } = args;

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
    const finalBelt = belt !== undefined ? cleanBelt(belt) : existing.belt;
    const finalBeltDegrees = beltDegrees !== undefined ? cleanBeltDegrees(beltDegrees) : existing.belt_degrees;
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

    // Antes de gravar: a senha só muda em conta que pertence a esta academia.
    let passwordEmail = null;
    if (password && String(password).trim()) {
      passwordEmail = finalEmail;
      if (!passwordEmail && username) {
        const authByUsername = await pool.query(
          'SELECT email FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
          [String(username).trim().toLowerCase()],
        );
        passwordEmail = authByUsername.rows[0]?.email || null;
      }
      if (passwordEmail && !(await assertCanSetMemberPassword(passwordEmail, { organizationId: user.organization_id, actor: user }))) {
        passwordEmail = null;
      }
    }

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
      finalBelt,
      finalBeltDegrees,
    ];
    
    let syncedPhotoUrl = undefined;
    if (imageStorageId !== undefined) {
      let photoUrl = null;
      if (imageStorageId) {
        photoUrl = `${getBaseUrl(req)}/uploads/${imageStorageId}`;
      }
      syncedPhotoUrl = photoUrl;
      photoUrlQuery = `, photo_url = $20`;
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
         monthly_amount = $14, discount_amount = $15, final_amount = $16, due_day = $17,
         belt = $18, belt_degrees = $19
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

    if (passwordEmail) {
      await updateMemberPassword(passwordEmail, password, {
        requireChange: false,
        organizationId: user.organization_id,
        actor: user,
      });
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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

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

    assertStaffModule(user, 'members', 'Você não tem permissão para redefinir senhas.');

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
    await updateMemberPassword(member.email, plainPassword, {
      requireChange: isDefaultReset,
      organizationId: user.organization_id,
      actor: user,
    });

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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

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
    assertStaffModule(user, 'members', 'Você não tem permissão para alterar membros.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    const member = await assertMemberInOrg(studentId, user.organization_id);
    const nextStatus = member.partnership_approval_status === 'pending' ? 'rejected' : 'none';
    await clearPartnership(studentId, user.organization_id, nextStatus);

    return { success: true };
  },


  // attendance_admin:registerManualAttendance — registra presença manual do aluno hoje
  'attendance_admin:registerManualAttendance': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertStaffModule(user, 'classes');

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
};
