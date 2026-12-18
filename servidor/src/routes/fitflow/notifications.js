// Handlers FitFlow — notifications (5 queries, 4 mutations).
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

export const notificationsQueries = {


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
};

export const notificationsMutations = {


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
};
