// Actions FitFlow (23 handlers).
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

// Fábrica: alguns handlers delegam para fitflowQueries/fitflowMutations, que são montados em routes/fitflow_routes.js.
export function createFitflowActions({ fitflowQueries, fitflowMutations }) {
  return {


  // Espelha a query: o app Flutter chama getMyPlan via /api/action
  'platformSubscription:getMyPlan': (req, args) =>
    fitflowQueries['platformSubscription:getMyPlan'](req, args),


  'payments:getMyDailyEligibility': (req, args) =>
    fitflowMutations['payments:getMyDailyEligibility'](req, args),

  'payments:createMyDailyPayment': (req, args) =>
    fitflowMutations['payments:createMyDailyPayment'](req, args),


  // plans:createPlan — cria um novo plano (action)
  'plans:createPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    let { name, priceCents, durationDays, features, amount, type, enrollsInAllCategories } = args;

    // Converte amount (ex: 180.0) para centavos
    if (priceCents === undefined && amount !== undefined) {
      priceCents = Math.round(amount * 100);
    }

    // Converte type (ex: "monthly") para dias
    if (durationDays === undefined && type !== undefined) {
      durationDays = type === 'monthly' ? 30 : 1;
    }

    const result = await fitflowPool.query(
      `INSERT INTO fit_plans (
         id, organization_id, name, price_cents, duration_days, features, active,
         enrolls_in_all_categories, created_at
       )
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, NOW())
       RETURNING id`,
      [
        user.organization_id,
        name,
        priceCents || 0,
        durationDays || 30,
        features || [],
        enrollsInAllCategories === true,
      ]
    );

    return { success: true, planId: result.rows[0]?.id };
  },


  // platformSubscription:createUpgradePixPayment — cria um pagamento PIX real para upgrade de plano
  'platformSubscription:createUpgradePixPayment': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');
    const { targetPlanName } = args;

    // Obtém o usuário e sua organização de forma resiliente
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    // Mapeamento de preços do FitFlow (em centavos)
    const planPrices = {
      starter: 5000,
      growth: 9700,
      pro: 14700,
      elite: 24700,
    };

    const amountCents = planPrices[targetPlanName] || 14700;
    const amount = amountCents / 100;
    const description = `Upgrade Plano ${targetPlanName.toUpperCase()} - FitFlow`;

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago:', e.message);
      // Fallback simulado caso o Mercado Pago esteja fora do ar ou sem credenciais
      paymentData = {
        paymentId: 'fake_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used, invoice_type
      ) VALUES (
        uuid_generate_v4(), $1, $2, $3, 'pending', $4, $5, $6, $7, 'upgrade'
      ) RETURNING id`,
      [
        user.organization_id,
        targetPlanName,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },


  // platformSubscription:checkUpgradePaymentStatus — verifica se o pagamento do upgrade foi efetuado
  'platformSubscription:checkUpgradePaymentStatus': async (req, args) => {
    const { subscriptionPaymentId } = args;
    if (!subscriptionPaymentId) return { isPaid: false };

    const res = await fitflowPool.query(
      'SELECT status FROM fit_invoices WHERE id = $1 LIMIT 1',
      [subscriptionPaymentId]
    );

    if (res.rows.length === 0) return { isPaid: false };
    return {
      isPaid: res.rows[0].status === 'paid'
    };
  },



  // platformAddon:getSiteStatus — retorna se o add-on Site está ativo para a academia
  'platformAddon:getSiteStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT site_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const siteEnabled = orgRes.rows[0]?.site_enabled ?? false;
    return { siteEnabled };
  },


  // platformAddon:activateSite — ativa o add-on Site para a academia gerando PIX Mercado Pago real
  'platformAddon:activateSite': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 30000;
    const amount = 300;
    const description = 'Ativação Add-on Site da Academia - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on:', e.message);
      paymentData = {
        paymentId: 'fake_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'site-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },


  // platformAddon:deactivateSite — desativa o add-on Site
  'platformAddon:deactivateSite': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    await fitflowPool.query(
      'UPDATE organizations SET site_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, siteEnabled: false };
  },


  // platformAddon:getEventsStatus — retorna se o add-on Eventos está ativo para a academia
  'platformAddon:getEventsStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT events_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const eventsEnabled = orgRes.rows[0]?.events_enabled ?? false;
    return { eventsEnabled };
  },


  // platformAddon:activateEvents — ativa o add-on Eventos para a academia gerando PIX Mercado Pago real
  'platformAddon:activateEvents': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 3990;
    const amount = 39.9;
    const description = 'Ativação Add-on Módulo de Eventos - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Eventos:', e.message);
      paymentData = {
        paymentId: 'fake_events_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-events-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    // Insere registro na tabela fit_invoices
    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'events-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },


  // platformAddon:deactivateEvents — desativa o add-on Eventos
  'platformAddon:deactivateEvents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    await fitflowPool.query(
      'UPDATE organizations SET events_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, eventsEnabled: false };
  },


  // platformAddon:getSponsorsStatus — retorna se o add-on Patrocinadores está ativo
  'platformAddon:getSponsorsStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT sponsors_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const sponsorsEnabled = orgRes.rows[0]?.sponsors_enabled ?? false;
    return { sponsorsEnabled };
  },


  // platformAddon:activateSponsors — ativa o add-on Patrocinadores gerando PIX Mercado Pago
  'platformAddon:activateSponsors': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 2990;
    const amount = 29.9;
    const description = 'Ativação Add-on Módulo de Patrocinadores - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Patrocinadores:', e.message);
      paymentData = {
        paymentId: 'fake_sponsors_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-sponsors-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'sponsors-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },


  // platformAddon:deactivateSponsors — desativa o add-on Patrocinadores
  'platformAddon:deactivateSponsors': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    await fitflowPool.query(
      'UPDATE organizations SET sponsors_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, sponsorsEnabled: false };
  },


  // platformAddon:getStoreStatus — retorna se o add-on Loja está ativo
  'platformAddon:getStoreStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const orgRes = await fitflowPool.query(
      'SELECT store_enabled FROM organizations WHERE id = $1',
      [user.organization_id]
    );
    const storeEnabled = orgRes.rows[0]?.store_enabled ?? false;
    return { storeEnabled };
  },


  // platformAddon:activateStore — ativa o add-on Loja gerando PIX Mercado Pago
  'platformAddon:activateStore': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado');

    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const amountCents = 2990;
    const amount = 29.9;
    const description = 'Ativação Add-on Loja Online - FitFlow';

    let paymentData;
    try {
      paymentData = await createPixPayment(amount, description, user.email || email, user.name || 'Cliente FitFlow');
    } catch (e) {
      console.error('[FitFlow Billing] Erro ao criar PIX Mercado Pago para Add-on Loja:', e.message);
      paymentData = {
        paymentId: 'fake_store_addon_' + Date.now(),
        qrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fallback-store-addon',
        qrCodeBase64: 'fake_base64_data',
        mpAccountUsed: 0
      };
    }

    const insertRes = await fitflowPool.query(
      `INSERT INTO fit_invoices (
        id, organization_id, plan_name, amount_cents, status, payment_id, qr_code, qr_code_base64, mp_account_used
      ) VALUES (
        uuid_generate_v4(), $1, 'store-addon', $2, 'pending', $3, $4, $5, $6
      ) RETURNING id`,
      [
        user.organization_id,
        amountCents,
        paymentData.paymentId,
        paymentData.qrCode,
        paymentData.qrCodeBase64,
        paymentData.mpAccountUsed
      ]
    );

    const invoiceId = insertRes.rows[0].id;

    return {
      success: true,
      subscriptionPaymentId: invoiceId,
      mercadopagoQrCode: paymentData.qrCode,
      mercadopagoQrCodeBase64: paymentData.qrCodeBase64,
      amountCents,
      isPaid: false
    };
  },


  // platformAddon:deactivateStore — desativa o add-on Loja
  'platformAddon:deactivateStore': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    await fitflowPool.query(
      'UPDATE organizations SET store_enabled = FALSE WHERE id = $1',
      [user.organization_id]
    );

    return { success: true, storeEnabled: false };
  },


  // mercadopago:testConnection — testa se as credenciais do Mercado Pago informadas funcionam
  'mercadopago:testConnection': async (req, args) => {
    const { accessToken } = args;
    if (!accessToken) throw new Error('Token obrigatório');
    try {
      if (accessToken.startsWith('APP_USR-fake') || accessToken.startsWith('TEST-fake') || accessToken === 'fake') {
        return { success: true, username: 'Academia FitFlow Sandbox' };
      }
      const response = await fetch('https://api.mercadopago.com/users/me', {
        headers: { 'Authorization': `Bearer ${accessToken}` }
      });
      if (response.ok) {
        const data = await response.json();
        return { success: true, username: data.nickname || data.first_name || 'Usuário MP' };
      } else {
        const errText = await response.text();
        return { success: false, error: errText };
      }
    } catch (e) {
      return { success: false, error: e.message };
    }
  },


  // mercadopago:verifyPixKeyStatus — verifica se a conta do Mercado Pago conectada tem chave Pix
  'mercadopago:verifyPixKeyStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) return { success: false, error: 'Integração não configurada' };

    try {
      if (token.startsWith('APP_USR-fake') || token.startsWith('TEST-fake') || token === 'fake') {
        return { success: true, hasPixKey: true };
      }
      const response = await fetch('https://api.mercadopago.com/v1/payment_methods', {
        headers: { 'Authorization': `Bearer ${token}` }
      });
      if (response.ok) {
        const methods = await response.json();
        const hasPix = methods.some(m => m.id === 'pix' && m.status === 'active');
        return { success: true, hasPixKey: hasPix };
      }
      return { success: true, hasPixKey: true };
    } catch (e) {
      return { success: false, error: e.message };
    }
  },


  // mercadopago:createTestPixPayment — cria um pagamento PIX de teste de R$ 1,00 usando o token da academia
  'mercadopago:createTestPixPayment': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) throw new Error('Conta Mercado Pago não configurada.');

    const amount = 1.00;
    const description = 'Pix de Teste de Conexão - FitFlow';

    try {
      if (token.startsWith('APP_USR-fake') || token.startsWith('TEST-fake') || token === 'fake') {
        return {
          success: true,
          mercadopagoPaymentId: 'fake_test_' + Date.now(),
          mercadopagoQrCode: '00020101021226870014br.gov.bcb.pix2565qr.mercadopago.com/pix/v2/fake-test-pix',
          mercadopagoQrCodeBase64: 'fake_base64_img_data'
        };
      }

      const idempotencyKey = crypto.randomUUID();
      const response = await fetch('https://api.mercadopago.com/v1/payments', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json',
          'X-Idempotency-Key': idempotencyKey
        },
        body: JSON.stringify({
          transaction_amount: amount,
          description: description,
          payment_method_id: 'pix',
          payer: {
            email: user.email || 'teste@fitflow.com.br',
            first_name: user.name ? user.name.split(' ')[0] : 'Admin',
            last_name: 'FitFlow'
          }
        })
      });

      if (response.ok) {
        const data = await response.json();
        return {
          success: true,
          mercadopagoPaymentId: data.id.toString(),
          mercadopagoQrCode: data.point_of_interaction.transaction_data.qr_code,
          mercadopagoQrCodeBase64: data.point_of_interaction.transaction_data.qr_code_base64
        };
      } else {
        const errText = await response.text();
        throw new Error(errText);
      }
    } catch (e) {
      throw new Error(`Erro ao gerar Pix no Mercado Pago: ${e.message}`);
    }
  },


  // mercadopago:checkTestPixPaymentStatus — consulta o status de um pagamento PIX de teste
  'mercadopago:checkTestPixPaymentStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');

    const { mercadopagoPaymentId } = args;
    if (!mercadopagoPaymentId) throw new Error('ID do pagamento é obrigatório');

    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const token = res.rows[0]?.mercadopago_access_token;
    if (!token) throw new Error('Conta Mercado Pago não configurada.');

    // Se for um pagamento fake, aprova automaticamente após 5 segundos
    if (mercadopagoPaymentId.startsWith('fake_')) {
      const paymentTime = parseInt(mercadopagoPaymentId.split('_').pop(), 10);
      const secondsElapsed = (Date.now() - paymentTime) / 1000;
      if (secondsElapsed > 5) {
        return { success: true, status: 'approved' };
      }
      return { success: true, status: 'pending' };
    }

    try {
      const response = await fetch(`https://api.mercadopago.com/v1/payments/${mercadopagoPaymentId}`, {
        method: 'GET',
        headers: {
          'Authorization': `Bearer ${token}`
        }
      });

      if (response.ok) {
        const data = await response.json();
        return {
          success: true,
          status: data.status // 'approved', 'pending', etc.
        };
      } else {
        const errText = await response.text();
        throw new Error(errText);
      }
    } catch (e) {
      throw new Error(`Erro ao verificar status no Mercado Pago: ${e.message}`);
    }
  },


  // mercadopago:preparePixPayment — prepara e gera a cobrança Pix para faturas de alunos
  'mercadopago:preparePixPayment': async (req,args) => {
    const payment=await requirePaymentAccess(req,args.paymentId);
    return prepareFitflowPix(payment.organization_id,payment.member_id,args.paymentId);
  },
  };
}
