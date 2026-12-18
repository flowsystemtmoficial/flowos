// Handlers FitFlow — catalog (9 queries, 14 mutations).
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

export const catalogQueries = {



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


  // testimonials:listByCT
  'testimonials:listByCT': async (req, args) => {
    return [];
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
};

export const catalogMutations = {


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


  // testimonials:updateStatus
  'testimonials:updateStatus': async (req, args) => {
    return { success: true };
  },
};
