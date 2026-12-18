// Handlers FitFlow — events (12 queries, 21 mutations).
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

export const eventsQueries = {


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
};

export const eventsMutations = {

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
};
