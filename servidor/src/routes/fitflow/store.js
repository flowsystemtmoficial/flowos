// Handlers FitFlow — store (5 queries, 5 mutations).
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

export const storeQueries = {


  // discountCoupons:listByCT — cupons da academia
  'discountCoupons:listByCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM discount_coupons WHERE organization_id = $1 AND active = true ORDER BY code ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },






  // store:listAdminProducts — produtos da loja (ativos e inativos)
  'store:listAdminProducts': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM store_products WHERE organization_id = $1 ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },


  // store:listAdminOrders — pedidos da loja
  'store:listAdminOrders': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT o.*, m.name as member_name, m.email as member_email, m.phone as member_phone, m.photo_url as member_photo_url
       FROM store_orders o
       LEFT JOIN members m ON m.id = o.member_id
       WHERE o.organization_id = $1
       ORDER BY o.created_at DESC`,
      [user.organization_id]
    );
    return result.rows.map((r) => {
      const order = toConvex(r);
      order.guestName = r.member_name || 'Cliente';
      order.guestEmail = r.member_email || null;
      order.guestPhone = r.member_phone || null;
      order.avatarUrl = r.member_photo_url || null;
      order.student = r.member_id
        ? {
            _id: r.member_id,
            name: r.member_name,
            email: r.member_email,
            phone: r.member_phone,
            avatarUrl: r.member_photo_url,
          }
        : null;
      return order;
    });
  },


  // store:listPublicProducts — catálogo ativo da loja (aluno / público autenticado)
  'store:listPublicProducts': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return [];

    const orgRes = await fitflowPool.query(
      'SELECT id, store_enabled FROM organizations WHERE id = $1 LIMIT 1',
      [ctId]
    );
    if (!orgRes.rows.length || !orgRes.rows[0].store_enabled) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM store_products
       WHERE organization_id = $1 AND active = true
       ORDER BY name ASC`,
      [ctId]
    );
    return result.rows.map(r => toConvex(r));
  },


  // store:getAdminOrder — detalhe do pedido com itens e pagamento
  'store:getAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT * FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');

    return mapStoreOrderForAdmin(orderRes.rows[0]);
  },
};

export const storeMutations = {


  // store:upsertProduct — cria ou atualiza produto da loja
  'store:upsertProduct': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertStaffModule(user, 'store', 'Você não tem permissão para gerenciar a loja.');

    const {
      id,
      name,
      description,
      priceCents,
      stockQty,
      imageUrl,
      imageStorageId,
      active,
    } = args;

    if (!name || !String(name).trim()) throw new Error('Nome do produto é obrigatório.');
    const price = Number(priceCents);
    if (!Number.isFinite(price) || price < 0) throw new Error('Preço inválido.');

    let resolvedImageUrl = imageUrl !== undefined ? imageUrl : undefined;
    if (imageStorageId !== undefined) {
      resolvedImageUrl = imageStorageId ? buildUploadUrl(req, imageStorageId) : null;
    }

    const stock = stockQty === undefined || stockQty === null || stockQty === ''
      ? null
      : parseInt(stockQty, 10);
    if (stock !== null && (!Number.isFinite(stock) || stock < 0)) {
      throw new Error('Estoque inválido.');
    }

    if (id) {
      const existing = await fitflowPool.query(
        'SELECT id FROM store_products WHERE id = $1 AND organization_id = $2 LIMIT 1',
        [id, user.organization_id]
      );
      if (!existing.rows.length) throw new Error('Produto não encontrado.');

      const fields = [
        'name = $1',
        'description = $2',
        'price_cents = $3',
        'stock_qty = $4',
        'active = $5',
      ];
      const values = [
        String(name).trim(),
        description || null,
        Math.round(price),
        stock,
        active !== false,
      ];
      let idx = 6;
      if (resolvedImageUrl !== undefined) {
        fields.push(`image_url = $${idx++}`);
        values.push(resolvedImageUrl);
      }
      values.push(id, user.organization_id);
      await fitflowPool.query(
        `UPDATE store_products SET ${fields.join(', ')}
         WHERE id = $${idx++} AND organization_id = $${idx}`,
        values
      );
      return { success: true, id };
    }

    const insert = await fitflowPool.query(
      `INSERT INTO store_products
       (id, organization_id, name, description, price_cents, image_url, stock_qty, active, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW())
       RETURNING id`,
      [
        user.organization_id,
        String(name).trim(),
        description || null,
        Math.round(price),
        resolvedImageUrl || null,
        stock,
        active !== false,
      ]
    );
    return { success: true, id: insert.rows[0].id };
  },


  // store:createOrder — pedido do aluno (gera payment type=store)
  'store:createOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const orgId = args.ctId || user.organization_id;
    if (String(orgId) !== String(user.organization_id)) {
      throw new Error('CT inválido para este aluno.');
    }

    let buyerId = args.buyerStudentId;
    if (!buyerId) {
      const memberRes = await fitflowPool.query(
        'SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [user.email, orgId]
      );
      if (!memberRes.rows.length) throw new Error('Aluno não encontrado.');
      buyerId = memberRes.rows[0].id;
    } else {
      const own = await fitflowPool.query(
        'SELECT id FROM members WHERE id = $1 AND organization_id = $2 AND LOWER(email) = LOWER($3) LIMIT 1',
        [buyerId, orgId, user.email]
      );
      if (!own.rows.length && !isFlowosGlobalAdminFromReq(req)) {
        const role = String(user.role || '').toLowerCase();
        if (role === 'student' || role === 'member' || role === 'aluno') {
          throw new Error('Você só pode comprar para a própria conta.');
        }
      }
    }

    const result = await createStoreOrderWithPayment({
      organizationId: orgId,
      memberId: buyerId,
      items: args.items || [],
      notesPrefix: 'Pedido Loja (aluno)',
    });

    return {
      success: true,
      orderId: result.orderId,
      paymentId: result.paymentId,
      totalAmountCents: result.totalAmountCents,
    };
  },


  // store:createAdminStoreOrder — venda assistida na recepção
  'store:createAdminStoreOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { buyerStudentId, items } = args;
    if (!buyerStudentId) throw new Error('Selecione o aluno comprador.');

    const result = await createStoreOrderWithPayment({
      organizationId: user.organization_id,
      memberId: buyerStudentId,
      items: items || [],
      notesPrefix: 'Pedido Loja (assistido)',
    });

    return {
      success: true,
      orderId: result.orderId,
      paymentId: result.paymentId,
      totalAmountCents: result.totalAmountCents,
    };
  },


  // store:cancelAdminOrder — cancela e devolve estoque se pendente
  'store:cancelAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT * FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');
    const order = orderRes.rows[0];
    if (order.status === 'cancelled') return { success: true };
    if (order.status === 'paid') {
      throw new Error('Não é possível cancelar um pedido já pago.');
    }

    const client = await fitflowPool.connect();
    try {
      await client.query('BEGIN');

      if (order.status === 'pending_payment') {
        const itemsRes = await client.query(
          'SELECT product_id, qty FROM store_order_items WHERE order_id = $1',
          [orderId]
        );
        for (const item of itemsRes.rows) {
          await client.query(
            `UPDATE store_products
             SET stock_qty = CASE WHEN stock_qty IS NULL THEN NULL ELSE stock_qty + $1 END
             WHERE id = $2 AND organization_id = $3`,
            [item.qty, item.product_id, user.organization_id]
          );
        }
      }

      await client.query(
        `UPDATE store_orders SET status = 'cancelled' WHERE id = $1`,
        [orderId]
      );

      if (order.payment_id) {
        await client.query(
          `UPDATE payments
           SET status = 'cancelled', updated_at = NOW()
           WHERE id = $1 AND status = 'pending'`,
          [order.payment_id]
        );
      }

      await client.query('COMMIT');
      return { success: true };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  },


  // store:deleteAdminOrder — remove pedido cancelado
  'store:deleteAdminOrder': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');
    assertMemberWriteAccess(user);

    const { orderId } = args;
    if (!orderId) throw new Error('ID do pedido é obrigatório.');

    const orderRes = await fitflowPool.query(
      'SELECT id, status, payment_id FROM store_orders WHERE id = $1 AND organization_id = $2 LIMIT 1',
      [orderId, user.organization_id]
    );
    if (!orderRes.rows.length) throw new Error('Pedido não encontrado.');
    if (orderRes.rows[0].status !== 'cancelled') {
      throw new Error('Só é possível excluir pedidos cancelados.');
    }

    await fitflowPool.query(
      'DELETE FROM store_orders WHERE id = $1 AND organization_id = $2',
      [orderId, user.organization_id]
    );
    return { success: true };
  },
};
