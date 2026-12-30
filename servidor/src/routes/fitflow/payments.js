// Handlers FitFlow — payments (12 queries, 17 mutations).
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
  canUseStaffModule,
  assertStaffModule,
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

/** Fatura da academia para a equipe (módulo) ou a própria fatura do aluno. */
async function findAccessiblePayment(user, id, modules) {
  const staff = modules.some((m) => canUseStaffModule(user, m));
  const res = await fitflowPool.query(
    `SELECT p.* FROM payments p
       LEFT JOIN members m ON m.id = p.member_id
      WHERE p.id = $1
        AND (LOWER(m.email) = LOWER($2) OR ($3::boolean AND p.organization_id = $4))
      LIMIT 1`,
    [id, user.email, staff, user.organization_id]
  );
  return res.rows[0] || null;
}

/** Fatura da academia do usuário; escrita exige o módulo financeiro. */
async function requireOrgPayment(req, id) {
  const user = await getFitflowUser(req);
  if (!user || !user.organization_id) throw new Error('Não autorizado.');
  assertStaffModule(user, 'finance', 'Você não tem permissão para alterar cobranças.');
  if (!id) throw new Error('ID do pagamento é obrigatório.');
  const res = await fitflowPool.query(
    'SELECT * FROM payments WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [id, user.organization_id]
  );
  if (res.rows.length === 0) throw new Error('Pagamento não encontrado.');
  return { user, payment: res.rows[0] };
}

export const paymentsQueries = {


  // payments:listByStudentId — faturas do aluno
  'payments:listByStudentId': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      `SELECT p.* FROM payments p
         JOIN members m ON m.id = p.member_id
        WHERE p.member_id = $1 AND p.organization_id = $2
          AND ($3::boolean OR LOWER(m.email) = LOWER($4))
        ORDER BY p.due_date DESC`,
      [studentId, user.organization_id, canUseStaffModule(user, 'finance'), user.email]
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


  // payments:getPaymentById — busca uma fatura/diária específica por ID
  'payments:getPaymentById': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    if (!id) throw new Error('ID do pagamento é obrigatório.');

    const payment = await findAccessiblePayment(user, id, ['finance']);
    if (!payment) throw new Error('Pagamento não encontrado.');
    return mapPaymentForClient(payment);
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

    const payment = await findAccessiblePayment(user, id, ['finance', 'store']);
    if (!payment) return null;

    return {
      status: payment.status,
      type: payment.type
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
};

export const paymentsMutations = {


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
    await assertMemberInOrg(studentId, user.organization_id);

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
    await assertMemberInOrg(studentId, user.organization_id);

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
    assertStaffModule(
      user,
      payment.type === 'store' ? 'store' : 'finance',
      'Você não tem permissão para dar baixa em cobranças.'
    );

    const paidAmountCents =
      paidAmount !== undefined && paidAmount !== null
        ? Math.round(paidAmount * 100)
        : (payment.expected_amount || 0);
    const paidAtVal = paidAt ? new Date(paidAt) : new Date();

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'paid', paid_amount = $1, payment_method = $2, paid_at = $3, updated_at = NOW()
       WHERE id = $4 AND organization_id = $5`,
      [paidAmountCents, paymentMethod || 'other', paidAtVal, id, user.organization_id]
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
    const { id, expectedAmount, dueDate, referenceMonth, notes, cancelReason, status, paidAmount, clearPaymentMethod } = args;
    const { user, payment } = await requireOrgPayment(req, id);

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

    values.push(id, user.organization_id);
    await fitflowPool.query(
      `UPDATE payments SET ${updates.join(', ')}, updated_at = NOW() WHERE id = $${idx} AND organization_id = $${idx + 1}`,
      values
    );

    const { member_id: memberId, type: paymentType } = payment;
    if (memberId) {
      if (status === 'cancelled' && paymentType === 'monthly') {
        await fitflowPool.query(
          `UPDATE payments
           SET status = 'cancelled',
               cancel_reason = COALESCE(cancel_reason, 'Cancelado pelo administrador'),
               updated_at = NOW()
           WHERE member_id = $1
             AND organization_id = $2
             AND type = 'monthly'
             AND status IN ('pending', 'late')`,
          [memberId, user.organization_id]
        );
      }
      await syncMemberPaymentStatus(memberId);
    }

    return { success: true };
  },


  // payments:cancelPayment — cancela uma fatura
  'payments:cancelPayment': async (req, args) => {
    const { id, cancelReason } = args;
    const { user, payment } = await requireOrgPayment(req, id);
    const { member_id: memberId, type: paymentType } = payment;
    const finalReason = cancelReason || 'Cancelado pelo administrador';

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'cancelled', cancel_reason = $1, updated_at = NOW()
       WHERE id = $2 AND organization_id = $3`,
      [finalReason, id, user.organization_id]
    );

    if (memberId) {
      if (paymentType === 'monthly') {
        await fitflowPool.query(
          `UPDATE payments
           SET status = 'cancelled',
               cancel_reason = COALESCE(cancel_reason, $1),
               updated_at = NOW()
           WHERE member_id = $2
             AND organization_id = $3
             AND type = 'monthly'
             AND status IN ('pending', 'late')`,
          [finalReason, memberId, user.organization_id]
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

    const payment = await findAccessiblePayment(user, id, ['finance']);
    if (!payment) throw new Error('Pagamento não encontrado.');
    const ownCancelled = payment.status === 'cancelled' && payment.type === 'monthly';
    if (!canUseStaffModule(user, 'finance') && !ownCancelled) {
      throw new Error('Você não tem permissão para reativar esta cobrança.');
    }

    await fitflowPool.query(
      `UPDATE payments 
       SET status = 'pending', paid_amount = 0, payment_method = null, paid_at = null, cancel_reason = null, updated_at = NOW()
       WHERE id = $1 AND organization_id = $2`,
      [id, payment.organization_id]
    );

    const memberId = payment.member_id;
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
    const { id } = args;
    const { user, payment } = await requireOrgPayment(req, id);
    const memberId = payment.member_id;

    await fitflowPool.query(
      'DELETE FROM payments WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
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
};
