import { offlineAgeMs, offlineOperator } from '../grill/offline_context.js';
import { MUTATION_ID_RE } from '../grill/mutation_once.js';
import { grillPool } from '../db_grill.js';
import { pool } from '../db.js';
import { canGiveDiscount, isGrillOrgAdmin, parseStoredPermissions } from '../grill/employee_access.js';
import { unauthorizedError } from '../grill/auth_error.js';
import { assertCashier } from '../grill/cashier_rules.js';
import { toConvex, getGrillUserFromRequest } from './convex_emu_core.js';
import {
  ensureGrillPdvSchema,
  ensureDefaultPaymentMethods,
  getOrgSettings,
  getOpenCaixa,
  listOpenCaixas,
  requireOpenCaixa,
  collectTableItems,
  recordSaleAndCaixa,
  deductSaleItemStock,
  returnSaleStock,
  listTablePaymentRows,
  ensureLedgerColumns,
} from './grill_pdv_schema.js';
import { assertTransferAllowed } from '../grill/caixa_transfer.js';
import { cashPortion, isCashPayment } from '../grill/drawer.js';
import { operatorName } from '../grill/operator_name.js';
import { deleteClosedCaixa } from '../grill/caixa_delete.js';
import {
  approvedDiscount,
  assertExpectedPaid,
  assertPaymentFitsBalance,
  computeTableBalance,
  normalizeTablePayment,
  settleTableClose,
} from '../grill/table_payment_rules.js';
import {
  buildDeliverySearch,
  canTransitionDeliveryStatus,
  normalizeDeliveryCreate,
  normalizeDeliveryScope,
  normalizeDeliveryStatus,
  normalizeDeliveryType,
  resolveDeliveryPayment,
  buildCustomerHistoryFilter,
  DEFAULT_SALES_CHANNELS,
  normalizeSalesChannelName,
  normalizeDriverName,
  saleModalityFor,
  statusesForScope,
  assertDeliveryAllowed,
  normalizeTableNumbers,
} from '../grill/delivery_rules.js';
import { legacyAddressList, normalizeCustomerInput } from '../grill/customer_rules.js';
import { applyOptionPriceChanges, canBulkEditPrices, normalizeBulkPrices } from '../grill/price_adjust.js';
import { buildItemProjection, parseOptionGroups } from '../grill/menu_options.js';
import { normalizeDeliveryArea } from '../grill/delivery_areas.js';
import { isStoreAdminRole } from '../grill/store_admin.js';
import { parseServiceFeePercent, readServiceFeePercent } from '../grill/service_fee.js';
import { normalizeStoreProfile } from '../grill/store_profile.js';
import { normalizeFiscalProfile } from '../grill/fiscal_profile.js';
import {
  effectiveCommission, matchesStatusFilter, neighborhoodOf, normalizeDay, normalizeMoney, normalizeRange,
  roundMoney, summarizeDriver,
} from '../grill/driver_settlement.js';
import { summarizeWaiter, waiterOfSale } from '../grill/waiter_settlement.js';
import { DEFAULT_FINANCE_CATEGORIES, normalizeFinanceCategory, normalizeCategoryColor } from '../grill/finance_categories.js';
import { normalizeSupplier } from '../grill/suppliers.js';
import { normalizeBankAccount, DEFAULT_BANK_ACCOUNT } from '../grill/bank_accounts.js';
import { matchesPayableFilter, normalizePayable, normalizePaymentDay, payableStatus, remaining, validatePayment } from '../grill/payables.js';
import { brazilToday } from '../grill/coupon_rules.js';
import { grillCatalogMutations, grillCatalogQueries } from './grill_pdv_catalogs.js';

/**
 * Autor do desconto da mesa: quem já o autorizou num parcial, ou o usuário logado se tiver permissão.
 * Nunca vem do app. O motivo é exigido pelo PDV desktop (o app Flutter ainda não envia).
 */
async function resolveDiscount(grillUser, partials, args) {
  if (!(Number(args.discount) > 0)) return { by: null, reason: null };
  const approved = approvedDiscount(partials, args.discount);
  if (approved) return approved;

  let permissions = null;
  if (!isGrillOrgAdmin(grillUser.role)) {
    const { rows } = await pool.query(
      'SELECT grill_permissions FROM auth_users WHERE LOWER(email) = LOWER($1) LIMIT 1',
      [grillUser.email]
    );
    permissions = parseStoredPermissions(rows[0]?.grill_permissions);
  }
  if (!canGiveDiscount(grillUser.role, permissions)) {
    const err = new Error('Você não tem permissão para dar desconto.');
    err.statusCode = 403;
    throw err;
  }
  return { by: grillUser.email, reason: String(args.discountReason || '').trim().slice(0, 200) || null };
}

/** Relatório: administrador sempre; os demais só com o módulo marcado nas permissões do usuário. */
async function requireReportAccess(grillUser, moduleKey) {
  if (isStoreAdminRole(grillUser?.role)) return;
  const { rows } = await pool.query(
    'SELECT grill_permissions FROM auth_users WHERE LOWER(email) = LOWER($1) LIMIT 1',
    [grillUser.email]
  );
  if (parseStoredPermissions(rows[0]?.grill_permissions)?.includes(moduleKey)) return;
  const err = new Error('Você não tem permissão para ver este relatório.');
  err.statusCode = 403;
  throw err;
}

/** Valida categoria (do tipo certo) e conta bancária (da loja) de um lançamento. */
async function assertLedgerRefs(orgSlug, e) {
  if (e.category) {
    const cat = await grillPool.query(
      `SELECT 1 FROM grill_finance_categories
       WHERE organization_slug = $1 AND lower(name) = lower($2) AND type = $3 AND active = true`,
      [orgSlug, e.category, categoryTypeFor(e.type)]
    );
    if (cat.rowCount === 0) throw new Error('Categoria não encontrada para este tipo de lançamento');
  }
  if (e.bankAccountId) await assertBankAccount(orgSlug, e.bankAccountId);
}

async function assertBankAccount(orgSlug, bankAccountId) {
  const acc = await grillPool.query(
    'SELECT 1 FROM grill_bank_accounts WHERE id::text = $1 AND organization_slug = $2 AND active = true',
    [bankAccountId, orgSlug]
  );
  if (acc.rowCount === 0) throw new Error('Conta bancária não encontrada');
}
import {
  categoryTypeFor, ledgerTotals, normalizeLedgerEntry, normalizeLedgerFilter, normalizeLedgerPayment, normalizeLedgerTransfer,
  withRunningBalance, LEDGER_PAID_SQL, LEDGER_NOT_TRANSFER_SQL,
} from '../grill/ledger.js';
import { normalizeOrder, normalizePaymentMethod, summarizePayments } from '../grill/payment_methods.js';
import { assertValidParent, normalizeIngredient, normalizeIngredientGroup, stockDelta, stockLevel } from '../grill/ingredients.js';
import { movementCounts, normalizeMovementFilter } from '../grill/stock_movements.js';
import { estimatedStock, marginOf, normalizeRecipe, recipeCost } from '../grill/recipes.js';
import { normalizeEntry, weightedCost } from '../grill/stock_entries.js';
import { assertTransition, entryFromOrder, normalizePurchaseOrder } from '../grill/purchase_orders.js';
import { entryTotal } from '../grill/stock_entries.js';
import { couponSalesStatusSql, groupDeliveryByArea, mergeCouponUsage } from '../grill/report_rules.js';
import {
  cancelledOrderSale, cancelledTableSales, matchesShift, normalizeOrigins, normalizeTurn, originOf,
  shiftOfSale, summarizeSalesPeriod, turnOfHour,
} from '../grill/sales_period.js';
import { DEFAULT_SHIFTS } from '../grill/store_catalogs.js';
import { businessDateSql, normalizeBusinessDate } from '../grill/business_day.js';
import { buildCashFlow, normalizeAccount, normalizeYear } from '../grill/cash_flow.js';
import { buildDre, monthsFrom, normalizeMonthsCount, normalizeStartMonth } from '../grill/dre.js';
import { monthDays, summarizeMonth } from '../grill/monthly_result.js';
import { normalizeChosenOptions } from '../grill/menu_options.js';
import { summarizeSoldItems } from '../grill/sold_items.js';
import { allowedStores, groupByChannel, resolveStoreFilter, summarizeUnits } from '../grill/franchise_rules.js';
import { randomUUID } from 'node:crypto';
import { applyCouponToOrder, couponDiscount, normalizeCoupon, normalizeCouponCode } from '../grill/coupon_rules.js';

const COUPON_COLUMNS = `id, code, type, value, min_order, max_uses, used_count, active,
  to_char(valid_from, 'YYYY-MM-DD') AS valid_from, to_char(valid_until, 'YYYY-MM-DD') AS valid_until`;

// Franquia: lojas que o administrador logado pode consultar. Sem unidades ativas, a loja não é franqueadora.
async function franchiseContext(req) {
  const grillUser = await getGrillUserFromRequest(req);
  const orgSlug = requireOrg(grillUser);
  requireStoreAdmin(grillUser);
  await ensureGrillPdvSchema();
  const unitsRes = await grillPool.query(
    'SELECT unit_org_slug FROM grill_franchise_units WHERE franchisor_org_slug = $1 AND active = true',
    [orgSlug]
  );
  if (unitsRes.rowCount === 0) return { orgSlug, isFranchisor: false, stores: [] };
  const slugs = [orgSlug, ...unitsRes.rows.map((r) => r.unit_org_slug)];
  const names = await grillPool.query('SELECT slug, name FROM organizations WHERE slug = ANY($1)', [slugs]);
  const nameOf = new Map(names.rows.map((r) => [r.slug, r.name]));
  const stores = allowedStores(
    orgSlug,
    nameOf.get(orgSlug) ? `${nameOf.get(orgSlug)} (matriz)` : 'Matriz',
    unitsRes.rows.map((r) => ({ slug: r.unit_org_slug, name: nameOf.get(r.unit_org_slug) }))
  );
  return { orgSlug, isFranchisor: true, stores };
}

function requireFranchisor(ctx) {
  if (!ctx.isFranchisor) throw new Error('Esta loja não é uma franquia');
}

async function findCoupon(orgSlug, rawCode) {
  const code = normalizeCouponCode(rawCode);
  const { rows } = await grillPool.query(
    `SELECT ${COUPON_COLUMNS} FROM grill_coupons WHERE organization_slug = $1 AND code = $2`,
    [orgSlug, code]
  );
  return rows[0] ?? null;
}

function requireStoreAdmin(grillUser) {
  if (!isStoreAdminRole(grillUser?.role)) throw new Error('Sem permissão para alterar o cadastro da loja.');
}

function requireOrg(grillUser) {
  if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado ou organização não associada.');
  return grillUser.orgSlug;
}

/** Grupos de ingrediente da organização como [{ id, parentId }] (valida pai e ciclos). */
async function loadIngredientGroupTree(orgSlug) {
  const { rows } = await grillPool.query(
    'SELECT id::text AS id, parent_id::text AS "parentId" FROM grill_ingredient_groups WHERE organization_slug = $1', [orgSlug]);
  return rows;
}


const DELIVERED_DAY_SQL = "(o.updated_at - interval '3 hours')::date";

async function loadDriverSettlementData(orgSlug, { from, to, driver = null }) {
  const nameFilter = driver ? 'AND lower(o.driver_name) = lower($4)' : "AND COALESCE(o.driver_name, '') <> ''";
  const orderParams = driver ? [orgSlug, from, to, driver] : [orgSlug, from, to];
  const [drivers, orders, dailies] = await Promise.all([
    grillPool.query(
      `SELECT id, name, daily_rate, default_commission FROM grill_delivery_drivers
       WHERE organization_slug = $1 AND active = true`,
      [orgSlug]
    ),
    grillPool.query(
      `SELECT o.id, o.order_number, o.driver_name, o.address, o.driver_commission, o.driver_settlement_id,
              to_char(${DELIVERED_DAY_SQL}, 'YYYY-MM-DD') AS day
       FROM grill_delivery_orders o
       WHERE o.organization_slug = $1 AND o.status = 'entregue'
         AND ${DELIVERED_DAY_SQL} BETWEEN $2::date AND $3::date ${nameFilter}
       ORDER BY o.updated_at`,
      orderParams
    ),
    grillPool.query(
      `SELECT id, driver_name, amount, settlement_id, to_char(day, 'YYYY-MM-DD') AS day
       FROM grill_driver_dailies
       WHERE organization_slug = $1 AND day BETWEEN $2::date AND $3::date
         ${driver ? 'AND lower(driver_name) = lower($4)' : ''}
       ORDER BY day`,
      orderParams
    ),
  ]);
  return { drivers: drivers.rows, orders: orders.rows, dailies: dailies.rows };
}


const SALE_DAY_SQL = "(s.created_at - interval '3 hours')::date";
/** Tabela ainda não criada conta como sem dados. */
async function rowsOrEmpty(sql, params) {
  try {
    return (await grillPool.query(sql, params)).rows;
  } catch (e) {
    if (e?.code !== '42P01') throw e;
    return [];
  }
}

/** Quadro da DRE para os meses ('YYYY-MM') pedidos. */
async function loadDre(orgSlug, months) {
  const count = months.length;
  const from = `${months[0]}-01`;
  const until = `${monthsFrom(months[0], count + 1)[count]}-01`; // exclusivo
  const q = rowsOrEmpty;
  const money = (rows, map) => rows.map((r) => ({ ...map(r), amount: Number(r.amount) || 0 }));
  const params = [orgSlug, from, until];

  const sales = await q(
    `SELECT to_char(${SALE_DAY_SQL}, 'YYYY-MM') AS ym, SUM(s.total)::float AS amount
     FROM grill_sales s
     WHERE s.organization_slug = $1 AND s.status = 'closed' AND ${SALE_DAY_SQL} >= $2::date AND ${SALE_DAY_SQL} < $3::date
     GROUP BY 1`,
    params
  );
  const cmv = await q(
    `SELECT to_char(${SALE_DAY_SQL}, 'YYYY-MM') AS ym, COALESCE(g.name, 'Sem grupo') AS name,
            SUM(si.quantity * r.quantity * i.cost)::float AS amount
     FROM grill_sale_items si
     JOIN grill_sales s ON s.id = si.sale_id
     JOIN grill_recipes r ON r.menu_item_id = si.menu_item_id
     JOIN grill_ingredients i ON i.id = r.ingredient_id
     LEFT JOIN grill_ingredient_groups g ON g.id = i.group_id
     WHERE s.organization_slug = $1 AND s.status = 'closed' AND ${SALE_DAY_SQL} >= $2::date AND ${SALE_DAY_SQL} < $3::date
     GROUP BY 1, 2`,
    params
  );
  await ensureLedgerColumns();
  const ledger = await q(
    `SELECT to_char((date - interval '3 hours')::date, 'YYYY-MM') AS ym, type, category, SUM(amount)::float AS amount
     FROM grill_transactions
     WHERE organization_slug = $1 AND (date - interval '3 hours')::date >= $2::date AND (date - interval '3 hours')::date < $3::date
       AND ${LEDGER_PAID_SQL} AND ${LEDGER_NOT_TRANSFER_SQL}
     GROUP BY 1, 2, 3`,
    params
  );
  const payables = await q(
    `SELECT to_char(due_date, 'YYYY-MM') AS ym, COALESCE(category, '') AS category,
            COALESCE(NULLIF(supplier_name, ''), NULLIF(category, ''), 'Contas a pagar') AS name, SUM(amount)::float AS amount
     FROM grill_accounts_payable
     WHERE organization_slug = $1 AND due_date >= $2::date AND due_date < $3::date
     GROUP BY 1, 2, 3`,
    params
  );
  const settlements = [
    ...(await q(
      `SELECT to_char((created_at - interval '3 hours')::date, 'YYYY-MM') AS ym, 'Entregadores' AS name, SUM(total)::float AS amount
       FROM grill_driver_settlements
       WHERE organization_slug = $1 AND (created_at - interval '3 hours')::date >= $2::date AND (created_at - interval '3 hours')::date < $3::date
       GROUP BY 1`,
      params
    )),
    ...(await q(
      `SELECT to_char((created_at - interval '3 hours')::date, 'YYYY-MM') AS ym, 'Garçons' AS name, SUM(total)::float AS amount
       FROM grill_waiter_settlements
       WHERE organization_slug = $1 AND (created_at - interval '3 hours')::date >= $2::date AND (created_at - interval '3 hours')::date < $3::date
       GROUP BY 1`,
      params
    )),
  ];
  const categories = await q(
    'SELECT name, dre_group FROM grill_finance_categories WHERE organization_slug = $1 AND dre_group IS NOT NULL',
    [orgSlug]
  );
  const groups = {};
  for (const c of categories) groups[String(c.name).trim().toLowerCase()] = c.dre_group;

  return buildDre({
    months,
    sales: money(sales, (r) => ({ ym: r.ym })),
    cmv: money(cmv, (r) => ({ ym: r.ym, name: r.name })),
    ledger: money(ledger, (r) => ({ ym: r.ym, type: r.type, category: r.category })),
    payables: money(payables, (r) => ({ ym: r.ym, category: r.category, name: r.name })),
    settlements: money(settlements, (r) => ({ ym: r.ym, name: r.name })),
    groups,
  });
}

const WAITER_SQL = "COALESCE(NULLIF(btrim(s.waiter_name), ''), substring(s.notes from '^Garçom:\\s*(.+)$'))";

async function loadWaiterSales(db, orgSlug, { from, to, waiter = null }) {
  const { rows } = await db.query(
    `SELECT s.id, s.table_number, s.total, s.service_fee, s.waiter_name, s.notes, s.waiter_settlement_id,
            to_char(${SALE_DAY_SQL}, 'YYYY-MM-DD') AS day
     FROM grill_sales s
     WHERE s.organization_slug = $1 AND s.modality = 'mesa' AND s.status = 'closed'
       AND COALESCE(s.service_fee, 0) > 0
       AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
       ${waiter ? `AND lower(${WAITER_SQL}) = lower($4)` : ''}
     ORDER BY s.created_at`,
    waiter ? [orgSlug, from, to, waiter] : [orgSlug, from, to]
  );
  return rows;
}

const PAYABLE_COLUMNS = `id, supplier_id, supplier_name, description, category, amount, amount_paid, notes,
  to_char(due_date, 'YYYY-MM-DD') AS due_date, paid_at,
  (SELECT to_char(MAX(x.paid_on), 'YYYY-MM-DD') FROM grill_payable_payments x
   WHERE x.payable_id = grill_accounts_payable.id AND x.reversed_at IS NULL) AS last_paid_on`;

/** Grava o total pago da conta; a data de quitação é a do último pagamento válido. */
async function setPayablePaid(client, payableId, paid) {
  await client.query(
    `UPDATE grill_accounts_payable SET amount_paid = $2,
       paid_at = CASE WHEN $2 >= amount THEN
         (SELECT MAX(x.paid_on) FROM grill_payable_payments x WHERE x.payable_id = $1 AND x.reversed_at IS NULL) + time '15:00'
       END
     WHERE id = $1`,
    [payableId, paid]
  );
}

async function resolvePayableSupplier(db, orgSlug, supplierId) {
  if (!supplierId) return { id: null, name: null };
  const { rows } = await db.query(
    'SELECT id, name FROM grill_suppliers WHERE organization_slug = $1 AND id::text = $2 AND active = true',
    [orgSlug, supplierId]
  );
  if (rows.length === 0) throw new Error('Fornecedor não encontrado');
  return { id: rows[0].id, name: rows[0].name };
}

async function assertIngredientSupplier(orgSlug, supplierId) {
  if (!supplierId) return;
  const r = await grillPool.query(
    'SELECT 1 FROM grill_suppliers WHERE id::text = $1 AND organization_slug = $2 AND active = true', [supplierId, orgSlug]);
  if (r.rowCount === 0) throw new Error('Fornecedor não encontrado');
}

async function assertIngredientGroup(orgSlug, groupId) {
  if (!groupId) return;
  const r = await grillPool.query(
    'SELECT 1 FROM grill_ingredient_groups WHERE id::text = $1 AND organization_slug = $2', [groupId, orgSlug]);
  if (r.rowCount === 0) throw new Error('Grupo de ingrediente não encontrado');
}

// Grava a nota e aplica no estoque dentro da transação do chamador (nota de entrada e recebimento de ordem de compra).
async function applyStockEntry(client, orgSlug, email, e, supplier) {
  const head = await client.query(
    `INSERT INTO grill_stock_entries (organization_slug, number, supplier_id, supplier_name, issue_date, total, notes, created_by)
     VALUES ($1,$2,$3,$4,$5::date,$6,$7,$8) RETURNING id`,
    [orgSlug, e.number || null, supplier.id, supplier.name, e.issueDate, e.total, e.notes || null, email]);
  const entryId = head.rows[0].id;
  for (const it of e.items) {
    const cur = await client.query(
      'SELECT id, current_stock, cost FROM grill_ingredients WHERE id::text = $1 AND organization_slug = $2 AND active = true FOR UPDATE',
      [it.ingredientId, orgSlug]);
    if (cur.rowCount === 0) throw new Error('Há ingrediente inexistente ou removido na nota');
    const row = cur.rows[0];
    const newCost = it.unitCost > 0 ? weightedCost(row.current_stock, row.cost, it.quantity, it.unitCost) : Number(row.cost);
    await client.query('UPDATE grill_ingredients SET current_stock = current_stock + $2, cost = $3 WHERE id = $1', [row.id, it.quantity, newCost]);
    await client.query('INSERT INTO grill_stock_entry_items (entry_id, ingredient_id, quantity, unit_cost) VALUES ($1,$2,$3,$4)',
      [entryId, row.id, it.quantity, it.unitCost]);
    await client.query(
      `INSERT INTO grill_stock_movements (organization_slug, ingredient_id, movement_type, quantity, notes, created_by)
       VALUES ($1,$2,'entrada',$3,$4,$5)`,
      [orgSlug, row.id, it.quantity, `Nota de entrada${e.number ? ' ' + e.number : ''}`, email]);
  }
  return entryId;
}

async function changePurchaseOrderStatus(req, args, next) {
  const grillUser = await getGrillUserFromRequest(req);
  const orgSlug = requireOrg(grillUser);
  requireStoreAdmin(grillUser);
  await ensureGrillPdvSchema();
  const cur = await grillPool.query(
    'SELECT id, status FROM grill_purchase_orders WHERE id::text = $1 AND organization_slug = $2', [String(args?.id ?? ''), orgSlug]);
  if (cur.rowCount === 0) throw new Error('Ordem de compra não encontrada');
  assertTransition(cur.rows[0].status, next);
  const res = await grillPool.query(
    `UPDATE grill_purchase_orders SET status = $2, sent_at = CASE WHEN $2 = 'enviada' THEN NOW() ELSE sent_at END
     WHERE id = $1 AND status = $3`, [cur.rows[0].id, next, cur.rows[0].status]);
  if (res.rowCount === 0) throw new Error('A ordem mudou de status. Atualize a lista');
  return true;
}

// Mesa ocupada não sai do layout (remover ou renumerar): o papel na brasa guarda o número atual.
async function assertNoBusyTableRemoved(orgSlug, nextNumbers) {
  const saved = await grillPool.query(
    'SELECT table_numbers FROM grill_org_settings WHERE organization_slug = $1', [orgSlug]);
  const previous = normalizeTableNumbers(saved.rows[0]?.table_numbers);
  const busy = await grillPool.query(
    `SELECT t.table_number FROM grill_tables t
     WHERE t.organization_slug = $1
       AND (lower(btrim(t.status::text)) IN ('ocupada', 'aberta', 'fechando')
         OR lower(btrim(t.status::text)) LIKE 'agrupada%'
         OR EXISTS (SELECT 1 FROM grill_orders o
                    WHERE o.table_id = t.id AND o.status IN ('preparando', 'entregue')))
     ORDER BY t.table_number`,
    [orgSlug]
  );
  // Sem layout salvo, qualquer mesa ocupada precisa estar na lista nova.
  const blocked = busy.rows
    .map((r) => Number(r.table_number))
    .find((n) => !nextNumbers.includes(n) && (!previous || previous.includes(n)));
  if (blocked !== undefined) {
    throw new Error(`A mesa ${blocked} está ocupada. Feche a conta antes de remover ou alterar o número.`);
  }
}

export const grillPdvQueries = {
  ...grillCatalogQueries,
  // Frentes de caixa abertas da loja (visão geral, baixa de contas e transferência).
  'grill:caixa:listOpen': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const rows = await listOpenCaixas(orgSlug);
    const me = String(grillUser.email || '').toLowerCase();
    return rows.map((r) => ({ ...toConvex(r), isMine: String(r.opened_by || '').toLowerCase() === me }));
  },
  'grill:storeProfile:get': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const settings = await getOrgSettings(orgSlug);
    return settings?.store_profile && typeof settings.store_profile === 'object' ? settings.store_profile : {};
  },

  // Dados fiscais: só administrador (CNPJ/IE não devem aparecer para o salão).
  'grill:fiscalProfile:get': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const settings = await getOrgSettings(orgSlug);
    return settings?.fiscal_profile && typeof settings.fiscal_profile === 'object' ? settings.fiscal_profile : {};
  },

  // Acerto de entregadores (só administrador). Linha por entregador no período.
  'grill:driverSettlement:summary': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const filter = typeof args?.driver === 'string' && args.driver.trim() ? args.driver.trim().toLowerCase() : null;
    const data = await loadDriverSettlementData(orgSlug, { from, to });

    const byName = new Map();
    const ensure = (name, base = {}) => {
      const key = name.toLowerCase();
      if (!byName.has(key)) byName.set(key, { driver: { name, default_commission: 0, ...base }, orders: [], dailies: [] });
      return byName.get(key);
    };
    for (const d of data.drivers) ensure(d.name, d);
    for (const o of data.orders) ensure(o.driver_name).orders.push(o);
    for (const d of data.dailies) ensure(d.driver_name).dailies.push(d);

    const rows = [];
    for (const { driver, orders, dailies } of byName.values()) {
      if (filter && driver.name.toLowerCase() !== filter) continue;
      const row = summarizeDriver(driver, orders, dailies);
      if (matchesStatusFilter(row, args?.status)) rows.push(row);
    }
    rows.sort((a, b) => a.driver.localeCompare(b.driver, 'pt-BR'));
    return rows;
  },

  'grill:driverSettlement:details': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const name = typeof args?.driver === 'string' ? args.driver.trim() : '';
    if (!name) throw new Error('Informe o entregador');
    const data = await loadDriverSettlementData(orgSlug, { from, to, driver: name });
    const driver = data.drivers.find((d) => d.name.toLowerCase() === name.toLowerCase())
      ?? { name, daily_rate: 0, default_commission: 0 };
    return {
      driver: driver.name,
      driverId: driver.id ? String(driver.id) : null,
      dailyRate: Number(driver.daily_rate) || 0,
      defaultCommission: Number(driver.default_commission) || 0,
      dailies: data.dailies.map((d) => ({ day: d.day, amount: Number(d.amount), paid: !!d.settlement_id })),
      deliveries: data.orders.map((o) => ({
        id: String(o.id),
        number: o.order_number,
        day: o.day,
        neighborhood: neighborhoodOf(o.address),
        commission: effectiveCommission(o, driver),
        paid: !!o.driver_settlement_id,
      })),
    };
  },

  'grill:waiterSettlement:summary': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const filter = typeof args?.waiter === 'string' && args.waiter.trim() ? args.waiter.trim().toLowerCase() : null;
    const sales = await loadWaiterSales(grillPool, orgSlug, { from, to });

    const byName = new Map();
    for (const s of sales) {
      const name = waiterOfSale(s);
      if (!name) continue;
      const key = name.toLowerCase();
      if (!byName.has(key)) byName.set(key, { name, sales: [] });
      byName.get(key).sales.push(s);
    }
    const rows = [];
    for (const { name, sales: list } of byName.values()) {
      if (filter && name.toLowerCase() !== filter) continue;
      const row = summarizeWaiter(name, list);
      if (matchesStatusFilter(row, args?.status)) rows.push(row);
    }
    rows.sort((a, b) => a.waiter.localeCompare(b.waiter, 'pt-BR'));
    return rows;
  },

  'grill:waiterSettlement:details': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const name = typeof args?.waiter === 'string' ? args.waiter.trim() : '';
    if (!name) throw new Error('Informe o garçom');
    const sales = await loadWaiterSales(grillPool, orgSlug, { from, to, waiter: name });
    return {
      waiter: name,
      sales: sales.map((s) => ({
        id: String(s.id),
        table: s.table_number,
        day: s.day,
        total: Number(s.total) || 0,
        fee: roundMoney(s.service_fee ?? 0),
        paid: !!s.waiter_settlement_id,
      })),
    };
  },

  // Categorias financeiras. Na primeira consulta da loja cria as padrão (só se nunca houve nenhuma).
  'grill:financeCategories:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const any = await grillPool.query(
      'SELECT 1 FROM grill_finance_categories WHERE organization_slug = $1 LIMIT 1',
      [orgSlug]
    );
    if (any.rowCount === 0) {
      for (const c of DEFAULT_FINANCE_CATEGORIES) {
        await grillPool.query(
          `INSERT INTO grill_finance_categories (organization_slug, name, type, dre_group) VALUES ($1, $2, $3, $4)
           ON CONFLICT DO NOTHING`,
          [orgSlug, c.name, c.type, c.dreGroup ?? null]
        );
      }
    }
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_finance_categories WHERE organization_slug = $1 AND active = true
       ORDER BY type DESC, sort_order, lower(name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // Reordena categorias (ou subcategorias) na ordem recebida: ids[0] fica primeiro.
  'grill:financeCategories:reorder': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const ids = Array.isArray(args?.ids) ? args.ids.map((x) => String(x)) : [];
    if (ids.length === 0 || ids.length > 500) throw new Error('Lista de categorias inválida');
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      for (let i = 0; i < ids.length; i++) {
        await client.query(
          'UPDATE grill_finance_categories SET sort_order = $3 WHERE id::text = $1 AND organization_slug = $2',
          [ids[i], orgSlug, i]
        );
      }
      await client.query('COMMIT');
      return true;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  'grill:suppliers:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      'SELECT * FROM grill_suppliers WHERE organization_slug = $1 AND active = true ORDER BY lower(name)',
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:bankAccounts:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    // A conta padrão (Cofre) nasce junto com a primeira consulta da loja.
    const seeded = await grillPool.query('SELECT 1 FROM grill_bank_accounts WHERE organization_slug = $1 LIMIT 1', [orgSlug]);
    if (seeded.rowCount === 0) {
      await grillPool.query(
        `INSERT INTO grill_bank_accounts (organization_slug, name, icon, is_default) VALUES ($1,$2,$3,true)
         ON CONFLICT DO NOTHING`,
        [orgSlug, DEFAULT_BANK_ACCOUNT.name, DEFAULT_BANK_ACCOUNT.icon]
      );
    }
    const { rows } = await grillPool.query(
      'SELECT * FROM grill_bank_accounts WHERE organization_slug = $1 AND active = true ORDER BY is_default DESC, lower(name)',
      [orgSlug]
    );
    // Saldo calculado: receitas pagas − despesas pagas vinculadas à conta (sem coluna armazenada).
    const balances = new Map();
    try {
      await ensureLedgerColumns();
      const sums = await grillPool.query(
        `SELECT bank_account_id::text AS id,
                COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE -amount END), 0) AS balance
         FROM grill_transactions
         WHERE organization_slug = $1 AND bank_account_id IS NOT NULL AND paid_at IS NOT NULL
         GROUP BY bank_account_id`,
        [orgSlug]
      );
      for (const s of sums.rows) balances.set(s.id, Number(s.balance) || 0);
    } catch (e) {
      if (e?.code !== '42P01') throw e;
    }
    // Contas a pagar quitadas por esta conta bancária também saem do saldo.
    const paidOut = await grillPool.query(
      `SELECT bank_account_id::text AS id, SUM(amount) AS total FROM grill_payable_payments
       WHERE organization_slug = $1 AND bank_account_id IS NOT NULL AND reversed_at IS NULL
       GROUP BY bank_account_id`,
      [orgSlug]
    );
    for (const p of paidOut.rows) balances.set(p.id, roundMoney((balances.get(p.id) ?? 0) - Number(p.total)));
    return rows.map((r) => ({ ...toConvex(r), balance: balances.get(String(r.id)) ?? 0 }));
  },

  'grill:payables:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const today = brazilToday();
    const { rows } = await grillPool.query(
      `SELECT ${PAYABLE_COLUMNS} FROM grill_accounts_payable WHERE organization_slug = $1
       ORDER BY due_date, created_at LIMIT 1000`,
      [orgSlug]
    );
    return rows
      .filter((r) => matchesPayableFilter(r, args?.status, today))
      .map((r) => ({ ...toConvex(r), remaining: remaining(r), status: payableStatus(r, today) }));
  },

  // Histórico de pagamentos de uma conta, incluindo os estornados.
  'grill:payables:payments': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT x.id, x.amount::float AS amount, to_char(x.paid_on, 'YYYY-MM-DD') AS paid_on, x.method,
              x.payment_method, x.created_by, x.reversed_at, x.reversed_by,
              b.name AS bank_account_name, c.opened_by_name AS caixa_name
       FROM grill_payable_payments x
       LEFT JOIN grill_bank_accounts b ON b.id = x.bank_account_id AND b.organization_slug = x.organization_slug
       LEFT JOIN grill_caixas c ON c.id = x.caixa_id AND c.organization_slug = x.organization_slug
       WHERE x.organization_slug = $1 AND x.payable_id::text = $2
       ORDER BY x.paid_on, x.created_at`,
      [orgSlug, String(args?.id ?? '')]
    );
    return rows.map(toConvex);
  },

  // Lançamentos financeiros (receitas/despesas avulsas) por período, com totais. Só administrador.
  'grill:ledger:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const f = normalizeLedgerFilter(args);
    const issueSql = "(t.date - interval '3 hours')::date";
    const dateExpr = {
      issue: issueSql,
      due: `COALESCE(t.due_date, ${issueSql})`,
      paid: `(CASE WHEN ${LEDGER_PAID_SQL.replaceAll('due_date', 't.due_date').replaceAll('paid_at', 't.paid_at')} THEN COALESCE(t.paid_at, t.date) END - interval '3 hours')::date`,
    }[f.dateBasis];
    let rows;
    try {
      await ensureLedgerColumns();
      const res = await grillPool.query(
        `SELECT t.id, t.type, t.amount, t.description, t.category,
                to_char(${issueSql}, 'YYYY-MM-DD') AS day,
                to_char(COALESCE(t.due_date, ${issueSql}), 'YYYY-MM-DD') AS due_day,
                to_char(CASE WHEN t.due_date IS NULL OR t.paid_at IS NOT NULL
                             THEN (COALESCE(t.paid_at, t.date) - interval '3 hours')::date END, 'YYYY-MM-DD') AS paid_day,
                (t.due_date IS NULL OR t.paid_at IS NOT NULL) AS paid,
                t.bank_account_id, t.payment_method, t.supplier_name, (t.transfer_id IS NOT NULL) AS is_transfer,
                (SELECT b.name FROM grill_bank_accounts b WHERE b.id = t.bank_account_id) AS bank_account_name
         FROM grill_transactions t
         WHERE t.organization_slug = $1 AND ${dateExpr} BETWEEN $2::date AND $3::date
           AND ($4::text IS NULL OR t.type = $4) AND ($5::text IS NULL OR t.category = $5)
           AND ($6::text IS NULL OR (($6 = 'paid') = (t.due_date IS NULL OR t.paid_at IS NOT NULL)))
         ORDER BY ${dateExpr} ASC, t.date ASC LIMIT 2000`,
        [orgSlug, f.from, f.to, f.type, f.category, f.status]
      );
      rows = res.rows;
    } catch (e) {
      if (e?.code !== '42P01') throw e; // tabela ainda não existe: lista vazia
      rows = [];
    }
    return {
      ...ledgerTotals(rows.filter((r) => !r.is_transfer)),
      // Saldo acumulado em ordem cronológica; a tela mostra do mais recente para o mais antigo.
      entries: withRunningBalance(rows).reverse().map((r) => ({
        id: String(r.id), type: r.type, amount: Number(r.amount) || 0,
        description: r.description || '', category: r.category || '', day: r.day,
        dueDay: r.due_day, paidDay: r.paid_day || '', paid: r.paid === true,
        bankAccountId: r.bank_account_id ? String(r.bank_account_id) : '',
        bankAccountName: r.bank_account_name || '', paymentMethod: r.payment_method || '',
        supplierName: r.supplier_name || '', isTransfer: r.is_transfer === true,
        balance: r.balance,
      })),
    };
  },

  // Cadastro completo (inclui inativas) para a tela Formas de pagamento.
  'grill:paymentMethods:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    await ensureDefaultPaymentMethods(orgSlug);
    const { rows } = await grillPool.query(
      `SELECT p.id, p.name, p.type, p.active, p.sort_order, p.fee_percent, p.receive_days,
              p.bank_account_id, b.name AS bank_account_name,
              COALESCE(p.allows_change, p.type = 'cash') AS allows_change
       FROM grill_payment_methods p
       LEFT JOIN grill_bank_accounts b ON b.id = p.bank_account_id
       WHERE p.organization_slug = $1 ORDER BY p.active DESC, p.sort_order, p.name`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // Vendas recebidas por forma de pagamento no período (fiado fica de fora: ainda não entrou dinheiro).
  'grill:reports:paymentsPeriod': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    // Filtros opcionais da tela: origens (entrega,retirada,salao,ficha), turno e se ignora canceladas (padrão: sim).
    const origins = normalizeOrigins(args?.origins);
    const turn = normalizeTurn(args?.turn);
    const statuses = args?.ignoreCancelled === false ? ['closed', 'cancelled'] : ['closed'];
    const { rows: sales } = await grillPool.query(
      `SELECT s.id, s.modality, s.total::float AS total, s.is_on_credit, s.payment_method_name, s.payment_type,
              d.order_type, EXTRACT(HOUR FROM (s.created_at - interval '3 hours'))::int AS hour,
              COALESCE((
                SELECT json_agg(json_build_object(
                  'name', sp.payment_method_name, 'type', sp.payment_type,
                  'amount', sp.amount::float, 'credit', sp.is_on_credit))
                FROM grill_sale_payments sp WHERE sp.sale_id = s.id
              ), '[]'::json) AS payments
       FROM grill_sales s
       LEFT JOIN grill_delivery_orders d ON d.sale_id = s.id AND d.organization_slug = s.organization_slug
       WHERE s.organization_slug = $1 AND s.status = ANY($4::text[])
         AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date`,
      [orgSlug, from, to, statuses]
    );
    const perMethod = new Map();
    let salesTotal = 0;
    let salesCount = 0;
    for (const s of sales) {
      if (origins.length && !origins.includes(originOf(s))) continue;
      if (turn && turnOfHour(s.hour) !== turn) continue;
      salesCount += 1;
      salesTotal += Number(s.total) || 0;
      // Venda sem linhas em grill_sale_payments usa a forma gravada na própria venda.
      const lines = s.payments.length
        ? s.payments.map((p) => ({ name: p.name, type: p.type, amount: p.amount, credit: p.credit }))
        : [{ name: s.payment_method_name, type: s.payment_type, amount: s.total, credit: s.is_on_credit }];
      const seen = new Set();
      for (const p of lines) {
        if (p.credit) continue; // fiado ainda não entrou dinheiro
        const key = `${p.name ?? ''}|${p.type ?? ''}`;
        const cur = perMethod.get(key) ?? { payment_method_name: p.name, payment_type: p.type, count: 0, total: 0 };
        if (!seen.has(key)) { cur.count += 1; seen.add(key); }
        cur.total += Number(p.amount) || 0;
        perMethod.set(key, cur);
      }
    }
    return {
      ...summarizePayments([...perMethod.values()]),
      salesCount,
      salesTotal: Math.round(salesTotal * 100) / 100,
    };
  },

  // Fluxo de caixa mensal do ano (tela "Fluxo de caixa" do GrillFlow desktop). Só leitura, só administrador.
  // args: { year?, account?: todas|caixa|banco, includeForecast? }. Agrega por mês no SQL; a matriz sai de buildCashFlow.
  'grill:reports:cashFlow': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const year = normalizeYear(args?.year, Number(brazilToday().slice(0, 4)));
    const account = normalizeAccount(args?.account);
    const includeForecast = args?.includeForecast === true;
    const end = `${year}-12-31`;
    const q = async (sql, params) => {
      try {
        return (await grillPool.query(sql, params)).rows;
      } catch (e) {
        if (e?.code !== '42P01') throw e; // tabela ainda não existe: sem dados
        return [];
      }
    };
    const money = (rows, map) => rows.map((r) => ({ ...map(r), amount: Number(r.amount) || 0 }));

    const sales = await q(
      `SELECT ym, name, ptype, SUM(amount)::float AS amount FROM (
         SELECT to_char(${SALE_DAY_SQL}, 'YYYY-MM') AS ym, sp.payment_method_name AS name, sp.payment_type AS ptype, sp.amount AS amount
         FROM grill_sales s JOIN grill_sale_payments sp ON sp.sale_id = s.id
         WHERE s.organization_slug = $1 AND s.status = 'closed' AND NOT COALESCE(sp.is_on_credit, false)
           AND ${SALE_DAY_SQL} <= $2::date
         UNION ALL
         SELECT to_char(${SALE_DAY_SQL}, 'YYYY-MM'), s.payment_method_name, s.payment_type, s.total
         FROM grill_sales s
         WHERE s.organization_slug = $1 AND s.status = 'closed' AND NOT COALESCE(s.is_on_credit, false)
           AND ${SALE_DAY_SQL} <= $2::date
           AND NOT EXISTS (SELECT 1 FROM grill_sale_payments sp WHERE sp.sale_id = s.id)
       ) t GROUP BY ym, name, ptype`,
      [orgSlug, end]
    );
    const credit = await q(
      `SELECT to_char((COALESCE(paid_at, created_at) - interval '3 hours')::date, 'YYYY-MM') AS ym, SUM(amount_paid)::float AS amount
       FROM grill_accounts_receivable
       WHERE organization_slug = $1 AND amount_paid > 0 AND (COALESCE(paid_at, created_at) - interval '3 hours')::date <= $2::date
       GROUP BY 1`,
      [orgSlug, end]
    );
    await ensureLedgerColumns();
    // Só lançamentos pagos entram no DRE (a pagar/a receber ficam de fora até serem quitados).
    const ledger = await q(
      `SELECT to_char((date - interval '3 hours')::date, 'YYYY-MM') AS ym, type, category, SUM(amount)::float AS amount
       FROM grill_transactions
       WHERE organization_slug = $1 AND (date - interval '3 hours')::date <= $2::date AND ${LEDGER_PAID_SQL} AND ${LEDGER_NOT_TRANSFER_SQL}
       GROUP BY 1, 2, 3`,
      [orgSlug, end]
    );
    // Cada pagamento entra no mês em que foi feito; estornados ficam de fora.
    const payablesPaid = await q(
      `SELECT to_char(x.paid_on, 'YYYY-MM') AS ym,
              COALESCE(NULLIF(p.supplier_name, ''), NULLIF(p.category, ''), 'Sem fornecedor') AS name,
              CASE WHEN x.method IN ('banco', 'outro') THEN 'banco' ELSE 'caixa' END AS type, SUM(x.amount)::float AS amount
       FROM grill_payable_payments x
       JOIN grill_accounts_payable p ON p.id = x.payable_id AND p.organization_slug = x.organization_slug
       WHERE x.organization_slug = $1 AND x.reversed_at IS NULL AND x.paid_on <= $2::date
       GROUP BY 1, 2, 3`,
      [orgSlug, end]
    );
    const settlements = [
      ...(await q(
        `SELECT to_char((created_at - interval '3 hours')::date, 'YYYY-MM') AS ym, 'Entregadores' AS name, SUM(total)::float AS amount
         FROM grill_driver_settlements WHERE organization_slug = $1 AND (created_at - interval '3 hours')::date <= $2::date GROUP BY 1`,
        [orgSlug, end]
      )),
      ...(await q(
        `SELECT to_char((created_at - interval '3 hours')::date, 'YYYY-MM') AS ym, 'Garçons' AS name, SUM(total)::float AS amount
         FROM grill_waiter_settlements WHERE organization_slug = $1 AND (created_at - interval '3 hours')::date <= $2::date GROUP BY 1`,
        [orgSlug, end]
      )),
    ];
    const payablesDue = includeForecast
      ? await q(
        `SELECT to_char(due_date, 'YYYY-MM') AS ym, 'Contas a pagar' AS name, SUM(amount - amount_paid)::float AS amount
         FROM grill_accounts_payable
         WHERE organization_slug = $1 AND amount > amount_paid AND due_date <= $2::date GROUP BY 1`,
        [orgSlug, end]
      )
      : [];

    return buildCashFlow({
      year, account, includeForecast,
      sales: money(sales, (r) => ({ ym: r.ym, name: r.name, type: r.ptype })),
      credit: money(credit, (r) => ({ ym: r.ym })),
      income: money(ledger.filter((r) => r.type === 'income'), (r) => ({ ym: r.ym, category: r.category })),
      expenses: money(ledger.filter((r) => r.type === 'expense'), (r) => ({ ym: r.ym, category: r.category })),
      payablesPaid: money(payablesPaid, (r) => ({ ym: r.ym, name: r.name, type: r.type })),
      settlements: money(settlements, (r) => ({ ym: r.ym, name: r.name })),
      payablesDue: money(payablesDue, (r) => ({ ym: r.ym, name: r.name })),
    });
  },

  // DRE mensal (tela "DRE" do GrillFlow desktop), regime de competência. Só leitura, só administrador.
  // args: { startMonth?: 'YYYY-MM' (padrão: 2 meses atrás), months?: 1–12 (padrão 3) }. Agrega por mês no SQL; o quadro sai de buildDre.
  'grill:reports:dre': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const count = normalizeMonthsCount(args?.months);
    const today = brazilToday();
    const [ty, tm] = [Number(today.slice(0, 4)), Number(today.slice(5, 7))];
    const back = new Date(Date.UTC(ty, tm - 1 - (count - 1), 1));
    const defaultStart = `${back.getUTCFullYear()}-${String(back.getUTCMonth() + 1).padStart(2, '0')}`;
    const months = monthsFrom(normalizeStartMonth(args?.startMonth, defaultStart), count);
    return loadDre(orgSlug, months);
  },

  // Resultado de um mês comparado ao anterior. args: { month?: 'YYYY-MM' }. Só administrador.
  'grill:reports:monthlyResult': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const period = monthDays(args?.month, brazilToday());

    const load = async ({ from, to }) => {
      const params = [orgSlug, from, to];
      const inRange = `s.organization_slug = $1 AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date`;
      const [sales, items, cmv] = await Promise.all([
        rowsOrEmpty(
          `SELECT s.id, s.modality, s.status, s.total::float AS total FROM grill_sales s
           WHERE ${inRange} AND s.status IN ('closed', 'cancelled')`,
          params
        ),
        rowsOrEmpty(
          `SELECT SUM(si.quantity * si.unit_price)::float AS revenue,
                  SUM(si.quantity * si.unit_price) FILTER (
                    WHERE EXISTS (SELECT 1 FROM grill_recipes r WHERE r.menu_item_id = si.menu_item_id)
                  )::float AS covered_revenue
           FROM grill_sale_items si JOIN grill_sales s ON s.id = si.sale_id
           WHERE ${inRange} AND s.status = 'closed'`,
          params
        ),
        rowsOrEmpty(
          `SELECT SUM(si.quantity * r.quantity * i.cost)::float AS amount
           FROM grill_sale_items si
           JOIN grill_sales s ON s.id = si.sale_id
           JOIN grill_recipes r ON r.menu_item_id = si.menu_item_id
           JOIN grill_ingredients i ON i.id = r.ingredient_id
           WHERE ${inRange} AND s.status = 'closed'`,
          params
        ),
      ]);
      return summarizeMonth({ sales, items: items[0], cmv: cmv[0]?.amount });
    };

    // O lucro da DRE é por competência, do mês inteiro (não dá para cortar no dia).
    const [current, previous, dre] = await Promise.all([
      load(period.current),
      load(period.previous),
      loadDre(orgSlug, [period.previousMonth, period.month]),
    ]);
    const [previousProfit, currentProfit] = dre.rows.find((r) => r.key === 'lucro-liquido').values;
    return {
      month: period.month,
      partial: period.partial,
      current: { ...current, netProfit: currentProfit },
      previous: { ...previous, netProfit: previousProfit },
    };
  },

  // Vendas por período, pedido a pedido, com resumo (tela "Vendas por período" do GrillFlow desktop).
  // args: { from, to, origins?: 'entrega,retirada,salao,ficha', channel?, turn?: nome do turno cadastrado }.
  // Administrador ou usuário com a permissão "RelVendasPeriodo".
  // O dia é o do caixa que registrou (sem caixa, o dia vira às 05:00). Inclui mesas e pedidos cancelados.
  'grill:reports:salesPeriod': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireReportAccess(grillUser, 'RelVendasPeriodo');
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const origins = normalizeOrigins(args?.origins);
    const turn = String(args?.turn ?? '').trim();
    const channel = String(args?.channel ?? '').trim();
    const params = [orgSlug, from, to];
    const localTime = (expr) => `to_char(${expr} - interval '3 hours', 'YYYY-MM-DD"T"HH24:MI:SS') AS sold_at,
                EXTRACT(HOUR FROM (${expr} - interval '3 hours'))::int AS hour`;
    const cancelledAt = 'COALESCE(o.updated_at, o.created_at)';

    // Sem LIMIT: resumo, grade e CSV precisam do período inteiro (no máximo 93 dias).
    const [sales, tables, orders, shiftRows] = await Promise.all([
      grillPool.query(
        `SELECT s.id, s.modality, s.table_number, s.comanda_number, s.status,
                s.service_fee::float AS service_fee, s.discount::float AS discount, s.total::float AS total,
                ${localTime('s.created_at')},
                d.order_type, d.order_number, d.coupon_code, d.delivery_fee::float AS delivery_fee,
                d.surcharge::float AS surcharge,
                COALESCE(NULLIF(trim(d.sales_channel_name), ''), '') AS channel,
                COALESCE(NULLIF(trim(c.name), ''), NULLIF(trim(d.customer_name), '')) AS consumer,
                COALESCE(
                  (SELECT string_agg(DISTINCT sp.payment_method_name, ', ') FROM grill_sale_payments sp WHERE sp.sale_id = s.id),
                  s.payment_method_name, ''
                ) AS payment,
                COALESCE((SELECT SUM(si.quantity) FROM grill_sale_items si WHERE si.sale_id = s.id), 0)::int AS items
         FROM grill_sales s
         LEFT JOIN grill_delivery_orders d ON d.sale_id = s.id AND d.organization_slug = s.organization_slug
         LEFT JOIN grill_customers c ON c.id = s.customer_id AND c.organization_slug = s.organization_slug
         LEFT JOIN grill_caixas cx ON cx.id = s.caixa_id
         WHERE s.organization_slug = $1 AND s.status IN ('closed', 'cancelled')
           AND ${businessDateSql('cx', 's.created_at')} BETWEEN $2::date AND $3::date`,
        params
      ),
      grillPool.query(
        `SELECT o.table_id, t.table_number, o.items, o.cancel_ident AS consumer,
                (${cancelledAt})::text AS cancelled_at, ${localTime(cancelledAt)}
         FROM grill_orders o
         INNER JOIN grill_tables t ON t.id = o.table_id
         LEFT JOIN grill_caixas cx ON cx.id = o.cancel_caixa_id
         WHERE t.organization_slug = $1 AND o.status = 'cancelado'
           AND ${businessDateSql('cx', cancelledAt)} BETWEEN $2::date AND $3::date`,
        params
      ),
      grillPool.query(
        `SELECT o.id, o.order_type, o.order_number, o.items, o.total::float AS total,
                o.delivery_fee::float AS delivery_fee, o.surcharge::float AS surcharge, o.discount::float AS discount,
                COALESCE(NULLIF(trim(o.sales_channel_name), ''), '') AS channel,
                NULLIF(trim(o.customer_name), '') AS consumer, o.payment_method_name AS payment,
                ${localTime(cancelledAt)}
         FROM grill_delivery_orders o
         WHERE o.organization_slug = $1 AND o.status = 'cancelado' AND o.sale_id IS NULL
           AND (${cancelledAt} - interval '8 hours')::date BETWEEN $2::date AND $3::date`,
        params
      ),
      grillPool.query(
        `SELECT name, start_time AS "startTime", end_time AS "endTime", active
         FROM grill_shifts WHERE organization_slug = $1 ORDER BY sort_order, name`,
        [orgSlug]
      ),
    ]);

    // Loja que ainda não abriu o cadastro de turnos usa os padrões.
    const shifts = shiftRows.rows.length ? shiftRows.rows.filter((t) => t.active) : DEFAULT_SHIFTS;
    const rows = [
      ...sales.rows,
      ...cancelledTableSales(tables.rows),
      ...orders.rows.map((o) => cancelledOrderSale(o, saleModalityFor(o.order_type))),
    ]
      .filter((r) => {
        if (origins.length > 0 && !origins.includes(originOf(r))) return false;
        if (!matchesShift(shiftOfSale(shifts, r), turn)) return false;
        if (channel && String(r.channel || '').toLowerCase() !== channel.toLowerCase()) return false;
        return true;
      })
      .sort((a, b) => String(b.sold_at).localeCompare(String(a.sold_at)));
    const couponsIssued = rows.filter((r) => r.status === 'closed' && r.coupon_code).length;
    return summarizeSalesPeriod(rows, { couponsIssued, shifts });
  },

  // Itens vendidos no período (tela "Itens vendidos" do GrillFlow desktop): painéis Itens e Opções.
  // args: { from, to, origins?, turn?, categories?: string[], groupByCategory?, groupByOptions? }. Só administrador.
  'grill:reports:soldItems': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const origins = normalizeOrigins(args?.origins);
    const turn = normalizeTurn(args?.turn);
    const { rows } = await grillPool.query(
      `SELECT si.product_name, si.quantity::int AS quantity, si.unit_price::float AS unit_price, si.options,
              COALESCE(NULLIF(trim(m.categoria), ''), '') AS category,
              s.modality, d.order_type,
              EXTRACT(HOUR FROM (s.created_at - interval '3 hours'))::int AS hour
       FROM grill_sale_items si
       JOIN grill_sales s ON s.id = si.sale_id
       LEFT JOIN grill_delivery_orders d ON d.sale_id = s.id AND d.organization_slug = s.organization_slug
       LEFT JOIN grill_menu_items m ON m.id = si.menu_item_id AND m.organization_slug = s.organization_slug
       WHERE s.organization_slug = $1 AND s.status = 'closed'
         AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
       LIMIT 100000`,
      [orgSlug, from, to]
    );
    return summarizeSoldItems(rows, {
      origins,
      turn,
      categories: args?.categories,
      groupByCategory: args?.groupByCategory === true,
      groupByOptions: args?.groupByOptions === true,
    });
  },

  // Vendas por área de entrega no período (a área sai do bairro do endereço; retirada vai para "Delivery - Retirada").
  // args: { from, to, origins?: 'entrega,retirada', turn?, ignoreCancelled? (padrão true) }. Só administrador.
  'grill:reports:deliveryAreas': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const origins = normalizeOrigins(args?.origins).filter((o) => o === 'entrega' || o === 'retirada');
    const types = origins.length ? origins.map((o) => (o === 'retirada' ? 'balcao' : 'delivery')) : ['delivery', 'balcao'];
    const turn = normalizeTurn(args?.turn);
    const statuses = args?.ignoreCancelled === false ? ['entregue', 'cancelado'] : ['entregue'];
    const [orders, areas] = await Promise.all([
      grillPool.query(
        `SELECT address, order_type, delivery_fee, subtotal, total,
                EXTRACT(HOUR FROM (created_at - interval '3 hours'))::int AS hour
         FROM grill_delivery_orders
         WHERE organization_slug = $1 AND order_type = ANY($4::text[]) AND status = ANY($5::text[])
           AND (created_at - interval '3 hours')::date BETWEEN $2::date AND $3::date
         LIMIT 20000`,
        [orgSlug, from, to, types, statuses]
      ),
      grillPool.query('SELECT name FROM grill_delivery_areas WHERE organization_slug = $1', [orgSlug]),
    ]);
    const filtered = turn ? orders.rows.filter((o) => turnOfHour(o.hour) === turn) : orders.rows;
    const rows = groupDeliveryByArea(filtered, areas.rows);
    return {
      orders: rows.reduce((s, r) => s + r.orders, 0),
      total: roundMoney(rows.reduce((s, r) => s + r.total, 0)),
      rows,
    };
  },

  // Cupons cadastrados com o uso (pedidos não cancelados) no período. Só administrador.
  'grill:reports:coupons': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const [coupons, usage] = await Promise.all([
      grillPool.query(
        `SELECT ${COUPON_COLUMNS} FROM grill_coupons WHERE organization_slug = $1 ORDER BY created_at DESC LIMIT 1000`,
        [orgSlug]
      ),
      grillPool.query(
        `SELECT coupon_code AS code, COUNT(*)::int AS uses, COALESCE(SUM(discount), 0) AS discount
         FROM grill_delivery_orders
         WHERE organization_slug = $1 AND coupon_code IS NOT NULL ${couponSalesStatusSql(args?.sales)}
           AND (created_at - interval '3 hours')::date BETWEEN $2::date AND $3::date
         GROUP BY coupon_code`,
        [orgSlug, from, to]
      ),
    ]);
    return mergeCouponUsage(coupons.rows, usage.rows);
  },

  // Dashboard Franquia: lojas da franquia e se esta é a franqueadora (o app usa para mostrar o menu).
  'grill:franchise:units': async (req) => {
    const ctx = await franchiseContext(req);
    return { isFranchisor: ctx.isFranchisor, units: ctx.stores.map((s) => ({ slug: s.slug, name: s.name })) };
  },

  // Faturamento (vendas fechadas) por unidade e por dia. args: { from, to, unit? }.
  'grill:franchise:revenue': async (req, args) => {
    const ctx = await franchiseContext(req);
    requireFranchisor(ctx);
    const { from, to } = normalizeRange(args?.from, args?.to);
    const slugs = resolveStoreFilter(args?.unit, ctx.stores);
    const [byUnit, byDay] = await Promise.all([
      grillPool.query(
        `SELECT s.organization_slug AS slug, COUNT(*)::int AS count, COALESCE(SUM(s.total), 0)::float AS total
         FROM grill_sales s
         WHERE s.organization_slug = ANY($1) AND s.status = 'closed'
           AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
         GROUP BY s.organization_slug`,
        [slugs, from, to]
      ),
      grillPool.query(
        `SELECT to_char(${SALE_DAY_SQL}, 'YYYY-MM-DD') AS day, COUNT(*)::int AS count, COALESCE(SUM(s.total), 0)::float AS total
         FROM grill_sales s
         WHERE s.organization_slug = ANY($1) AND s.status = 'closed'
           AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
         GROUP BY 1 ORDER BY 1 DESC`,
        [slugs, from, to]
      ),
    ]);
    const scoped = ctx.stores.filter((s) => slugs.includes(s.slug));
    const units = summarizeUnits(scoped, byUnit.rows);
    const total = roundMoney(units.reduce((s, u) => s + u.total, 0));
    const count = units.reduce((s, u) => s + u.count, 0);
    return {
      total, count, avgTicket: count ? roundMoney(total / count) : 0, units,
      days: byDay.rows.map((r) => ({ day: r.day, count: r.count, total: roundMoney(r.total) })),
    };
  },

  // Faturamento por canal de venda (ou modalidade, quando a venda não tem canal). args: { from, to, unit? }.
  'grill:franchise:channels': async (req, args) => {
    const ctx = await franchiseContext(req);
    requireFranchisor(ctx);
    const { from, to } = normalizeRange(args?.from, args?.to);
    const slugs = resolveStoreFilter(args?.unit, ctx.stores);
    const { rows } = await grillPool.query(
      `SELECT COALESCE(NULLIF(trim(o.sales_channel_name), ''), '') AS channel, s.modality,
              COUNT(*)::int AS count, COALESCE(SUM(s.total), 0)::float AS total
       FROM grill_sales s
       LEFT JOIN grill_delivery_orders o ON o.sale_id = s.id AND o.organization_slug = s.organization_slug
       WHERE s.organization_slug = ANY($1) AND s.status = 'closed'
         AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
       GROUP BY 1, s.modality`,
      [slugs, from, to]
    );
    const channels = groupByChannel(rows);
    const total = roundMoney(channels.reduce((s, c) => s + c.total, 0));
    const count = channels.reduce((s, c) => s + c.count, 0);
    return { total, count, channels };
  },

  // Consumo teórico de ingredientes: itens vendidos no período x ficha técnica. Só administrador.
  'grill:reports:consumedItems': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const { rows } = await grillPool.query(
      `SELECT i.id, i.name, i.unit, g.name AS group_name, i.cost,
              SUM(si.quantity * r.quantity) AS quantity
       FROM grill_sale_items si
       JOIN grill_sales s ON s.id = si.sale_id
       JOIN grill_recipes r ON r.menu_item_id = si.menu_item_id
       JOIN grill_ingredients i ON i.id = r.ingredient_id
       LEFT JOIN grill_ingredient_groups g ON g.id = i.group_id
       WHERE s.organization_slug = $1 AND s.status = 'closed'
         AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
       GROUP BY i.id, i.name, i.unit, g.name, i.cost
       ORDER BY SUM(si.quantity * r.quantity * i.cost) DESC, lower(i.name) LIMIT 1000`,
      [orgSlug, from, to]
    );
    return rows.map((r) => {
      const quantity = Number(r.quantity) || 0;
      const cost = Number(r.cost) || 0;
      return {
        id: String(r.id), name: r.name, unit: r.unit, groupName: r.group_name || '',
        quantity, unitCost: cost, totalCost: roundMoney(quantity * cost),
      };
    });
  },

  // Frentes de caixa (turnos abertos e fechados) abertos no período. Só administrador.
  'grill:caixa:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const { rows } = await grillPool.query(
      `SELECT c.id, c.status, c.opened_by, c.closed_by,
              (EXTRACT(EPOCH FROM c.opened_at) * 1000)::bigint AS opened_at,
              (EXTRACT(EPOCH FROM c.closed_at) * 1000)::bigint AS closed_at,
              c.initial_balance, c.current_balance, c.opening_difference,
              c.opened_by_name, c.closed_by_name, c.cash_difference,
              COALESCE((SELECT SUM(s.total) FROM grill_sales s WHERE s.caixa_id = c.id AND s.status = 'closed'), 0) AS sales_total,
              COALESCE((SELECT COUNT(*) FROM grill_sales s WHERE s.caixa_id = c.id AND s.status = 'closed'), 0)::int AS sales_count
       FROM grill_caixas c
       WHERE c.organization_slug = $1 AND (c.opened_at - interval '3 hours')::date BETWEEN $2::date AND $3::date
       ORDER BY c.opened_at DESC LIMIT 500`,
      [orgSlug, from, to]
    );
    return rows.map((r) => ({
      id: String(r.id), status: r.status, openedBy: r.opened_by, closedBy: r.closed_by,
      openedAt: r.opened_at == null ? null : Number(r.opened_at),
      closedAt: r.closed_at == null ? null : Number(r.closed_at),
      initialBalance: Number(r.initial_balance) || 0, currentBalance: Number(r.current_balance) || 0,
      salesTotal: Number(r.sales_total) || 0, salesCount: r.sales_count,
      openingDifference: r.opening_difference == null ? null : Number(r.opening_difference),
      openedByName: r.opened_by_name, closedByName: r.closed_by_name,
      cashDifference: r.cash_difference == null ? null : Number(r.cash_difference),
    }));
  },

  'grill:ingredientGroups:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT g.id, g.name, g.parent_id, g.composes_cmv,
              (SELECT COUNT(*) FROM grill_ingredients i WHERE i.group_id = g.id AND i.active = true)::int AS ingredient_count
       FROM grill_ingredient_groups g WHERE g.organization_slug = $1 ORDER BY lower(g.name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:ingredients:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT i.id, i.name, i.unit, i.group_id, g.name AS group_name, i.current_stock, i.min_stock, i.cost,
              i.supplier_id, s.name AS supplier_name
       FROM grill_ingredients i LEFT JOIN grill_ingredient_groups g ON g.id = i.group_id
       LEFT JOIN grill_suppliers s ON s.id = i.supplier_id
       WHERE i.organization_slug = $1 AND i.active = true ORDER BY lower(i.name) LIMIT 2000`,
      [orgSlug]
    );
    return rows.map((r) => ({
      id: String(r.id), name: r.name, unit: r.unit, groupId: r.group_id ? String(r.group_id) : null,
      groupName: r.group_name || '', currentStock: Number(r.current_stock) || 0, minStock: Number(r.min_stock) || 0,
      cost: Number(r.cost) || 0, level: stockLevel(r),
      supplierId: r.supplier_id ? String(r.supplier_id) : null, supplierName: r.supplier_name || '',
    }));
  },

  // Histórico de movimentações de estoque (ingredientes e produtos) no período. Só administrador.
  'grill:stock:movements': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const f = normalizeMovementFilter(args);
    const { rows } = await grillPool.query(
      `SELECT m.id, m.movement_type, m.quantity, m.notes, m.created_by,
              (EXTRACT(EPOCH FROM m.created_at) * 1000)::bigint AS at,
              COALESCE(i.name, mi.nome, 'Item removido') AS item_name,
              i.unit, (m.ingredient_id IS NOT NULL) AS is_ingredient
       FROM grill_stock_movements m
       LEFT JOIN grill_ingredients i ON i.id = m.ingredient_id
       LEFT JOIN grill_menu_items mi ON mi.id = m.menu_item_id
       WHERE m.organization_slug = $1 AND (m.created_at - interval '3 hours')::date BETWEEN $2::date AND $3::date
         AND ($4 = 'todos' OR ($4 = 'ingrediente' AND m.ingredient_id IS NOT NULL) OR ($4 = 'produto' AND m.ingredient_id IS NULL))
         AND ($5::text IS NULL OR lower(m.movement_type) = $5)
         AND ($6::text IS NULL OR COALESCE(i.name, mi.nome, '') ILIKE '%' || $6 || '%')
       ORDER BY m.created_at DESC LIMIT 1000`,
      [orgSlug, f.from, f.to, f.kind, f.type, f.search]
    );
    return {
      ...movementCounts(rows),
      items: rows.map((r) => ({
        id: String(r.id), type: r.movement_type, quantity: Number(r.quantity) || 0, notes: r.notes || '',
        createdBy: r.created_by || '', at: r.at == null ? null : Number(r.at), itemName: r.item_name,
        unit: r.unit || '', isIngredient: !!r.is_ingredient,
      })),
    };
  },

  // Produtos do cardápio com custo da ficha técnica e margem. Só administrador.
  'grill:recipes:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT mi.id, mi.nome, mi.categoria, mi.preco,
              COUNT(r.id)::int AS ingredient_count,
              COALESCE(SUM(r.quantity * i.cost), 0) AS cost,
              MIN(CASE WHEN r.quantity > 0 THEN i.current_stock / r.quantity END) AS portions,
              ARRAY_REMOVE(ARRAY_AGG(DISTINCT s.name), NULL) AS suppliers
       FROM grill_menu_items mi
       LEFT JOIN grill_recipes r ON r.menu_item_id = mi.id
       LEFT JOIN grill_ingredients i ON i.id = r.ingredient_id AND i.active = true
       LEFT JOIN grill_suppliers s ON s.id = i.supplier_id
       WHERE mi.organization_slug = $1 AND COALESCE(mi.ativo, true) = true
       GROUP BY mi.id, mi.nome, mi.categoria, mi.preco
       ORDER BY lower(mi.nome) LIMIT 2000`,
      [orgSlug]
    );
    return rows.map((r) => {
      const cost = recipeCost([{ quantity: 1, unitCost: r.cost }]);
      return {
        menuItemId: String(r.id), name: r.nome, category: r.categoria || '', price: Number(r.preco) || 0,
        ingredientCount: r.ingredient_count, cost, ...marginOf(r.preco, cost),
        suppliers: [...(r.suppliers || [])].sort((a, b) => a.localeCompare(b, 'pt-BR')),
        ...estimatedStock(r.ingredient_count, r.portions),
      };
    });
  },

  'grill:recipes:get': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.menuItemId ?? '');
    const item = await grillPool.query(
      'SELECT id, nome, preco FROM grill_menu_items WHERE id::text = $1 AND organization_slug = $2', [id, orgSlug]);
    if (item.rowCount === 0) throw new Error('Produto não encontrado');
    const { rows } = await grillPool.query(
      `SELECT r.ingredient_id, i.name, i.unit, r.quantity, i.cost AS unit_cost
       FROM grill_recipes r JOIN grill_ingredients i ON i.id = r.ingredient_id AND i.active = true
       WHERE r.menu_item_id::text = $1 AND r.organization_slug = $2 ORDER BY lower(i.name)`,
      [id, orgSlug]
    );
    const lines = rows.map((r) => ({
      ingredientId: String(r.ingredient_id), name: r.name, unit: r.unit,
      quantity: Number(r.quantity) || 0, unitCost: Number(r.unit_cost) || 0,
    }));
    const cost = recipeCost(lines);
    return { menuItemId: id, name: item.rows[0].nome, price: Number(item.rows[0].preco) || 0, lines, cost, ...marginOf(item.rows[0].preco, cost) };
  },

  'grill:stockEntries:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const { rows } = await grillPool.query(
      `SELECT e.id, e.number, e.supplier_name, to_char(e.issue_date, 'YYYY-MM-DD') AS issue_date, e.total, e.notes, e.status, e.created_by,
              (SELECT COUNT(*) FROM grill_stock_entry_items i WHERE i.entry_id = e.id)::int AS item_count
       FROM grill_stock_entries e
       WHERE e.organization_slug = $1 AND e.issue_date BETWEEN $2::date AND $3::date
       ORDER BY e.issue_date DESC, e.created_at DESC LIMIT 500`,
      [orgSlug, from, to]
    );
    return rows.map((r) => ({
      id: String(r.id), number: r.number || '', supplierName: r.supplier_name || '', issueDate: r.issue_date,
      total: Number(r.total) || 0, notes: r.notes || '', status: r.status, createdBy: r.created_by || '', itemCount: r.item_count,
    }));
  },

  'grill:stockEntries:get': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT i.ingredient_id, g.name, g.unit, i.quantity, i.unit_cost
       FROM grill_stock_entry_items i
       JOIN grill_stock_entries e ON e.id = i.entry_id
       LEFT JOIN grill_ingredients g ON g.id = i.ingredient_id
       WHERE e.id::text = $1 AND e.organization_slug = $2 ORDER BY lower(g.name)`,
      [String(args?.id ?? ''), orgSlug]
    );
    return rows.map((r) => ({
      ingredientId: String(r.ingredient_id), name: r.name || 'Ingrediente removido', unit: r.unit || '',
      quantity: Number(r.quantity) || 0, unitCost: Number(r.unit_cost) || 0,
    }));
  },

  'grill:purchaseOrders:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const status = typeof args?.status === 'string' && args.status.trim() ? args.status.trim().toLowerCase() : null;
    const { rows } = await grillPool.query(
      `SELECT o.id, o.order_number, o.supplier_name, o.status, o.total, o.notes, o.created_by,
              to_char(o.expected_date, 'YYYY-MM-DD') AS expected_date,
              (EXTRACT(EPOCH FROM o.created_at) * 1000)::bigint AS created_at,
              (SELECT COUNT(*) FROM grill_purchase_order_items i WHERE i.order_id = o.id)::int AS item_count
       FROM grill_purchase_orders o
       WHERE o.organization_slug = $1 AND (o.created_at - interval '3 hours')::date BETWEEN $2::date AND $3::date
         AND ($4::text IS NULL OR o.status = $4)
       ORDER BY o.order_number DESC LIMIT 500`,
      [orgSlug, from, to, status]
    );
    return rows.map((r) => ({
      id: String(r.id), number: r.order_number, supplierName: r.supplier_name || '', status: r.status,
      total: Number(r.total) || 0, notes: r.notes || '', expectedDate: r.expected_date || '',
      createdAt: r.created_at == null ? null : Number(r.created_at), itemCount: r.item_count,
      createdBy: r.created_by || '',
    }));
  },

  'grill:purchaseOrders:get': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    const head = await grillPool.query(
      `SELECT id, order_number, supplier_id, supplier_name, status, notes, to_char(expected_date, 'YYYY-MM-DD') AS expected_date
       FROM grill_purchase_orders WHERE id::text = $1 AND organization_slug = $2`, [id, orgSlug]);
    if (head.rowCount === 0) throw new Error('Ordem de compra não encontrada');
    const items = await grillPool.query(
      `SELECT i.ingredient_id, g.name, g.unit, i.quantity, i.unit_cost
       FROM grill_purchase_order_items i LEFT JOIN grill_ingredients g ON g.id = i.ingredient_id
       WHERE i.order_id = $1 ORDER BY lower(g.name)`, [head.rows[0].id]);
    const h = head.rows[0];
    return {
      id: String(h.id), number: h.order_number, supplierId: h.supplier_id ? String(h.supplier_id) : null,
      supplierName: h.supplier_name || '', status: h.status, notes: h.notes || '', expectedDate: h.expected_date || '',
      items: items.rows.map((r) => ({
        ingredientId: String(r.ingredient_id), name: r.name || 'Ingrediente removido', unit: r.unit || '',
        quantity: Number(r.quantity) || 0, unitCost: Number(r.unit_cost) || 0,
      })),
    };
  },

  'grill:config:get': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    await ensureDefaultPaymentMethods(orgSlug);

    const settings = await getOrgSettings(orgSlug);
    const [pm, sectors, fees] = await Promise.all([
      grillPool.query(
        'SELECT * FROM grill_payment_methods WHERE organization_slug = $1 AND active = true ORDER BY sort_order, name',
        [orgSlug]
      ),
      grillPool.query(
        'SELECT * FROM grill_sectors WHERE organization_slug = $1 AND active = true ORDER BY name',
        [orgSlug]
      ),
      grillPool.query(
        'SELECT * FROM grill_fees WHERE organization_slug = $1 AND active = true ORDER BY name',
        [orgSlug]
      ),
    ]);

    return {
      serviceFeePercent: readServiceFeePercent(settings.service_fee_percent),
      serviceFeeEnabled: settings.service_fee_enabled !== false,
      deliveryEnabled: settings.delivery_enabled !== false,
      ...(Array.isArray(settings.table_numbers) && settings.table_numbers.length
        ? { tableNumbers: settings.table_numbers, tableCount: settings.table_numbers.length }
        : {}),
      paymentMethods: pm.rows.map(toConvex),
      sectors: sectors.rows.map(toConvex),
      fees: fees.rows.map(toConvex),
    };
  },

  'grill:customers:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      'SELECT * FROM grill_customers WHERE organization_slug = $1 AND active = true ORDER BY name',
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // Busca rápida do balcão: telefone (só dígitos, com ou sem DDD) ou nome. Até 10 resultados.
  'grill:customers:search': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const search = buildDeliverySearch(args?.query);
    if (!search) return [];

    const params = [orgSlug, search.text];
    let phoneClause = '';
    if (search.digits) {
      params.push(search.digits);
      phoneClause = ` OR regexp_replace(COALESCE(phone, ''), '\\D', '', 'g') LIKE $${params.length}`;
    }
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_customers
       WHERE organization_slug = $1 AND active = true
         AND (name ILIKE $2 OR phone ILIKE $2${phoneClause})
       ORDER BY name LIMIT 10`,
      params
    );
    return rows.map((row) => toConvex({ ...row, addresses: legacyAddressList(row) }));
  },

  'grill:comandas:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_comandas WHERE organization_slug = $1 AND status = 'aberta'
       ORDER BY comanda_number ASC`,
      [orgSlug]
    );
    return rows.map((r) => ({ ...toConvex(r), currentTotal: Number(r.current_total) || 0 }));
  },

  'grill:comandas:getOrders': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { comandaId } = args;
    const { rows } = await grillPool.query(
      `SELECT o.* FROM grill_comanda_orders o
       JOIN grill_comandas c ON c.id = o.comanda_id
       WHERE c.id = $1 AND c.organization_slug = $2 AND o.status IN ('preparando','entregue')
       ORDER BY o.created_at ASC`,
      [comandaId, orgSlug]
    );
    return rows.map((r) => ({
      ...toConvex(r),
      items: typeof r.items === 'string' ? JSON.parse(r.items) : r.items,
    }));
  },

  'grill:caixa:movements': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) return [];
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_caixa_movements WHERE caixa_id = $1 ORDER BY created_at DESC LIMIT 100`,
      [caixa.id]
    );
    return rows.map(toConvex);
  },

  'grill:caixa:closingPreview': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) throw new Error('Nenhum caixa aberto');
    return buildCaixaClosingPreview(caixa);
  },

  'grill:caixa:history': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = 'fechado'
       ORDER BY closed_at DESC LIMIT 30`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // args opcionais: { scope: 'ativos'|'entregues'|'cancelados', type, search }.
  // Sem args = só pedidos ativos (contrato do app Flutter e do snapshot de sync).
  'grill:delivery:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();

    const scope = normalizeDeliveryScope(args?.scope);
    const params = [orgSlug, statusesForScope(scope)];
    let where = 'organization_slug = $1 AND status = ANY($2::text[])';

    if (scope !== 'ativos') {
      // Entregues e cancelados só do dia: o quadro não deve crescer sem limite.
      where += ` AND COALESCE(updated_at, created_at) >= date_trunc('day', NOW())`;
    }
    if (args?.type) {
      params.push(normalizeDeliveryType(args.type));
      where += ` AND order_type = $${params.length}`;
    }
    const search = buildDeliverySearch(args?.search);
    if (search) {
      params.push(search.text);
      const textIdx = params.length;
      const parts = [
        `customer_name ILIKE $${textIdx}`,
        `address ILIKE $${textIdx}`,
        `customer_phone ILIKE $${textIdx}`,
      ];
      if (search.digits) {
        params.push(search.digits);
        parts.push(`regexp_replace(COALESCE(customer_phone, ''), '\\D', '', 'g') LIKE $${params.length}`);
      }
      if (search.number != null) {
        params.push(search.number);
        parts.push(`order_number = $${params.length}`);
      }
      where += ` AND (${parts.join(' OR ')})`;
    }

    const { rows } = await grillPool.query(
      `SELECT * FROM grill_delivery_orders WHERE ${where} ORDER BY created_at DESC LIMIT 300`,
      params
    );
    return rows.map((r) => ({
      ...toConvex(r),
      items: typeof r.items === 'string' ? JSON.parse(r.items) : r.items,
    }));
  },

  'grill:delivery:byCustomer': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const filter = buildCustomerHistoryFilter(args);
    if (!filter) return [];

    const params = [orgSlug];
    const parts = [];
    if (filter.customerId) {
      params.push(filter.customerId);
      parts.push(`customer_id::text = $${params.length}::text`);
    }
    if (filter.digits) {
      params.push(filter.digits);
      parts.push(`regexp_replace(COALESCE(customer_phone, ''), '\\D', '', 'g') = $${params.length}`);
    }
    params.push(filter.limit);
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_delivery_orders
       WHERE organization_slug = $1 AND status <> 'cancelado' AND (${parts.join(' OR ')})
       ORDER BY created_at DESC LIMIT $${params.length}`,
      params
    );
    return rows.map((r) => ({
      ...toConvex(r),
      items: typeof r.items === 'string' ? JSON.parse(r.items) : r.items,
    }));
  },

  // Áreas de entrega ativas (qualquer operador lê: o pedido de delivery usa a taxa da área).
  'grill:deliveryAreas:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_delivery_areas WHERE organization_slug = $1 AND active = true ORDER BY lower(name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // Todos os cupons (inclusive inativos/vencidos) para a tela de cadastro: só administrador.
  'grill:coupons:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT ${COUPON_COLUMNS} FROM grill_coupons WHERE organization_slug = $1 ORDER BY created_at DESC`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  // Confere um código digitado no pedido e devolve o cupom com o desconto para o subtotal informado.
  'grill:coupons:validate': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const subtotal = Number(args?.subtotal);
    if (!Number.isFinite(subtotal) || subtotal < 0) throw new Error('Subtotal inválido');
    const coupon = await findCoupon(orgSlug, args?.code);
    const amount = couponDiscount(coupon, subtotal);
    return { ...toConvex(coupon), amount };
  },

  'grill:salesChannels:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const existing = await grillPool.query(
      'SELECT 1 FROM grill_sales_channels WHERE organization_slug = $1 LIMIT 1',
      [orgSlug]
    );
    if (existing.rowCount === 0) {
      // Primeira vez da organização: semeia os canais padrão (o índice único evita duplicar em corrida).
      for (const [i, name] of DEFAULT_SALES_CHANNELS.entries()) {
        await grillPool.query(
          `INSERT INTO grill_sales_channels (organization_slug, name, sort_order) VALUES ($1, $2, $3)
           ON CONFLICT DO NOTHING`,
          [orgSlug, name, i]
        );
      }
    }
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_sales_channels WHERE organization_slug = $1 AND active = true
       ORDER BY sort_order, lower(name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:salesChannels:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const name = normalizeSalesChannelName(args?.name);
    // Se já existe um canal removido com esse nome, ele volta a ficar ativo.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_sales_channels (organization_slug, name, sort_order)
       VALUES ($1, $2, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM grill_sales_channels WHERE organization_slug = $1))
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE SET active = true, name = EXCLUDED.name
       RETURNING id`,
      [orgSlug, name]
    );
    return rows[0].id;
  },

  'grill:salesChannels:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Canal inválido');
    const name = normalizeSalesChannelName(args?.name);
    try {
      const res = await grillPool.query(
        `UPDATE grill_sales_channels SET name = $3 WHERE id::text = $1 AND organization_slug = $2`,
        [id, orgSlug, name]
      );
      if (res.rowCount === 0) throw new Error('Canal não encontrado');
    } catch (err) {
      if (err?.code === '23505') throw new Error('Já existe um canal com esse nome');
      throw err;
    }
    return id;
  },

  'grill:salesChannels:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Canal inválido');
    // Só desativa: pedidos antigos guardam o nome do canal na própria linha.
    await grillPool.query(
      `UPDATE grill_sales_channels SET active = false WHERE id::text = $1 AND organization_slug = $2`,
      [id, orgSlug]
    );
    return id;
  },

  'grill:drivers:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_delivery_drivers WHERE organization_slug = $1 AND active = true
       ORDER BY lower(name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:accountsReceivable:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_accounts_receivable WHERE organization_slug = $1 AND status = 'open'
       ORDER BY created_at DESC`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:reports:sales': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 7;
    const { rows } = await grillPool.query(
      `SELECT DATE(created_at) as day, modality, COUNT(*)::int as count, SUM(total)::float as total
       FROM grill_sales WHERE organization_slug = $1 AND status = 'closed'
       AND created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY DATE(created_at), modality ORDER BY day DESC`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:reports:byProduct': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    const { rows } = await grillPool.query(
      `SELECT si.product_name, SUM(si.quantity)::int as qty, SUM(si.quantity * si.unit_price)::float as revenue
       FROM grill_sale_items si JOIN grill_sales s ON s.id = si.sale_id
       WHERE s.organization_slug = $1 AND s.created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY si.product_name ORDER BY revenue DESC LIMIT 50`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:reports:cancellations': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_sale_cancellations WHERE organization_slug = $1 ORDER BY created_at DESC LIMIT 100`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:listTablePayments': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    if (!grillUser?.orgSlug) return [];
    const tableRes = await grillPool.query(
      'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
      [grillUser.orgSlug, args?.tableNumber]
    );
    const rows = await listTablePaymentRows(tableRes.rows[0]?.id);
    return rows.map((r) => ({ ...r, createdAt: r.createdAt ? new Date(r.createdAt).getTime() : null }));
  },

  'grill:reports:payments': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    await ensureGrillPdvSchema();
    // Vendas com várias formas (grill_sale_payments) somam por forma; vendas antigas usam o campo da venda.
    const { rows } = await grillPool.query(
      `SELECT payment_method_name, payment_type, COUNT(DISTINCT sale_id)::int as count, SUM(amount)::float as total
       FROM (
         SELECT s.id AS sale_id, sp.payment_method_name, sp.payment_type, sp.amount
         FROM grill_sales s JOIN grill_sale_payments sp ON sp.sale_id = s.id
         WHERE s.organization_slug = $1 AND s.status = 'closed' AND sp.is_on_credit = false
           AND s.created_at >= NOW() - ($2 || ' days')::interval
         UNION ALL
         SELECT s.id, s.payment_method_name, s.payment_type, s.total
         FROM grill_sales s
         WHERE s.organization_slug = $1 AND s.status = 'closed' AND s.is_on_credit = false
           AND s.created_at >= NOW() - ($2 || ' days')::interval
           AND NOT EXISTS (SELECT 1 FROM grill_sale_payments sp WHERE sp.sale_id = s.id)
       ) x
       GROUP BY payment_method_name, payment_type ORDER BY total DESC`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:reports:abc': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    const { rows } = await grillPool.query(
      `SELECT si.product_name, SUM(si.quantity * si.unit_price)::float as revenue
       FROM grill_sale_items si JOIN grill_sales s ON s.id = si.sale_id
       WHERE s.organization_slug = $1 AND s.created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY si.product_name ORDER BY revenue DESC`,
      [orgSlug, days]
    );
    const total = rows.reduce((s, r) => s + Number(r.revenue), 0) || 1;
    let cumulative = 0;
    return rows.map((r) => {
      cumulative += Number(r.revenue);
      return {
        productName: r.product_name,
        revenue: Number(r.revenue),
        cumulativePct: Math.round((cumulative / total) * 100),
      };
    });
  },

  'grill:reports:employeeFees': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    const { rows } = await grillPool.query(
      `SELECT closed_by, COUNT(*)::int as sales_count, SUM(total)::float as total
       FROM grill_sales WHERE organization_slug = $1 AND closed_by IS NOT NULL
       AND created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY closed_by ORDER BY total DESC`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:reports:cashRegister': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = 'fechado'
       ORDER BY closed_at DESC LIMIT 30`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:reports:products': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { rows } = await grillPool.query(
      `SELECT id, nome, categoria, preco, custo, estoque_atual, estoque_minimo, ativo
       FROM grill_menu_items WHERE organization_slug = $1 ORDER BY nome`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:reports:delivery': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    const { rows } = await grillPool.query(
      `SELECT status, COUNT(*)::int as count, SUM(total)::float as total
       FROM grill_delivery_orders WHERE organization_slug = $1
       AND created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY status`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:reports:salesMap': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 7;
    const { rows } = await grillPool.query(
      `SELECT EXTRACT(HOUR FROM created_at)::int as hour, EXTRACT(DOW FROM created_at)::int as dow,
       COUNT(*)::int as count, SUM(total)::float as total
       FROM grill_sales WHERE organization_slug = $1
       AND created_at >= NOW() - ($2 || ' days')::interval
       GROUP BY hour, dow ORDER BY dow, hour`,
      [orgSlug, days]
    );
    return rows;
  },

  'grill:sales:list': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const days = Math.min(Number(args?.days) || 30, 90);
    const businessDate = normalizeBusinessDate(args?.businessDate);
    const modality = args?.modality || null;
    const status = args?.status || null;
    const limit = businessDate ? 500 : Math.min(Number(args?.limit) || 100, 200);

    const params = [orgSlug, businessDate ?? days];
    let where = businessDate
      ? `s.organization_slug = $1 AND ${businessDateSql('c', 's.created_at')} = $2::date`
      : `s.organization_slug = $1 AND s.created_at >= NOW() - ($2 || ' days')::interval`;
    if (modality) {
      params.push(modality);
      where += ` AND s.modality = $${params.length}`;
    }
    if (status) {
      params.push(status);
      where += ` AND s.status = $${params.length}`;
    }
    params.push(limit);

    const { rows } = await grillPool.query(
      `SELECT s.*, c.opened_by_name AS shift_operator,
              (EXTRACT(EPOCH FROM c.opened_at) * 1000)::bigint AS shift_opened_ms
       FROM grill_sales s
       LEFT JOIN grill_caixas c ON c.id = s.caixa_id
       WHERE ${where}
       ORDER BY s.created_at DESC
       LIMIT $${params.length}`,
      params
    );
    return rows.map((r) => ({
      ...toConvex(r),
      tableNumber: r.table_number,
      comandaNumber: r.comanda_number,
      subtotal: Number(r.subtotal) || 0,
      serviceFee: Number(r.service_fee) || 0,
      discount: Number(r.discount) || 0,
      total: Number(r.total) || 0,
      createdAt: r.created_at ? new Date(r.created_at).getTime() : null,
      waiterName: r.waiter_name || null,
      paymentMethodName: r.payment_method_name || null,
      shiftId: r.caixa_id || null,
      shiftOperator: r.shift_operator || null,
      shiftOpenedAt: r.shift_opened_ms == null ? null : Number(r.shift_opened_ms),
    }));
  },

  'grill:sales:get': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const saleId = args?.saleId || args?.id;
    if (!saleId) throw new Error('saleId obrigatório');

    const saleRes = await grillPool.query(
      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2 LIMIT 1',
      [saleId, orgSlug]
    );
    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');
    const sale = saleRes.rows[0];

    const itemsRes = await grillPool.query(
      'SELECT * FROM grill_sale_items WHERE sale_id = $1 ORDER BY created_at ASC',
      [saleId]
    );

    return {
      ...toConvex(sale),
      tableNumber: sale.table_number,
      comandaNumber: sale.comanda_number,
      subtotal: Number(sale.subtotal) || 0,
      serviceFee: Number(sale.service_fee) || 0,
      discount: Number(sale.discount) || 0,
      total: Number(sale.total) || 0,
      createdAt: sale.created_at ? new Date(sale.created_at).getTime() : null,
      items: itemsRes.rows.map((i) => ({
        ...toConvex(i),
        productName: i.product_name,
        quantity: Number(i.quantity) || 1,
        unitPrice: Number(i.unit_price) || 0,
        unitCost: Number(i.unit_cost) || 0,
        menuItemId: i.menu_item_id,
      })),
    };
  },

  'grill:deliveryIntegrations:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      'SELECT * FROM grill_delivery_integrations WHERE organization_slug = $1 ORDER BY provider',
      [orgSlug]
    );
    if (rows.length === 0) {
      return [
        { provider: 'ifood', active: false, config: { webhookUrl: null, note: 'Contrato pendente — Fase 6' } },
        { provider: 'rappi', active: false, config: { webhookUrl: null, note: 'Contrato pendente — Fase 6' } },
      ];
    }
    return rows.map((r) => ({
      ...toConvex(r),
      config: typeof r.config === 'string' ? JSON.parse(r.config) : r.config,
    }));
  },
};

const COMANDA_UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Altera uma linha já enviada da comanda. `change` devolve quanto sai do total. */
async function editComandaLine(orgSlug, comandaId, lineId, itemName, change) {
  const { rows } = await grillPool.query(
    `SELECT o.id, o.items FROM grill_comanda_orders o
     JOIN grill_comandas c ON c.id = o.comanda_id
     WHERE c.id = $1 AND c.organization_slug = $2 AND c.status = 'aberta'
       AND o.status IN ('preparando','entregue')
     ORDER BY o.created_at DESC`,
    [comandaId, orgSlug]
  );
  for (const row of rows) {
    const items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
    const index = (items || []).findIndex((i) => (lineId ? i.lineId === lineId : i.nome === itemName));
    if (index === -1) continue;
    const removed = change(items, index);
    await grillPool.query('UPDATE grill_comanda_orders SET items = $1 WHERE id = $2', [JSON.stringify(items), row.id]);
    if (removed > 0) {
      await grillPool.query(
        'UPDATE grill_comandas SET current_total = GREATEST(current_total - $1, 0), updated_at = NOW() WHERE id = $2',
        [removed, comandaId]
      );
    }
    return;
  }
  throw new Error('Item não encontrado na comanda.');
}

export const grillPdvMutations = {
  ...grillCatalogMutations,
  'grill:coupons:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const c = normalizeCoupon(args);
    try {
      const { rows } = await grillPool.query(
        `INSERT INTO grill_coupons (organization_slug, code, type, value, min_order, valid_from, valid_until, max_uses, active)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING id`,
        [orgSlug, c.code, c.type, c.value, c.minOrder, c.validFrom, c.validUntil, c.maxUses, c.active]
      );
      return rows[0].id;
    } catch (err) {
      if (err?.code === '23505') throw new Error('Já existe um cupom com esse código');
      throw err;
    }
  },

  'grill:coupons:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Cupom inválido');
    const c = normalizeCoupon(args);
    try {
      const res = await grillPool.query(
        `UPDATE grill_coupons SET code = $3, type = $4, value = $5, min_order = $6,
           valid_from = $7, valid_until = $8, max_uses = $9, active = $10
         WHERE id::text = $1 AND organization_slug = $2`,
        [id, orgSlug, c.code, c.type, c.value, c.minOrder, c.validFrom, c.validUntil, c.maxUses, c.active]
      );
      if (res.rowCount === 0) throw new Error('Cupom não encontrado');
    } catch (err) {
      if (err?.code === '23505') throw new Error('Já existe um cupom com esse código');
      throw err;
    }
    return id;
  },

  // Pedidos antigos guardam só o código do cupom, então apagar não afeta o histórico.
  'grill:coupons:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Cupom inválido');
    await grillPool.query('DELETE FROM grill_coupons WHERE id::text = $1 AND organization_slug = $2', [id, orgSlug]);
    return id;
  },

  'grill:deliveryAreas:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const a = normalizeDeliveryArea(args);
    // Área removida com o mesmo nome volta a ficar ativa com os novos valores.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_delivery_areas (organization_slug, name, fee, min_order, eta_minutes)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (organization_slug, lower(name))
       DO UPDATE SET active = true, name = EXCLUDED.name, fee = EXCLUDED.fee,
                     min_order = EXCLUDED.min_order, eta_minutes = EXCLUDED.eta_minutes
       RETURNING id`,
      [orgSlug, a.name, a.fee, a.minOrder, a.etaMinutes]
    );
    return rows[0].id;
  },

  'grill:deliveryAreas:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Área inválida');
    const a = normalizeDeliveryArea(args);
    try {
      const res = await grillPool.query(
        `UPDATE grill_delivery_areas SET name = $3, fee = $4, min_order = $5, eta_minutes = $6
         WHERE id::text = $1 AND organization_slug = $2 AND active = true`,
        [id, orgSlug, a.name, a.fee, a.minOrder, a.etaMinutes]
      );
      if (res.rowCount === 0) throw new Error('Área não encontrada');
    } catch (err) {
      if (err?.code === '23505') throw new Error('Já existe uma área com esse nome');
      throw err;
    }
    return id;
  },

  'grill:deliveryAreas:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Área inválida');
    // Só desativa: o pedido guarda a taxa na própria linha.
    await grillPool.query(
      `UPDATE grill_delivery_areas SET active = false WHERE id::text = $1 AND organization_slug = $2`,
      [id, orgSlug]
    );
    return id;
  },

  // Reajuste de preços em lote (tela "Produtos - Alteração de preços"): tudo ou nada.
  'grill:menuItems:bulkPrice': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    if (!canBulkEditPrices(grillUser.role)) throw new Error('Sem permissão para alterar preços.');
    await ensureGrillPdvSchema();
    const prices = normalizeBulkPrices(args?.prices);
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      let updated = 0;
      for (const { id, preco } of prices.filter((p) => p.id)) {
        const res = await client.query(
          `UPDATE grill_menu_items SET preco = $3, updated_at = NOW()
           WHERE id::text = $1 AND organization_slug = $2`,
          [id, orgSlug, preco]
        );
        updated += res.rowCount;
      }

      // Preço de variação vive no grupo global: altera a opção e reprojeta os produtos vinculados.
      const optionChanges = prices.filter((p) => p.groupId);
      if (optionChanges.length > 0) {
        const { rows } = await client.query('SELECT * FROM grill_option_groups WHERE organization_slug = $1', [orgSlug]);
        const groups = rows.map((r) => ({
          id: r.id,
          tipo: r.tipo,
          obrigatorio: r.obrigatorio === true,
          min: Number(r.min) || 0,
          max: Number(r.max) || 0,
          ativo: r.ativo !== false,
          nome: r.nome,
          opcoes: parseOptionGroups(r.opcoes),
          produtoIds: parseOptionGroups(r.produto_ids).map(String),
        }));
        const changedGroups = applyOptionPriceChanges(groups, optionChanges);
        const affected = new Set();
        for (const g of changedGroups) {
          await client.query(
            `UPDATE grill_option_groups SET opcoes = $1::jsonb, updated_at = NOW()
             WHERE id::text = $2 AND organization_slug = $3`,
            [JSON.stringify(g.opcoes), String(g.id), orgSlug]
          );
          const idx = groups.findIndex((x) => String(x.id) === String(g.id));
          groups[idx] = { ...groups[idx], opcoes: g.opcoes };
          g.produtoIds.forEach((p) => affected.add(p));
          updated += 1;
        }
        for (const itemId of affected) {
          await client.query(
            'UPDATE grill_menu_items SET option_groups = $1::jsonb, updated_at = NOW() WHERE id::text = $2 AND organization_slug = $3',
            [JSON.stringify(buildItemProjection(groups, itemId)), itemId, orgSlug]
          );
        }
      }
      await client.query('COMMIT');
      return { updated };
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  'grill:drivers:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const name = normalizeDriverName(args?.name);
    // Se já existe um entregador removido com esse nome, ele volta a ficar ativo.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_delivery_drivers (organization_slug, name) VALUES ($1, $2)
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE SET active = true, name = EXCLUDED.name
       RETURNING id`,
      [orgSlug, name]
    );
    return rows[0].id;
  },

  'grill:drivers:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error('Entregador inválido');
    // Só desativa: pedidos antigos guardam o nome do entregador na própria linha.
    await grillPool.query(
      `UPDATE grill_delivery_drivers SET active = false WHERE id::text = $1 AND organization_slug = $2`,
      [id, orgSlug]
    );
    return id;
  },

  'grill:storeProfile:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const profile = normalizeStoreProfile(args);
    await grillPool.query(
      `INSERT INTO grill_org_settings (organization_slug, store_profile, updated_at)
       VALUES ($1, $2::jsonb, NOW())
       ON CONFLICT (organization_slug) DO UPDATE SET store_profile = $2::jsonb, updated_at = NOW()`,
      [orgSlug, JSON.stringify(profile)]
    );
    return profile;
  },

  'grill:fiscalProfile:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const profile = normalizeFiscalProfile(args);
    await grillPool.query(
      `INSERT INTO grill_org_settings (organization_slug, fiscal_profile, updated_at)
       VALUES ($1, $2::jsonb, NOW())
       ON CONFLICT (organization_slug) DO UPDATE SET fiscal_profile = $2::jsonb, updated_at = NOW()`,
      [orgSlug, JSON.stringify(profile)]
    );
    return profile;
  },

  'grill:drivers:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Entregador inválido');
    const dailyRate = normalizeMoney(args?.dailyRate ?? 0, 'Diária');
    const defaultCommission = normalizeMoney(args?.defaultCommission ?? 0, 'Comissão');
    const res = await grillPool.query(
      `UPDATE grill_delivery_drivers SET daily_rate = $3, default_commission = $4
       WHERE id::text = $1 AND organization_slug = $2`,
      [id, orgSlug, dailyRate, defaultCommission]
    );
    if (res.rowCount === 0) throw new Error('Entregador não encontrado');
    return true;
  },

  'grill:driverSettlement:setCommission': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const orderId = String(args?.orderId ?? '');
    if (!orderId) throw new Error('Pedido inválido');
    const commission = normalizeMoney(args?.commission, 'Comissão');
    const res = await grillPool.query(
      `UPDATE grill_delivery_orders SET driver_commission = $3
       WHERE id::text = $1 AND organization_slug = $2 AND status = 'entregue' AND driver_settlement_id IS NULL`,
      [orderId, orgSlug, commission]
    );
    if (res.rowCount === 0) throw new Error('Pedido não encontrado ou já acertado');
    return true;
  },

  // Lança (ou altera) a diária de um dia. Valor 0 remove a diária. Diária já acertada não muda.
  'grill:driverSettlement:setDaily': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const driver = typeof args?.driver === 'string' ? args.driver.trim() : '';
    if (!driver) throw new Error('Informe o entregador');
    const day = normalizeDay(args?.day, 'Dia da diária');
    const amount = normalizeMoney(args?.amount, 'Diária');
    if (amount === 0) {
      await grillPool.query(
        `DELETE FROM grill_driver_dailies
         WHERE organization_slug = $1 AND lower(driver_name) = lower($2) AND day = $3::date AND settlement_id IS NULL`,
        [orgSlug, driver, day]
      );
      return true;
    }
    const res = await grillPool.query(
      `INSERT INTO grill_driver_dailies (organization_slug, driver_name, day, amount) VALUES ($1, $2, $3::date, $4)
       ON CONFLICT (organization_slug, lower(driver_name), day) DO UPDATE SET amount = EXCLUDED.amount
       WHERE grill_driver_dailies.settlement_id IS NULL`,
      [orgSlug, driver, day, amount]
    );
    if (res.rowCount === 0) throw new Error('Essa diária já foi acertada');
    return true;
  },

  // Paga tudo que está pendente do entregador no período. Tudo ou nada, e não paga o mesmo item duas vezes.
  'grill:driverSettlement:settle': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const name = typeof args?.driver === 'string' ? args.driver.trim() : '';
    if (!name) throw new Error('Informe o entregador');
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) throw new Error('Abra o caixa para registrar o pagamento do acerto');

    const driverRes = await grillPool.query(
      'SELECT name, default_commission FROM grill_delivery_drivers WHERE organization_slug = $1 AND lower(name) = lower($2)',
      [orgSlug, name]
    );
    const defaultCommission = Number(driverRes.rows[0]?.default_commission) || 0;
    const settlementId = randomUUID();

    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const orders = await client.query(
        `UPDATE grill_delivery_orders o
         SET driver_settlement_id = $5, driver_commission = COALESCE(o.driver_commission, $6)
         WHERE o.organization_slug = $1 AND o.status = 'entregue' AND lower(o.driver_name) = lower($4)
           AND o.driver_settlement_id IS NULL
           AND ${DELIVERED_DAY_SQL} BETWEEN $2::date AND $3::date
         RETURNING o.driver_commission`,
        [orgSlug, from, to, name, settlementId, defaultCommission]
      );
      const dailies = await client.query(
        `UPDATE grill_driver_dailies SET settlement_id = $5
         WHERE organization_slug = $1 AND lower(driver_name) = lower($4) AND settlement_id IS NULL
           AND day BETWEEN $2::date AND $3::date
         RETURNING amount`,
        [orgSlug, from, to, name, settlementId]
      );
      const deliveriesTotal = roundMoney(orders.rows.reduce((s, r) => s + Number(r.driver_commission), 0));
      const dailiesTotal = roundMoney(dailies.rows.reduce((s, r) => s + Number(r.amount), 0));
      const total = roundMoney(deliveriesTotal + dailiesTotal);
      if (orders.rowCount + dailies.rowCount === 0 || total <= 0) {
        await client.query('ROLLBACK');
        throw new Error('Não há valor pendente para acertar neste período');
      }

      await client.query(
        `INSERT INTO grill_driver_settlements
           (id, organization_slug, driver_name, period_from, period_to, deliveries_count, deliveries_total,
            dailies_count, dailies_total, total, caixa_id, created_by)
         VALUES ($1,$2,$3,$4::date,$5::date,$6,$7,$8,$9,$10,$11,$12)`,
        [settlementId, orgSlug, name, from, to, orders.rowCount, deliveriesTotal, dailies.rowCount,
          dailiesTotal, total, caixa.id, grillUser.email]
      );
      await client.query('UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2', [total, caixa.id]);
      await client.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
         VALUES ($1,$2,'acerto_entregador',$3,$4,$5)`,
        [orgSlug, caixa.id, total, `Acerto de entregador: ${name}`, grillUser.email]
      );
      await client.query('COMMIT');
      return {
        settlementId, driver: name, deliveriesCount: orders.rowCount, deliveriesTotal,
        dailiesCount: dailies.rowCount, dailiesTotal, total,
      };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  // Paga ao garçom a taxa de serviço pendente das mesas do período. Tudo ou nada; não paga a mesma venda duas vezes.
  'grill:waiterSettlement:settle': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const { from, to } = normalizeRange(args?.from, args?.to);
    const name = typeof args?.waiter === 'string' ? args.waiter.trim() : '';
    if (!name) throw new Error('Informe o garçom');
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) throw new Error('Abra o caixa para registrar o pagamento do acerto');
    const settlementId = randomUUID();

    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const upd = await client.query(
        `UPDATE grill_sales s SET waiter_settlement_id = $5
         WHERE s.organization_slug = $1 AND s.modality = 'mesa' AND s.status = 'closed'
           AND COALESCE(s.service_fee, 0) > 0 AND s.waiter_settlement_id IS NULL
           AND ${SALE_DAY_SQL} BETWEEN $2::date AND $3::date
           AND lower(${WAITER_SQL}) = lower($4)
         RETURNING s.service_fee`,
        [orgSlug, from, to, name, settlementId]
      );
      const total = roundMoney(upd.rows.reduce((sum, r) => sum + Number(r.service_fee), 0));
      if (upd.rowCount === 0 || total <= 0) {
        throw new Error('Não há valor pendente para acertar neste período');
      }
      await client.query(
        `INSERT INTO grill_waiter_settlements
           (id, organization_slug, waiter_name, period_from, period_to, sales_count, total, caixa_id, created_by)
         VALUES ($1,$2,$3,$4::date,$5::date,$6,$7,$8,$9)`,
        [settlementId, orgSlug, name, from, to, upd.rowCount, total, caixa.id, grillUser.email]
      );
      await client.query('UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2', [total, caixa.id]);
      await client.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
         VALUES ($1,$2,'acerto_garcom',$3,$4,$5)`,
        [orgSlug, caixa.id, total, `Acerto de garçom: ${name}`, grillUser.email]
      );
      await client.query('COMMIT');
      return { settlementId, waiter: name, salesCount: upd.rowCount, total };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  'grill:financeCategories:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    let { name, type, dreGroup } = normalizeFinanceCategory(args);
    const color = normalizeCategoryColor(args?.color);
    let parentId = null;
    const rawParent = String(args?.parentId ?? '');
    if (rawParent) {
      // Subcategoria: 1 nível só, herda tipo e grupo do DRE do pai.
      const parent = await grillPool.query(
        `SELECT id, type, dre_group FROM grill_finance_categories
         WHERE id::text = $1 AND organization_slug = $2 AND active = true AND parent_id IS NULL`,
        [rawParent, orgSlug]
      );
      if (parent.rowCount === 0) throw new Error('Categoria pai não encontrada');
      parentId = parent.rows[0].id;
      type = parent.rows[0].type;
      dreGroup = parent.rows[0].dre_group;
    }
    const next = await grillPool.query(
      `SELECT COALESCE(MAX(sort_order), -1) + 1 AS n FROM grill_finance_categories
       WHERE organization_slug = $1 AND active = true AND type = $2 AND parent_id IS NOT DISTINCT FROM $3::uuid`,
      [orgSlug, type, parentId]
    );
    // Nome igual a uma categoria removida a reativa (com o tipo informado).
    const { rows } = await grillPool.query(
      `INSERT INTO grill_finance_categories (organization_slug, name, type, dre_group, color, parent_id, sort_order)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE SET active = true, type = EXCLUDED.type, name = EXCLUDED.name,
         dre_group = EXCLUDED.dre_group, color = EXCLUDED.color, parent_id = EXCLUDED.parent_id, sort_order = EXCLUDED.sort_order
       WHERE grill_finance_categories.active = false
       RETURNING id`,
      [orgSlug, name, type, dreGroup, color, parentId, next.rows[0].n]
    );
    if (rows.length === 0) throw new Error('Já existe uma categoria com esse nome');
    return rows[0].id;
  },

  // Renomear/mudar o tipo também atualiza os lançamentos antigos que usam o nome (eles guardam o nome).
  'grill:financeCategories:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Categoria inválida');
    let { name, type, dreGroup } = normalizeFinanceCategory(args);
    // Cor ausente = mantém a atual; string vazia = limpa.
    const colorGiven = args?.color !== undefined && args?.color !== null;
    const color = colorGiven ? normalizeCategoryColor(args.color) : null;
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const cur = await client.query(
        'SELECT name, parent_id FROM grill_finance_categories WHERE id::text = $1 AND organization_slug = $2 AND active = true FOR UPDATE',
        [id, orgSlug]
      );
      if (cur.rowCount === 0) throw new Error('Categoria não encontrada');
      if (cur.rows[0].parent_id) {
        // Subcategoria sempre acompanha o tipo e o grupo do DRE do pai.
        const parent = await client.query(
          'SELECT type, dre_group FROM grill_finance_categories WHERE id = $1 AND organization_slug = $2',
          [cur.rows[0].parent_id, orgSlug]
        );
        if (parent.rowCount > 0) { type = parent.rows[0].type; dreGroup = parent.rows[0].dre_group; }
      }
      const dup = await client.query(
        `SELECT 1 FROM grill_finance_categories
         WHERE organization_slug = $1 AND lower(name) = lower($2) AND id::text <> $3`,
        [orgSlug, name, id]
      );
      if (dup.rowCount > 0) throw new Error('Já existe uma categoria com esse nome');
      await client.query(
        `UPDATE grill_finance_categories SET name = $3, type = $4, dre_group = $5,
           color = CASE WHEN $6::boolean THEN $7 ELSE color END
         WHERE id::text = $1 AND organization_slug = $2`,
        [id, orgSlug, name, type, dreGroup, colorGiven, color]
      );
      // Mudou tipo/grupo do pai: as subcategorias acompanham.
      await client.query(
        'UPDATE grill_finance_categories SET type = $3, dre_group = $4 WHERE parent_id::text = $1 AND organization_slug = $2',
        [id, orgSlug, type, dreGroup]
      );
      if (cur.rows[0].name !== name) {
        // grill_transactions nasce fora do bootstrap: se a tabela não existir, só pula a propagação.
        await client.query('SAVEPOINT rename_tx');
        try {
          await client.query(
            'UPDATE grill_transactions SET category = $3 WHERE organization_slug = $1 AND category = $2',
            [orgSlug, cur.rows[0].name, name]
          );
        } catch (e) {
          if (e?.code !== '42P01') throw e;
          await client.query('ROLLBACK TO SAVEPOINT rename_tx');
        }
      }
      await client.query('COMMIT');
      return true;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  // Só desativa: lançamentos antigos continuam com o nome da categoria.
  'grill:financeCategories:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Categoria inválida');
    // Apagar o pai também desativa as subcategorias.
    await grillPool.query(
      `UPDATE grill_finance_categories SET active = false
       WHERE organization_slug = $2 AND (id::text = $1 OR parent_id::text = $1)`,
      [id, orgSlug]
    );
    return id;
  },

  'grill:suppliers:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const s = normalizeSupplier(args);
    // Nome igual ao de um fornecedor removido o reativa com os dados informados.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_suppliers (organization_slug, name, document, contact, phone, email, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE SET
         active = true, name = EXCLUDED.name, document = EXCLUDED.document, contact = EXCLUDED.contact,
         phone = EXCLUDED.phone, email = EXCLUDED.email, notes = EXCLUDED.notes
       WHERE grill_suppliers.active = false
       RETURNING id`,
      [orgSlug, s.name, s.document, s.contact, s.phone, s.email, s.notes]
    );
    if (rows.length === 0) throw new Error('Já existe um fornecedor com esse nome');
    return rows[0].id;
  },

  'grill:suppliers:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Fornecedor inválido');
    const s = normalizeSupplier(args);
    const dup = await grillPool.query(
      'SELECT 1 FROM grill_suppliers WHERE organization_slug = $1 AND lower(name) = lower($2) AND id::text <> $3',
      [orgSlug, s.name, id]
    );
    if (dup.rowCount > 0) throw new Error('Já existe um fornecedor com esse nome');
    const res = await grillPool.query(
      `UPDATE grill_suppliers SET name = $3, document = $4, contact = $5, phone = $6, email = $7, notes = $8
       WHERE id::text = $1 AND organization_slug = $2 AND active = true`,
      [id, orgSlug, s.name, s.document, s.contact, s.phone, s.email, s.notes]
    );
    if (res.rowCount === 0) throw new Error('Fornecedor não encontrado');
    return true;
  },

  // Só desativa: contas e notas de entrada futuras guardam o vínculo.
  'grill:suppliers:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Fornecedor inválido');
    await grillPool.query(
      'UPDATE grill_suppliers SET active = false WHERE id::text = $1 AND organization_slug = $2',
      [id, orgSlug]
    );
    return id;
  },

  'grill:bankAccounts:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const a = normalizeBankAccount(args);
    // Nome igual ao de uma conta removida a reativa.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_bank_accounts (organization_slug, name, icon) VALUES ($1,$2,$3)
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE SET active = true, name = EXCLUDED.name, icon = EXCLUDED.icon
       WHERE grill_bank_accounts.active = false
       RETURNING id`,
      [orgSlug, a.name, a.icon]
    );
    if (rows.length === 0) throw new Error('Já existe uma conta com esse nome');
    return rows[0].id;
  },

  'grill:bankAccounts:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Conta inválida');
    const a = normalizeBankAccount(args);
    const dup = await grillPool.query(
      'SELECT 1 FROM grill_bank_accounts WHERE organization_slug = $1 AND lower(name) = lower($2) AND id::text <> $3',
      [orgSlug, a.name, id]
    );
    if (dup.rowCount > 0) throw new Error('Já existe uma conta com esse nome');
    const res = await grillPool.query(
      'UPDATE grill_bank_accounts SET name = $3, icon = $4 WHERE id::text = $1 AND organization_slug = $2 AND active = true',
      [id, orgSlug, a.name, a.icon]
    );
    if (res.rowCount === 0) throw new Error('Conta não encontrada');
    return true;
  },

  // Só desativa; a conta padrão (Cofre) não pode ser apagada.
  'grill:bankAccounts:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Conta inválida');
    const res = await grillPool.query(
      'UPDATE grill_bank_accounts SET active = false WHERE id::text = $1 AND organization_slug = $2 AND is_default = false',
      [id, orgSlug]
    );
    if (res.rowCount === 0) throw new Error('Conta não encontrada ou não pode ser apagada');
    return id;
  },

  'grill:payables:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const p = normalizePayable(args);
    const supplier = await resolvePayableSupplier(grillPool, orgSlug, p.supplierId);
    const { rows } = await grillPool.query(
      `INSERT INTO grill_accounts_payable
         (organization_slug, supplier_id, supplier_name, description, category, amount, due_date, notes, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7::date,$8,$9) RETURNING id`,
      [orgSlug, supplier.id, supplier.name, p.description, p.category || null, p.amount, p.dueDate, p.notes || null, grillUser.email]
    );
    return rows[0].id;
  },

  // Conta já paga (total ou parcial) não muda: o histórico do caixa depende do valor.
  'grill:payables:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Conta inválida');
    const p = normalizePayable(args);
    const supplier = await resolvePayableSupplier(grillPool, orgSlug, p.supplierId);
    const res = await grillPool.query(
      `UPDATE grill_accounts_payable
       SET supplier_id = $3, supplier_name = $4, description = $5, category = $6, amount = $7, due_date = $8::date, notes = $9
       WHERE id::text = $1 AND organization_slug = $2 AND amount_paid = 0`,
      [id, orgSlug, supplier.id, supplier.name, p.description, p.category || null, p.amount, p.dueDate, p.notes || null]
    );
    if (res.rowCount === 0) throw new Error('Conta não encontrada ou já tem pagamento');
    return true;
  },

  'grill:payables:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Conta inválida');
    const res = await grillPool.query(
      'DELETE FROM grill_accounts_payable WHERE id::text = $1 AND organization_slug = $2 AND amount_paid = 0',
      [id, orgSlug]
    );
    if (res.rowCount === 0) throw new Error('Conta não encontrada ou já tem pagamento');
    return id;
  },

  // Paga (parte de) uma conta. fromCaixa=true tira o valor de um caixa aberto (caixaId, ou o do operador), sempre com a data de hoje.
  // fromCaixa=false registra o pagamento em paidOn, saindo da conta bankAccountId se informada. Sem fromCaixa vale true (PDV).
  'grill:payables:pay': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Conta inválida');
    const fromCaixa = args?.fromCaixa !== false;
    const today = brazilToday();
    const paidOn = fromCaixa ? today : normalizePaymentDay(args?.paidOn, today);
    const paymentMethod = String(args?.paymentMethod ?? '').trim().slice(0, 40) || null;

    let caixa = null;
    if (fromCaixa) {
      caixa = args?.caixaId
        ? (await listOpenCaixas(orgSlug)).find((c) => String(c.id) === String(args.caixaId))
        : await getOpenCaixa(orgSlug, grillUser.email);
      if (!caixa) throw new Error('Abra o caixa para pagar com o dinheiro do caixa');
    }

    let bankAccountId = null;
    if (!fromCaixa && args?.bankAccountId) {
      const bank = await grillPool.query(
        'SELECT id FROM grill_bank_accounts WHERE id::text = $1 AND organization_slug = $2 AND active = true',
        [String(args.bankAccountId), orgSlug]
      );
      if (bank.rowCount === 0) throw new Error('Conta bancária não encontrada');
      bankAccountId = bank.rows[0].id;
    }

    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const cur = await client.query(
        'SELECT id, description, supplier_name, amount, amount_paid FROM grill_accounts_payable WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE',
        [id, orgSlug]
      );
      if (cur.rowCount === 0) throw new Error('Conta não encontrada');
      const row = cur.rows[0];
      const value = validatePayment(row, args?.amount);
      const paid = roundMoney(Number(row.amount_paid) + value);
      await client.query(
        `INSERT INTO grill_payable_payments
           (organization_slug, payable_id, amount, paid_on, method, payment_method, bank_account_id, caixa_id, created_by)
         VALUES ($1,$2,$3,$4::date,$5,$6,$7,$8,$9)`,
        [orgSlug, row.id, value, paidOn, fromCaixa ? 'caixa' : bankAccountId ? 'banco' : 'outro',
          paymentMethod, bankAccountId, caixa?.id ?? null, grillUser.email]
      );
      await setPayablePaid(client, row.id, paid);
      if (fromCaixa) {
        const upd = await client.query(
          "UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2 AND status = 'aberto'", [value, caixa.id]);
        if (upd.rowCount === 0) throw new Error('Este caixa já foi fechado');
        await client.query(
          `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
           VALUES ($1,$2,'pagamento_conta',$3,$4,$5)`,
          [orgSlug, caixa.id, value, `Conta a pagar: ${row.supplier_name ? row.supplier_name + ' - ' : ''}${row.description}`, grillUser.email]
        );
      }
      await client.query('COMMIT');
      return { paid, remaining: roundMoney(Number(row.amount) - paid) };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  // Estorna um pagamento. Se saiu do caixa, o dinheiro volta como suprimento: no mesmo caixa se ainda
  // estiver aberto (senão no caixa aberto de quem estorna), para não mexer em fechamento já feito.
  'grill:payables:reversePayment': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const paymentId = String(args?.paymentId ?? '');
    if (!paymentId) throw new Error('Pagamento inválido');
    const fallback = await getOpenCaixa(orgSlug, grillUser.email);

    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      // Mesma ordem de trava do pagamento: primeiro a conta, depois o pagamento.
      const cur = await client.query(
        `SELECT p.id, p.description, p.amount_paid FROM grill_accounts_payable p
         WHERE p.organization_slug = $2
           AND p.id = (SELECT payable_id FROM grill_payable_payments WHERE id::text = $1 AND organization_slug = $2)
         FOR UPDATE`,
        [paymentId, orgSlug]
      );
      if (cur.rowCount === 0) throw new Error('Pagamento não encontrado');
      const row = cur.rows[0];
      const done = await client.query(
        `UPDATE grill_payable_payments SET reversed_at = NOW(), reversed_by = $3
         WHERE id::text = $1 AND organization_slug = $2 AND reversed_at IS NULL
         RETURNING amount, method, caixa_id`,
        [paymentId, orgSlug, grillUser.email]
      );
      if (done.rowCount === 0) throw new Error('Este pagamento já foi estornado');
      const payment = done.rows[0];
      await setPayablePaid(client, row.id, Math.max(0, roundMoney(Number(row.amount_paid) - Number(payment.amount))));
      if (payment.method === 'caixa') {
        let target = null;
        for (const caixaId of [payment.caixa_id, fallback?.id]) {
          if (!caixaId) continue;
          const upd = await client.query(
            "UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2 AND organization_slug = $3 AND status = 'aberto'",
            [payment.amount, caixaId, orgSlug]
          );
          if (upd.rowCount > 0) { target = caixaId; break; }
        }
        if (!target) throw new Error('Abra o caixa para receber de volta o dinheiro do estorno');
        await client.query(
          `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
           VALUES ($1,$2,'suprimento',$3,$4,$5)`,
          [orgSlug, target, payment.amount, `Estorno de conta a pagar: ${row.description}`, grillUser.email]
        );
      }
      await client.query('COMMIT');
      return true;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  'grill:ledger:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    await ensureLedgerColumns();
    const e = normalizeLedgerEntry(args);
    await assertLedgerRefs(orgSlug, e);
    // Data informada vira 15:00 (evita virar o dia por fuso); sem data, agora.
    // Sem due_date a linha seria "legada = paga": por isso o vencimento sempre é gravado.
    const { rows } = await grillPool.query(
      `INSERT INTO grill_transactions
         (id, organization_slug, type, amount, description, category, date, due_date, paid_at, bank_account_id, payment_method, supplier_name)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, COALESCE($6::date + time '15:00', NOW()),
               COALESCE($7::date, ((COALESCE($6::date + time '15:00', NOW())) - interval '3 hours')::date),
               CASE WHEN $8::boolean THEN COALESCE($9::date + time '15:00', NOW()) END, $10, $11, $12)
       RETURNING id`,
      [orgSlug, e.type, e.amount, e.description, e.category || null, e.date, e.dueDate, e.paid, e.paidDate,
        e.bankAccountId, e.paymentMethod || null, e.supplierName || null]
    );
    return rows[0].id;
  },

  // Transferência entre contas: despesa na origem + receita no destino, as duas pagas, ligadas por transfer_id.
  'grill:ledger:transfer': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    await ensureLedgerColumns();
    const t = normalizeLedgerTransfer(args);
    const accs = await grillPool.query(
      `SELECT id::text AS id, name FROM grill_bank_accounts
       WHERE organization_slug = $1 AND active = true AND id::text = ANY($2::text[])`,
      [orgSlug, [t.fromAccountId, t.toAccountId]]
    );
    const from = accs.rows.find((a) => a.id === t.fromAccountId);
    const to = accs.rows.find((a) => a.id === t.toAccountId);
    if (!from || !to) throw new Error('Conta bancária não encontrada');
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const tid = (await client.query('SELECT uuid_generate_v4() AS id')).rows[0].id;
      const insert = (type, accountId, description) => client.query(
        `INSERT INTO grill_transactions
           (id, organization_slug, type, amount, description, date, due_date, paid_at, bank_account_id, payment_method, transfer_id)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, COALESCE($5::date + time '15:00', NOW()),
                 ((COALESCE($5::date + time '15:00', NOW())) - interval '3 hours')::date,
                 COALESCE($5::date + time '15:00', NOW()), $6, 'Transferência', $7)`,
        [orgSlug, type, t.amount, description, t.date, accountId, tid]
      );
      await insert('expense', from.id, t.description || `Transferência para ${to.name}`);
      await insert('income', to.id, t.description || `Transferência de ${from.name}`);
      await client.query('COMMIT');
      return tid;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  'grill:ledger:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    await ensureLedgerColumns();
    const id = String(args?.id ?? '').trim();
    if (!id) throw new Error('Lançamento inválido');
    const e = normalizeLedgerEntry(args);
    await assertLedgerRefs(orgSlug, e);
    const res = await grillPool.query(
      `UPDATE grill_transactions SET
         type = $3, amount = $4, description = $5, category = $6,
         date = COALESCE($7::date + time '15:00', date),
         due_date = COALESCE($8::date, due_date, (date - interval '3 hours')::date),
         paid_at = CASE WHEN $9::boolean THEN COALESCE($10::date + time '15:00', paid_at, NOW()) ELSE NULL END,
         bank_account_id = $11, payment_method = $12, supplier_name = $13
       WHERE id::text = $1 AND organization_slug = $2 AND transfer_id IS NULL`,
      [id, orgSlug, e.type, e.amount, e.description, e.category || null, e.date, e.dueDate, e.paid, e.paidDate,
        e.bankAccountId, e.paymentMethod || null, e.supplierName || null]
    );
    if (res.rowCount === 0) throw new Error('Lançamento não encontrado');
    return id;
  },

  // Marca como pago (movimenta o saldo da conta escolhida) ou desfaz o pagamento.
  'grill:ledger:setPaid': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    await ensureLedgerColumns();
    const p = normalizeLedgerPayment(args);
    if (p.bankAccountId) await assertLedgerRefs(orgSlug, { bankAccountId: p.bankAccountId });
    // Garante due_date antes de despagar: sem ele a linha voltaria a ser "legada = paga".
    const res = await grillPool.query(
      `UPDATE grill_transactions SET
         due_date = COALESCE(due_date, (date - interval '3 hours')::date),
         paid_at = CASE WHEN $3::boolean THEN COALESCE($4::date + time '15:00', NOW()) ELSE NULL END,
         bank_account_id = CASE WHEN $3::boolean THEN $5 ELSE bank_account_id END,
         payment_method = CASE WHEN $3::boolean THEN $6 ELSE payment_method END
       WHERE id::text = $1 AND organization_slug = $2 AND transfer_id IS NULL`,
      [p.id, orgSlug, p.paid, p.paidDate, p.bankAccountId, p.paymentMethod || null]
    );
    if (res.rowCount === 0) throw new Error('Lançamento não encontrado');
    return p.id;
  },

  'grill:ledger:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Lançamento inválido');
    await ensureLedgerColumns();
    // Transferência tem duas pernas: apagar uma apaga a outra.
    const res = await grillPool.query(
      `DELETE FROM grill_transactions WHERE organization_slug = $2 AND (id::text = $1
         OR (transfer_id IS NOT NULL AND transfer_id = (SELECT transfer_id FROM grill_transactions WHERE id::text = $1 AND organization_slug = $2)))`,
      [id, orgSlug]
    );
    if (res.rowCount === 0) throw new Error('Lançamento não encontrado');
    return id;
  },

  'grill:paymentMethods:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    if (!id) throw new Error('Forma de pagamento inválida');
    const m = normalizePaymentMethod(args);
    const dup = await grillPool.query(
      'SELECT 1 FROM grill_payment_methods WHERE organization_slug = $1 AND lower(name) = lower($2) AND active = true AND id::text <> $3',
      [orgSlug, m.name, id]
    );
    if (m.active && dup.rowCount > 0) throw new Error('Já existe uma forma de pagamento ativa com este nome');
    if (m.bankAccountId) await assertBankAccount(orgSlug, m.bankAccountId);
    // Campos ausentes (cliente antigo) mantêm o valor gravado.
    const res = await grillPool.query(
      `UPDATE grill_payment_methods SET name = $3, type = $4, active = $5,
         fee_percent = COALESCE($6::numeric, fee_percent),
         receive_days = COALESCE($7::int, receive_days),
         bank_account_id = CASE WHEN $8::boolean THEN $9::uuid ELSE bank_account_id END,
         allows_change = COALESCE($10::boolean, allows_change)
       WHERE id::text = $1 AND organization_slug = $2`,
      [id, orgSlug, m.name, m.type, m.active, m.feePercent ?? null, m.receiveDays ?? null,
        m.bankAccountId !== undefined, m.bankAccountId ?? null, m.allowsChange ?? null]
    );
    if (res.rowCount === 0) throw new Error('Forma de pagamento não encontrada');
    return true;
  },

  // Grava a ordem de exibição (a do PDV) pela posição na lista de ids.
  'grill:paymentMethods:reorder': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const ids = normalizeOrder(args?.ids);
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      for (let i = 0; i < ids.length; i += 1) {
        await client.query(
          'UPDATE grill_payment_methods SET sort_order = $3 WHERE id::text = $1 AND organization_slug = $2',
          [ids[i], orgSlug, i]
        );
      }
      await client.query('COMMIT');
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
    return true;
  },

  'grill:ingredientGroups:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const g = normalizeIngredientGroup(args);
    try {
      await assertValidParent(await loadIngredientGroupTree(orgSlug), null, g.parentId);
      const { rows } = await grillPool.query(
        'INSERT INTO grill_ingredient_groups (organization_slug, name, parent_id, composes_cmv) VALUES ($1,$2,$3,$4) RETURNING id',
        [orgSlug, g.name, g.parentId, g.composesCmv]);
      return rows[0].id;
    } catch (e) {
      if (e?.code === '23505') throw new Error('Já existe um grupo com este nome');
      throw e;
    }
  },

  'grill:ingredientGroups:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const g = normalizeIngredientGroup(args);
    try {
      await assertValidParent(await loadIngredientGroupTree(orgSlug), String(args?.id ?? ''), g.parentId);
      const res = await grillPool.query(
        'UPDATE grill_ingredient_groups SET name = $3, parent_id = $4, composes_cmv = $5 WHERE id::text = $1 AND organization_slug = $2',
        [String(args?.id ?? ''), orgSlug, g.name, g.parentId, g.composesCmv]);
      if (res.rowCount === 0) throw new Error('Grupo não encontrado');
    } catch (e) {
      if (e?.code === '23505') throw new Error('Já existe um grupo com este nome');
      throw e;
    }
    return true;
  },

  'grill:ingredientGroups:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    const kids = await grillPool.query(
      'SELECT 1 FROM grill_ingredient_groups WHERE parent_id::text = $1 AND organization_slug = $2 LIMIT 1', [id, orgSlug]);
    if (kids.rowCount > 0) throw new Error('O grupo tem subgrupos. Apague ou mova os subgrupos antes');
    const used = await grillPool.query(
      'SELECT 1 FROM grill_ingredients WHERE group_id::text = $1 AND organization_slug = $2 AND active = true LIMIT 1', [id, orgSlug]);
    if (used.rowCount > 0) throw new Error('O grupo tem ingredientes. Mude-os de grupo antes de apagar');
    const res = await grillPool.query('DELETE FROM grill_ingredient_groups WHERE id::text = $1 AND organization_slug = $2', [id, orgSlug]);
    if (res.rowCount === 0) throw new Error('Grupo não encontrado');
    return id;
  },

  'grill:ingredients:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const i = normalizeIngredient(args);
    await assertIngredientGroup(orgSlug, i.groupId);
    await assertIngredientSupplier(orgSlug, i.supplierId);
    try {
      const { rows } = await grillPool.query(
        `INSERT INTO grill_ingredients (organization_slug, group_id, name, unit, min_stock, cost, supplier_id)
         VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id`,
        [orgSlug, i.groupId, i.name, i.unit, i.minStock, i.cost, i.supplierId]);
      return rows[0].id;
    } catch (e) {
      if (e?.code === '23505') throw new Error('Já existe um ingrediente com este nome');
      throw e;
    }
  },

  // Estoque não muda aqui: só por movimentação (grill:ingredients:adjust).
  'grill:ingredients:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const i = normalizeIngredient(args);
    await assertIngredientGroup(orgSlug, i.groupId);
    await assertIngredientSupplier(orgSlug, i.supplierId);
    try {
      const res = await grillPool.query(
        `UPDATE grill_ingredients SET group_id = $3, name = $4, unit = $5, min_stock = $6, cost = $7, supplier_id = $8
         WHERE id::text = $1 AND organization_slug = $2 AND active = true`,
        [String(args?.id ?? ''), orgSlug, i.groupId, i.name, i.unit, i.minStock, i.cost, i.supplierId]);
      if (res.rowCount === 0) throw new Error('Ingrediente não encontrado');
    } catch (e) {
      if (e?.code === '23505') throw new Error('Já existe um ingrediente com este nome');
      throw e;
    }
    return true;
  },

  // Desativa (o histórico de movimentações continua apontando para ele).
  'grill:ingredients:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const res = await grillPool.query(
      'UPDATE grill_ingredients SET active = false WHERE id::text = $1 AND organization_slug = $2 AND active = true',
      [String(args?.id ?? ''), orgSlug]);
    if (res.rowCount === 0) throw new Error('Ingrediente não encontrado');
    return true;
  },

  // Entrada, saída ou ajuste (novo saldo) com registro na movimentação.
  'grill:ingredients:adjust': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = String(args?.id ?? '');
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const cur = await client.query(
        'SELECT id, current_stock FROM grill_ingredients WHERE id::text = $1 AND organization_slug = $2 AND active = true FOR UPDATE',
        [id, orgSlug]);
      if (cur.rowCount === 0) throw new Error('Ingrediente não encontrado');
      const m = stockDelta(cur.rows[0].current_stock, args);
      await client.query('UPDATE grill_ingredients SET current_stock = $2 WHERE id = $1', [cur.rows[0].id, m.balance]);
      await client.query(
        `INSERT INTO grill_stock_movements (organization_slug, ingredient_id, movement_type, quantity, notes, created_by)
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [orgSlug, cur.rows[0].id, m.mode, m.delta, m.notes || null, grillUser.email]);
      await client.query('COMMIT');
      return { balance: m.balance };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  // Substitui a ficha técnica do produto. Com ingredientes, grava o custo calculado em grill_menu_items.custo.
  'grill:recipes:save': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const recipe = normalizeRecipe(args);
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const item = await client.query(
        'SELECT id FROM grill_menu_items WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE', [recipe.menuItemId, orgSlug]);
      if (item.rowCount === 0) throw new Error('Produto não encontrado');
      let cost = 0;
      if (recipe.items.length > 0) {
        const ids = recipe.items.map((i) => i.ingredientId);
        const ing = await client.query(
          'SELECT id::text AS id, cost FROM grill_ingredients WHERE organization_slug = $1 AND active = true AND id::text = ANY($2::text[])',
          [orgSlug, ids]);
        if (ing.rowCount !== ids.length) throw new Error('Há ingrediente inexistente ou removido na ficha');
        const costById = new Map(ing.rows.map((r) => [r.id, Number(r.cost) || 0]));
        cost = recipeCost(recipe.items.map((i) => ({ quantity: i.quantity, unitCost: costById.get(i.ingredientId) })));
      }
      await client.query('DELETE FROM grill_recipes WHERE menu_item_id = $1 AND organization_slug = $2', [item.rows[0].id, orgSlug]);
      for (const i of recipe.items) {
        await client.query(
          'INSERT INTO grill_recipes (organization_slug, menu_item_id, ingredient_id, quantity) VALUES ($1,$2,$3,$4)',
          [orgSlug, item.rows[0].id, i.ingredientId, i.quantity]);
      }
      if (recipe.items.length > 0) {
        await client.query('UPDATE grill_menu_items SET custo = $2, updated_at = NOW() WHERE id = $1', [item.rows[0].id, cost]);
      }
      await client.query('COMMIT');
      return { cost };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  // Lança a nota: soma ao estoque, recalcula o custo médio de cada ingrediente e registra as movimentações.
  'grill:stockEntries:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const e = normalizeEntry(args);
    const supplier = await resolvePayableSupplier(grillPool, orgSlug, e.supplierId);
    if (e.number) {
      const dup = await grillPool.query(
        `SELECT 1 FROM grill_stock_entries WHERE organization_slug = $1 AND lower(number) = lower($2) AND status = 'lancada'
         AND supplier_id IS NOT DISTINCT FROM $3::uuid`,
        [orgSlug, e.number, supplier.id]);
      if (dup.rowCount > 0) throw new Error('Esta nota já foi lançada para este fornecedor');
    }
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const entryId = await applyStockEntry(client, orgSlug, grillUser.email, e, supplier);
      await client.query('COMMIT');
      return entryId;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  // Cancela a nota: tira do estoque o que entrou (se ainda houver saldo). O custo médio não volta ao valor anterior.
  'grill:stockEntries:cancel': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const head = await client.query(
        'SELECT id, number, status FROM grill_stock_entries WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE',
        [String(args?.id ?? ''), orgSlug]);
      if (head.rowCount === 0) throw new Error('Nota não encontrada');
      if (head.rows[0].status !== 'lancada') throw new Error('Esta nota já foi cancelada');
      const items = await client.query('SELECT ingredient_id, quantity FROM grill_stock_entry_items WHERE entry_id = $1', [head.rows[0].id]);
      for (const it of items.rows) {
        const cur = await client.query('SELECT id, name, current_stock FROM grill_ingredients WHERE id = $1 FOR UPDATE', [it.ingredient_id]);
        if (cur.rowCount === 0) continue; // ingrediente apagado do banco: nada a reverter
        if (Number(cur.rows[0].current_stock) < Number(it.quantity)) {
          throw new Error(`Não dá para cancelar: o estoque de ${cur.rows[0].name} já foi usado`);
        }
        await client.query('UPDATE grill_ingredients SET current_stock = current_stock - $2 WHERE id = $1', [it.ingredient_id, it.quantity]);
        await client.query(
          `INSERT INTO grill_stock_movements (organization_slug, ingredient_id, movement_type, quantity, notes, created_by)
           VALUES ($1,$2,'saida',$3,$4,$5)`,
          [orgSlug, it.ingredient_id, -Number(it.quantity), `Cancelamento da nota${head.rows[0].number ? ' ' + head.rows[0].number : ''}`, grillUser.email]);
      }
      await client.query("UPDATE grill_stock_entries SET status = 'cancelada', cancelled_at = NOW() WHERE id = $1", [head.rows[0].id]);
      await client.query('COMMIT');
      return true;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  // Cria a ordem (rascunho) ou, com id, substitui uma ordem ainda em rascunho.
  'grill:purchaseOrders:save': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const o = normalizePurchaseOrder(args);
    const supplier = await resolvePayableSupplier(grillPool, orgSlug, o.supplierId);
    if (!supplier.id) throw new Error('Fornecedor não encontrado');
    const editId = args?.id ? String(args.id) : null;
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const ing = await client.query(
        'SELECT 1 FROM grill_ingredients WHERE organization_slug = $1 AND active = true AND id::text = ANY($2::text[])',
        [orgSlug, o.items.map((i) => i.ingredientId)]);
      if (ing.rowCount !== o.items.length) throw new Error('Há ingrediente inexistente ou removido na ordem');
      let orderId;
      if (editId) {
        const cur = await client.query(
          'SELECT id, status FROM grill_purchase_orders WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE', [editId, orgSlug]);
        if (cur.rowCount === 0) throw new Error('Ordem de compra não encontrada');
        if (cur.rows[0].status !== 'rascunho') throw new Error('Só é possível editar uma ordem em rascunho');
        orderId = cur.rows[0].id;
        await client.query(
          `UPDATE grill_purchase_orders SET supplier_id = $2, supplier_name = $3, expected_date = $4::date, notes = $5, total = $6 WHERE id = $1`,
          [orderId, supplier.id, supplier.name, o.expectedDate, o.notes || null, o.total]);
        await client.query('DELETE FROM grill_purchase_order_items WHERE order_id = $1', [orderId]);
      } else {
        await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', [`grill_po_${orgSlug}`]);
        const next = await client.query(
          'SELECT COALESCE(MAX(order_number), 0) + 1 AS n FROM grill_purchase_orders WHERE organization_slug = $1', [orgSlug]);
        const head = await client.query(
          `INSERT INTO grill_purchase_orders (organization_slug, order_number, supplier_id, supplier_name, expected_date, notes, total, created_by)
           VALUES ($1,$2,$3,$4,$5::date,$6,$7,$8) RETURNING id`,
          [orgSlug, next.rows[0].n, supplier.id, supplier.name, o.expectedDate, o.notes || null, o.total, grillUser.email]);
        orderId = head.rows[0].id;
      }
      for (const it of o.items) {
        await client.query(
          'INSERT INTO grill_purchase_order_items (order_id, ingredient_id, quantity, unit_cost) VALUES ($1,$2,$3,$4)',
          [orderId, it.ingredientId, it.quantity, it.unitCost]);
      }
      await client.query('COMMIT');
      return orderId;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  'grill:purchaseOrders:send': async (req, args) => changePurchaseOrderStatus(req, args, 'enviada'),
  'grill:purchaseOrders:cancel': async (req, args) => changePurchaseOrderStatus(req, args, 'cancelada'),

  // Recebe a ordem inteira: gera a nota de entrada (estoque e custo médio) e marca a ordem como recebida.
  'grill:purchaseOrders:receive': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      const cur = await client.query(
        'SELECT * FROM grill_purchase_orders WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE', [String(args?.id ?? ''), orgSlug]);
      if (cur.rowCount === 0) throw new Error('Ordem de compra não encontrada');
      const order = cur.rows[0];
      assertTransition(order.status, 'recebida');
      const items = await client.query('SELECT ingredient_id, quantity, unit_cost FROM grill_purchase_order_items WHERE order_id = $1', [order.id]);
      const e = entryFromOrder(order, items.rows, brazilToday());
      e.total = entryTotal(e.items);
      const entryId = await applyStockEntry(client, orgSlug, grillUser.email, e, { id: order.supplier_id, name: order.supplier_name });
      await client.query("UPDATE grill_purchase_orders SET status = 'recebida', received_at = NOW(), entry_id = $2 WHERE id = $1", [order.id, entryId]);
      await client.query('COMMIT');
      return entryId;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  },

  // Apaga um turno fechado (de teste) com as vendas dele. Só administrador; fica cópia no banco.
  'grill:caixa:delete': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const client = await grillPool.connect();
    try {
      return await deleteClosedCaixa(client, { orgSlug, caixaId: args?.id, deletedBy: grillUser.email });
    } finally {
      client.release();
    }
  },

  'grill:config:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    // Administrador muda tudo. Quem só tem "Cadastro de mesas" muda as mesas; o resto fica como está.
    const isAdmin = isStoreAdminRole(grillUser.role);
    if (!isAdmin) {
      const { rows } = await pool.query(
        'SELECT grill_permissions FROM auth_users WHERE LOWER(email) = LOWER($1) LIMIT 1',
        [grillUser.email]
      );
      if (!parseStoredPermissions(rows[0]?.grill_permissions)?.includes('MesasCadastro')) {
        const err = new Error('Sem permissão para alterar o cadastro da loja.');
        err.statusCode = 403;
        throw err;
      }
    }
    const serviceFeePercent = isAdmin ? parseServiceFeePercent(args.serviceFeePercent) : null;
    const serviceFeeEnabled = isAdmin && typeof args.serviceFeeEnabled === 'boolean' ? args.serviceFeeEnabled : null;
    const deliveryEnabled = isAdmin && typeof args.deliveryEnabled === 'boolean' ? args.deliveryEnabled : null;
    const tableNumbers = normalizeTableNumbers(args.tableNumbers);
    if (tableNumbers) await assertNoBusyTableRemoved(orgSlug, tableNumbers);
    await grillPool.query(
      `INSERT INTO grill_org_settings (organization_slug, service_fee_percent, service_fee_enabled, delivery_enabled, table_numbers, updated_at)
       VALUES ($1, COALESCE($2::numeric, 10), COALESCE($3::boolean, true), COALESCE($4::boolean, true), $5::jsonb, NOW())
       ON CONFLICT (organization_slug) DO UPDATE SET
         service_fee_percent = COALESCE($2::numeric, grill_org_settings.service_fee_percent),
         service_fee_enabled = COALESCE($3::boolean, grill_org_settings.service_fee_enabled),
         delivery_enabled = COALESCE($4::boolean, grill_org_settings.delivery_enabled),
         table_numbers = COALESCE($5::jsonb, grill_org_settings.table_numbers),
         updated_at = NOW()`,
      [orgSlug, serviceFeePercent, serviceFeeEnabled, deliveryEnabled,
        tableNumbers ? JSON.stringify(tableNumbers) : null]
    );
    return { success: true };
  },

  'grill:paymentMethods:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    const m = normalizePaymentMethod(args);
    const dup = await grillPool.query(
      'SELECT 1 FROM grill_payment_methods WHERE organization_slug = $1 AND lower(name) = lower($2) AND active = true',
      [orgSlug, m.name]
    );
    if (dup.rowCount > 0) throw new Error('Já existe uma forma de pagamento ativa com este nome');
    await ensureGrillPdvSchema();
    if (m.bankAccountId) await assertBankAccount(orgSlug, m.bankAccountId);
    const res = await grillPool.query(
      `INSERT INTO grill_payment_methods (organization_slug, name, type, sort_order, fee_percent, receive_days, bank_account_id, allows_change)
       VALUES ($1,$2,$3, COALESCE((SELECT MAX(sort_order) + 1 FROM grill_payment_methods WHERE organization_slug = $1), 0),
               COALESCE($4::numeric, 0), COALESCE($5::int, 0), $6::uuid, $7::boolean)
       RETURNING id`,
      [orgSlug, m.name, m.type, m.feePercent ?? null, m.receiveDays ?? null, m.bankAccountId ?? null, m.allowsChange ?? null]
    );
    return res.rows[0].id;
  },

  'grill:paymentMethods:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await grillPool.query(
      'UPDATE grill_payment_methods SET active = false WHERE id = $1 AND organization_slug = $2',
      [args.id, orgSlug]
    );
    return true;
  },

  'grill:sectors:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const res = await grillPool.query(
      'INSERT INTO grill_sectors (organization_slug, name) VALUES ($1,$2) RETURNING id',
      [orgSlug, args.name]
    );
    return res.rows[0].id;
  },

  'grill:sectors:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await grillPool.query(
      'UPDATE grill_sectors SET active = false WHERE id = $1 AND organization_slug = $2',
      [args.id, orgSlug]
    );
    return true;
  },

  'grill:customers:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const c = normalizeCustomerInput(args);
    const res = await grillPool.query(
      `INSERT INTO grill_customers (organization_slug, name, phone, email, address, notes, addresses, document)
       VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8) RETURNING id`,
      [orgSlug, c.name, c.phone, c.email, c.address, c.notes, JSON.stringify(c.addresses), c.document]
    );
    return res.rows[0].id;
  },

  'grill:customers:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const id = args?.id;
    if (!id) throw new Error('Cliente não informado.');
    const c = normalizeCustomerInput(args);
    const res = await grillPool.query(
      `UPDATE grill_customers
       SET name=$1, phone=$2, email=$3, address=$4, notes=$5, addresses=$6::jsonb, document=$7, updated_at=NOW()
       WHERE id=$8 AND organization_slug=$9`,
      [c.name, c.phone, c.email, c.address, c.notes, JSON.stringify(c.addresses), c.document, id, orgSlug]
    );
    if (res.rowCount === 0) throw new Error('Cliente não encontrado.');
    return id;
  },

  'grill:customers:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await grillPool.query(
      'UPDATE grill_customers SET active = false WHERE id = $1 AND organization_slug = $2',
      [args.id, orgSlug]
    );
    return true;
  },

  'grill:requestBill': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { tableNumber } = args;
    await grillPool.query(
      `UPDATE grill_tables SET status = 'fechando', updated_at = NOW()
       WHERE organization_slug = $1 AND table_number = $2`,
      [orgSlug, tableNumber]
    );
    return true;
  },

  // ── Pagamento parcial / dividido de mesa ─────────────────────────────────────
  'grill:addTablePayment': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);

    const payment = normalizeTablePayment(args);
    const { items, subtotal, tableId } = await collectTableItems(orgSlug, args.tableNumber);
    if (!tableId) throw new Error('Mesa não encontrada');
    if (items.length === 0) throw new Error('A mesa não tem itens para pagar.');

    const partials = await listTablePaymentRows(tableId);
    const { balance } = computeTableBalance({
      subtotal,
      serviceFee: args.serviceFee,
      discount: args.discount,
      payments: partials,
    });
    assertPaymentFitsBalance(payment.amount, balance);

    if (payment.customerId) {
      const customer = await grillPool.query(
        'SELECT 1 FROM grill_customers WHERE id = $1 AND organization_slug = $2',
        [payment.customerId, orgSlug]
      );
      if (customer.rows.length === 0) throw new Error('Cliente não encontrado.');
    }
    const discount = await resolveDiscount(grillUser, partials, args);

    const ins = await grillPool.query(
      `INSERT INTO grill_table_payments
         (organization_slug, table_id, table_number, payment_method_id, payment_method_name,
          payment_type, is_on_credit, amount, allocations, created_by,
          customer_id, discount, discount_reason, discount_by, surcharge, service_override)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb,$10,$11,$12,$13,$14,$15,$16) RETURNING id`,
      [
        orgSlug, tableId, args.tableNumber, payment.paymentMethodId, payment.paymentMethodName,
        payment.paymentType, payment.isOnCredit, payment.amount,
        JSON.stringify(payment.allocations), grillUser.email || null,
        payment.customerId || null, Number(args.discount) || 0, discount.reason, discount.by,
        Number(args.surcharge) || 0, args.serviceOverride == null ? null : Number(args.serviceOverride) || 0,
      ]
    );
    // Mesa com pagamento em andamento aparece como "Em pagamento".
    await grillPool.query(
      `UPDATE grill_tables SET status = 'fechando', updated_at = NOW(), version = COALESCE(version, 0) + 1
       WHERE id = $1 AND status = 'ocupada'`,
      [tableId]
    );

    const after = computeTableBalance({
      subtotal,
      serviceFee: args.serviceFee,
      discount: args.discount,
      payments: [...partials, { amount: payment.amount }],
    });
    return { id: ins.rows[0].id, paid: after.paid, balance: after.balance, total: after.total };
  },

  'grill:removeTablePayment': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    if (!args?.paymentId) throw new Error('Informe o pagamento.');
    const res = await grillPool.query(
      `DELETE FROM grill_table_payments WHERE id = $1 AND organization_slug = $2 RETURNING id`,
      [args.paymentId, orgSlug]
    );
    if (res.rows.length === 0) throw new Error('Pagamento não encontrado.');
    return true;
  },

  'grill:setTableInfo': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const ident = typeof args.ident === 'string' && args.ident.trim() ? args.ident.trim().slice(0, 120) : null;
    const guests = Math.min(99, Math.max(0, Math.floor(Number(args.guestCount) || 0)));
    const res = await grillPool.query(
      `UPDATE grill_tables SET ident = $3, guest_count = $4, updated_at = NOW(),
         version = COALESCE(version, 0) + 1
       WHERE organization_slug = $1 AND table_number = $2 RETURNING id`,
      [orgSlug, args.tableNumber, ident, guests]
    );
    if (res.rows.length === 0) throw new Error('Mesa não encontrada');
    return true;
  },

  'grill:comandas:open': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { customerName, customerId } = args;

    // O app abre a comanda offline com um id próprio e já lança itens nele: o servidor precisa usar o mesmo.
    const localId = COMANDA_UUID_RE.test(args.localComandaId || '') ? args.localComandaId : null;
    if (localId) {
      const existing = await grillPool.query(
        'SELECT * FROM grill_comandas WHERE id = $1 AND organization_slug = $2',
        [localId, orgSlug]
      );
      if (existing.rows.length > 0) return toConvex(existing.rows[0]);
    }

    const tableNumber = Number(args.tableNumber) || null;
    if (tableNumber) {
      const table = await grillPool.query(
        'SELECT 1 FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [orgSlug, tableNumber]
      );
      if (table.rows.length === 0) throw new Error('Mesa não encontrada');
    }

    // Duas aberturas ao mesmo tempo disputam o número: o UNIQUE recusa e tentamos o próximo.
    for (let attempt = 1; ; attempt += 1) {
      try {
        const res = await grillPool.query(
          `INSERT INTO grill_comandas
             (id, organization_slug, comanda_number, status, customer_id, customer_name, table_number, opened_by)
           SELECT COALESCE($1::uuid, uuid_generate_v4()), $2::varchar, COALESCE(MAX(comanda_number), 0) + 1,
                  'aberta', $3::uuid, $4::varchar, $5::int, $6::varchar
             FROM grill_comandas WHERE organization_slug = $2::varchar
           RETURNING *`,
          [localId, orgSlug, customerId || null, customerName || null, tableNumber, grillUser.email]
        );
        return toConvex(res.rows[0]);
      } catch (err) {
        if (err.code !== '23505' || attempt >= 5) throw err;
      }
    }
  },

  'grill:comandas:removeOrderItem': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { comandaId, lineId, itemName } = args;

    await editComandaLine(orgSlug, comandaId, lineId, itemName, (items, index) => {
      const item = items[index];
      const qty = Number(item.qtd ?? item.quantidade) || 1;
      if (qty > 1) {
        item.qtd = qty - 1;
        item.quantidade = qty - 1;
      } else {
        items.splice(index, 1);
      }
      return Number(item.preco) || 0;
    });
    return true;
  },

  'grill:comandas:setOrderItemNote': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { comandaId, lineId } = args;
    if (!lineId) throw new Error('Item sem identificador: remova e lance novamente para editar.');
    const note = typeof args.note === 'string' && args.note.trim() ? args.note.trim().slice(0, 300) : null;

    await editComandaLine(orgSlug, comandaId, lineId, null, (items, index) => {
      if (note) items[index].observacao = note;
      else delete items[index].observacao;
      return 0;
    });
    return true;
  },

  'grill:comandas:addItems': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { comandaId, items } = args;

    const comRes = await grillPool.query(
      'SELECT * FROM grill_comandas WHERE id = $1 AND organization_slug = $2 AND status = $3',
      [comandaId, orgSlug, 'aberta']
    );
    if (comRes.rows.length === 0) throw new Error('Comanda não encontrada');

    await grillPool.query(
      `INSERT INTO grill_comanda_orders (comanda_id, items, status, created_at)
       VALUES ($1,$2,'preparando', COALESCE(NOW() - $3::double precision * INTERVAL '1 millisecond', NOW()))`,
      [comandaId, JSON.stringify(items), offlineAgeMs()]
    );
    const total = items.reduce((s, i) => s + (i.preco * i.qtd), 0);
    await grillPool.query(
      'UPDATE grill_comandas SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2',
      [total, comandaId]
    );
    return true;
  },

  'grill:comandas:close': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const {
      comandaId, paymentMethodId, paymentMethodName, paymentType,
      serviceFee, discount, isOnCredit, customerId,
    } = args;

    // Reserva a comanda antes de gravar a venda: receber duas vezes duplicaria o caixa.
    const comRes = await grillPool.query(
      `UPDATE grill_comandas SET status = 'fechada', updated_at = NOW()
       WHERE id = $1 AND organization_slug = $2 AND status = 'aberta' RETURNING *`,
      [comandaId, orgSlug]
    );
    if (comRes.rows.length === 0) throw new Error('Comanda não encontrada ou já recebida.');
    const comanda = comRes.rows[0];

    const ordersRes = await grillPool.query(
      `SELECT items FROM grill_comanda_orders WHERE comanda_id = $1 AND status IN ('preparando','entregue')`,
      [comandaId]
    );
    const items = [];
    for (const row of ordersRes.rows) {
      const parsed = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
      for (const item of parsed || []) {
        items.push({
          menuItemId: item.id || item.menuItemId || null,
          productName: item.nome,
          quantity: item.qtd || 1,
          unitPrice: Number(item.preco) || 0,
          unitCost: Number(item.custo) || 0,
          observation: item.observacao || null,
          options: item.opcoes,
        });
      }
    }

    const subtotal = items.reduce((s, i) => s + i.unitPrice * i.quantity, 0);
    const fee = Number(serviceFee) || 0;
    const disc = Number(discount) || 0;
    const total = subtotal + fee - disc;
    const isCredit = isOnCredit || paymentType === 'credit_account';

    let saleId;
    try {
      saleId = await recordSaleAndCaixa({
        orgSlug,
        modality: 'comanda',
        referenceId: String(comanda.comanda_number),
        comandaNumber: comanda.comanda_number,
        customerId: customerId || comanda.customer_id,
        items,
        subtotal,
        serviceFee: fee,
        discount: disc,
        total,
        paymentMethodId,
        paymentMethodName,
        paymentType,
        isOnCredit: isCredit,
        closedBy: grillUser.email,
      });
    } catch (err) {
      await grillPool.query(`UPDATE grill_comandas SET status = 'aberta' WHERE id = $1`, [comandaId]);
      throw err;
    }

    await grillPool.query(
      `UPDATE grill_comanda_orders SET status = 'pago' WHERE comanda_id = $1`,
      [comandaId]
    );
    await grillPool.query(
      `UPDATE grill_comandas SET current_total = 0, updated_at = NOW() WHERE id = $1`,
      [comandaId]
    );
    return { saleId, total };
  },

  'grill:counterSale:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const {
      items, paymentMethodId, paymentMethodName, paymentType,
      discount, isOnCredit, customerId,
    } = args;

    const normalized = (items || []).map((item) => ({
      menuItemId: item.id || item.menuItemId || null,
      productName: item.nome,
      quantity: item.qtd || 1,
      unitPrice: Number(item.preco) || 0,
      unitCost: Number(item.custo) || 0,
      observation: item.observacao || null,
      options: item.opcoes,
    }));

    const subtotal = normalized.reduce((s, i) => s + i.unitPrice * i.quantity, 0);
    const disc = Number(discount) || 0;
    const total = subtotal - disc;
    const isCredit = isOnCredit || paymentType === 'credit_account';

    const saleId = await recordSaleAndCaixa({
      orgSlug,
      modality: 'balcao',
      items: normalized,
      subtotal,
      serviceFee: 0,
      discount: disc,
      total,
      paymentMethodId,
      paymentMethodName,
      paymentType,
      isOnCredit: isCredit,
      customerId,
      closedBy: grillUser.email,
    });

    return { saleId, total };
  },

  'grill:caixa:sangria': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { amount, description } = args;
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) throw new Error('Nenhum caixa aberto');

    await grillPool.query(
      'UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2',
      [amount, caixa.id]
    );
    await grillPool.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by, created_at)
       VALUES ($1,$2,'sangria',$3,$4,$5, COALESCE(NOW() - $6::double precision * INTERVAL '1 millisecond', NOW()))`,
      [orgSlug, caixa.id, amount, description || 'Sangria', offlineOperator() || grillUser.email, offlineAgeMs()]
    );
    return true;
  },

  // Move dinheiro do caixa do operador para outra frente aberta, tudo ou nada.
  'grill:caixa:transfer': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const toId = String(args?.toCaixaId ?? '');
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(toId)) {
      throw new Error('Escolha a frente de caixa de destino.');
    }
    const description = String(args?.description ?? '').trim().slice(0, 200);

    const client = await grillPool.connect();
    try {
      await client.query('BEGIN');
      // Trava origem e destino na mesma ordem (por id) para não travar duas transferências cruzadas.
      const own = await getOpenCaixa(orgSlug, grillUser.email);
      if (!own) throw new Error('Nenhum caixa aberto');
      const ids = [String(own.id), toId].sort();
      const locked = await client.query(
        'SELECT * FROM grill_caixas WHERE id = ANY($1::uuid[]) AND organization_slug = $2 ORDER BY id FOR UPDATE',
        [ids, orgSlug]
      );
      const from = locked.rows.find((r) => String(r.id) === String(own.id));
      const to = locked.rows.find((r) => String(r.id) === toId);
      const amount = assertTransferAllowed({ amount: args?.amount, from, to, orgSlug });

      await client.query('UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2', [amount, from.id]);
      await client.query('UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2', [amount, to.id]);
      const toLabel = to.opened_by || 'outra frente';
      const fromLabel = from.opened_by || 'outra frente';
      await client.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by, related_caixa_id)
         VALUES ($1,$2,'transferencia_saida',$3,$4,$5,$6)`,
        [orgSlug, from.id, amount, `Transferência para ${toLabel}${description ? `: ${description}` : ''}`, grillUser.email, to.id]
      );
      await client.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by, related_caixa_id)
         VALUES ($1,$2,'transferencia_entrada',$3,$4,$5,$6)`,
        [orgSlug, to.id, amount, `Transferência de ${fromLabel}${description ? `: ${description}` : ''}`, grillUser.email, from.id]
      );
      await client.query('COMMIT');
      return { amount, fromCaixaId: String(from.id), toCaixaId: String(to.id) };
    } catch (e) {
      await client.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      client.release();
    }
  },

  'grill:caixa:suprimento': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { amount, description } = args;
    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (!caixa) throw new Error('Nenhum caixa aberto');

    await grillPool.query(
      'UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2',
      [amount, caixa.id]
    );
    await grillPool.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by, created_at)
       VALUES ($1,$2,'suprimento',$3,$4,$5, COALESCE(NOW() - $6::double precision * INTERVAL '1 millisecond', NOW()))`,
      [orgSlug, caixa.id, amount, description || 'Suprimento', offlineOperator() || grillUser.email, offlineAgeMs()]
    );
    return true;
  },

  'grill:delivery:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    await requireOpenCaixa(orgSlug, grillUser.email);
    let order = normalizeDeliveryCreate(args);
    assertDeliveryAllowed(order.orderType, (await getOrgSettings(orgSlug)).delivery_enabled);

    // Cupom: o servidor decide o desconto (o app só manda o código) e reserva um uso antes de criar o pedido.
    let reservedCouponId = null;
    const couponCode = typeof args?.couponCode === 'string' ? args.couponCode.trim() : '';
    if (couponCode) {
      const coupon = await findCoupon(orgSlug, couponCode);
      const amount = couponDiscount(coupon, order.subtotal);
      const reserved = await grillPool.query(
        `UPDATE grill_coupons SET used_count = used_count + 1
         WHERE id = $1 AND (max_uses IS NULL OR used_count < max_uses) RETURNING id`,
        [coupon.id]
      );
      if (reserved.rowCount === 0) throw new Error('Este cupom já atingiu o limite de usos');
      reservedCouponId = coupon.id;
      order = applyCouponToOrder(order, normalizeCouponCode(couponCode), amount);
    }

    // order_number é sequencial por organização. Duas criações simultâneas podem calcular o mesmo
    // número: o índice único recusa a segunda (23505) e ela tenta de novo com o próximo.
    for (let attempt = 0; attempt < 4; attempt += 1) {
      try {
        const res = await grillPool.query(
          `INSERT INTO grill_delivery_orders (
            organization_slug, customer_id, customer_name, customer_phone, address,
            items, delivery_fee, subtotal, total, driver_name, notes, status,
            order_type, comanda_id, payment_method_id, payment_method_name, payment_type, change_for,
            sales_channel_id, sales_channel_name, external_order_number,
            surcharge, discount, delivery_notes, coupon_code, order_number, id
          ) VALUES (
            $1::varchar,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,'preparando',$12,$13,$14,$15,$16,$17,$18,$19,$20,
            $21,$22,$23,$24,
            (SELECT COALESCE(MAX(order_number), 0) + 1 FROM grill_delivery_orders WHERE organization_slug = $1::varchar),
            COALESCE($25::uuid, uuid_generate_v4())
          ) RETURNING id, order_number`,
          [
            orgSlug, order.customerId, order.customerName, order.customerPhone, order.address,
            JSON.stringify(order.items), order.deliveryFee, order.subtotal, order.total,
            order.driverName, order.notes, order.orderType, order.comandaId,
            order.paymentMethodId, order.paymentMethodName, order.paymentType, order.changeFor,
            order.salesChannelId, order.salesChannelName, order.externalOrderNumber,
            order.surcharge, order.discount, order.deliveryNotes, order.couponCode ?? null,
            // O PDV offline cria o pedido com id próprio para poder avançá-lo antes de sincronizar.
            MUTATION_ID_RE.test(args?.localOrderId || '') ? args.localOrderId : null,
          ]
        );
        return res.rows[0].id;
      } catch (err) {
        if (err?.code !== '23505' || attempt === 3) {
          // Pedido não foi criado: devolve o uso reservado do cupom.
          if (reservedCouponId) {
            await grillPool
              .query('UPDATE grill_coupons SET used_count = GREATEST(used_count - 1, 0) WHERE id = $1', [reservedCouponId])
              .catch(() => {});
          }
          throw err;
        }
      }
    }
    return null;
  },

  'grill:delivery:updateStatus': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    // `id` é aceito como alias: o PDV desktop antigo mandava { id, status } e a mudança era ignorada.
    const orderId = args.orderId ?? args.id;
    const status = normalizeDeliveryStatus(args.status);
    const driverName = typeof args.driverName === 'string' && args.driverName.trim()
      ? args.driverName.trim()
      : null;
    if (!orderId) throw new Error('Informe o pedido');

    const currentRes = await grillPool.query(
      'SELECT * FROM grill_delivery_orders WHERE id = $1 AND organization_slug = $2',
      [orderId, orgSlug]
    );
    if (currentRes.rows.length === 0) throw new Error('Pedido não encontrado');
    const order = currentRes.rows[0];

    if (!canTransitionDeliveryStatus(order.status, status)) {
      throw new Error(`Pedido já está ${order.status} e não pode mudar para ${status}`);
    }
    // Reenvio da mesma mudança (fila offline reprocessada): não repete a venda nem o caixa.
    if (order.status === status) return status === 'entregue' ? { saleId: order.sale_id } : true;

    if (status === 'entregue') {
      await requireOpenCaixa(orgSlug, grillUser.email);
      // Forma escolhida na entrega; sem ela, a que foi gravada ao lançar o pedido.
      const { paymentMethodId, paymentMethodName, paymentType } = resolveDeliveryPayment(order, args);
      const parsed = typeof order.items === 'string' ? JSON.parse(order.items) : order.items;
      const items = (parsed || []).map((item) => ({
        menuItemId: item.id || null,
        productName: item.nome,
        quantity: item.qtd || 1,
        unitPrice: Number(item.preco) || 0,
        unitCost: Number(item.custo) || 0,
        observation: item.observacao || null,
        options: item.opcoes,
      }));

      const saleId = await recordSaleAndCaixa({
        orgSlug,
        modality: saleModalityFor(order.order_type),
        referenceId: orderId,
        customerId: order.customer_id,
        items,
        subtotal: Number(order.subtotal),
        serviceFee: Number(order.delivery_fee) + Number(order.surcharge || 0),
        discount: Number(order.discount || 0),
        total: Number(order.total),
        paymentMethodId,
        paymentMethodName,
        paymentType,
        isOnCredit: paymentType === 'credit_account',
        closedBy: grillUser.email,
      });

      await grillPool.query(
        `UPDATE grill_delivery_orders
         SET status = $1, sale_id = $2, payment_method_name = $3,
             driver_name = COALESCE($4, driver_name), updated_at = NOW()
         WHERE id = $5`,
        [status, saleId, paymentMethodName || null, driverName, orderId]
      );
      return { saleId };
    }

    await grillPool.query(
      `UPDATE grill_delivery_orders
       SET status = $1, driver_name = COALESCE($2, driver_name), updated_at = NOW()
       WHERE id = $3 AND organization_slug = $4`,
      [status, driverName, orderId, orgSlug]
    );
    return true;
  },

  'grill:accountsReceivable:pay': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await requireOpenCaixa(orgSlug, grillUser.email);
    const { id, amount, paymentMethodName } = args;

    const row = await grillPool.query(
      'SELECT * FROM grill_accounts_receivable WHERE id = $1 AND organization_slug = $2',
      [id, orgSlug]
    );
    if (row.rows.length === 0) throw new Error('Conta não encontrada');
    const acc = row.rows[0];
    const paid = Number(acc.amount_paid) + Number(amount);
    const status = paid >= Number(acc.amount) ? 'paid' : 'open';

    // O tipo vem do cadastro: forma em dinheiro com outro nome ("Espécie") também entra na gaveta.
    // PDV antigo não manda a forma: continua contando como dinheiro.
    const { rows: [method] } = await grillPool.query(
      `SELECT name, type FROM grill_payment_methods
       WHERE organization_slug = $1 AND (id::text = $2 OR lower(name) = lower($3))
       ORDER BY (id::text = $2) DESC, active DESC LIMIT 1`,
      [orgSlug, String(args.paymentMethodId ?? ''), String(paymentMethodName ?? '')]
    );
    const paymentType = method?.type ?? args.paymentType;

    await grillPool.query(
      `UPDATE grill_accounts_receivable SET amount_paid = $1, status = $2,
       paid_at = CASE WHEN $2 = 'paid' THEN NOW() ELSE paid_at END WHERE id = $3`,
      [paid, status, id]
    );

    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    if (caixa) {
      if (isCashPayment({ paymentType, paymentMethodName })) {
        await grillPool.query(
          'UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2',
          [amount, caixa.id]
        );
      }
      await grillPool.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
         VALUES ($1,$2,'recebimento',$3,$4,$5)`,
        [orgSlug, caixa.id, amount, `Quitação fiado - ${paymentMethodName || 'pagamento'}`, grillUser.email]
      );
    }
    return true;
  },

  'grill:cancelSale': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    const { saleId, reason, refundCaixa } = args;
    await ensureGrillPdvSchema();

    const saleRes = await grillPool.query(
      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2',
      [saleId, orgSlug]
    );
    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');
    const sale = saleRes.rows[0];

    // Marca antes de estornar: de dois pedidos para a mesma venda, só um passa daqui.
    const claimed = await grillPool.query(
      `UPDATE grill_sales SET status = 'cancelled' WHERE id = $1 AND status IS DISTINCT FROM 'cancelled' RETURNING id`,
      [saleId]
    );
    if (claimed.rows.length === 0) throw new Error('Essa venda já foi cancelada.');

    await grillPool.query(
      `INSERT INTO grill_sale_cancellations (organization_slug, sale_id, cancelled_by, reason, amount)
       VALUES ($1,$2,$3,$4,$5)`,
      [orgSlug, saleId, grillUser.email, reason, sale.total]
    );
    await returnSaleStock(grillPool, orgSlug, saleId);

    if (refundCaixa && sale.caixa_id && !sale.is_on_credit) {
      const paid = await grillPool.query('SELECT * FROM grill_sale_payments WHERE sale_id = $1', [saleId]);
      await grillPool.query(
        'UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2',
        [cashPortion(sale, paid.rows), sale.caixa_id]
      );
      await grillPool.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by)
         VALUES ($1,$2,'estorno',$3,$4,$5,$6)`,
        [orgSlug, sale.caixa_id, sale.total, reason, saleId, grillUser.email]
      );
    }
    return true;
  },

  'grill:sales:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    assertCashier(grillUser);
    await ensureGrillPdvSchema();
    const saleId = args?.saleId || args?.id;
    if (!saleId) throw new Error('saleId obrigatório');

    const saleRes = await grillPool.query(
      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2 LIMIT 1',
      [saleId, orgSlug]
    );
    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');
    const sale = saleRes.rows[0];
    if (sale.status === 'cancelled') throw new Error('Venda cancelada não pode ser editada');

    const items = Array.isArray(args?.items) ? args.items : null;
    let subtotal = Number(sale.subtotal) || 0;

    if (items) {
      await ensureGrillPdvSchema();
      // Venda anterior ao controle de baixa: não mexe no estoque para não baixar duas vezes.
      const untracked = await grillPool.query(
        'SELECT 1 FROM grill_sale_items WHERE sale_id = $1 AND menu_item_id IS NOT NULL AND stock_deducted IS NULL LIMIT 1',
        [saleId]
      );
      const tracksStock = untracked.rows.length === 0;
      await returnSaleStock(grillPool, orgSlug, saleId);
      await grillPool.query('DELETE FROM grill_sale_items WHERE sale_id = $1', [saleId]);
      subtotal = 0;
      for (const item of items) {
        const qty = Math.max(1, Number(item.quantity ?? item.qtd) || 1);
        const unitPrice = Number(item.unitPrice ?? item.preco) || 0;
        const productName = item.productName || item.nome || 'Item';
        subtotal += qty * unitPrice;
        const menuItemId = item.menuItemId || item.id || null;
        const itemRes = await grillPool.query(
          `INSERT INTO grill_sale_items (sale_id, menu_item_id, product_name, quantity, unit_price, unit_cost, observation, options)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8::jsonb) RETURNING id`,
          [
            saleId,
            menuItemId,
            productName,
            qty,
            unitPrice,
            Number(item.unitCost ?? item.custo) || 0,
            item.observation || item.observacao || null,
            JSON.stringify(normalizeChosenOptions(item.opcoes ?? item.options)),
          ]
        );
        if (tracksStock && menuItemId) {
          await deductSaleItemStock(grillPool, orgSlug, itemRes.rows[0].id, menuItemId, qty);
        }
      }
    }

    const serviceFee = args?.serviceFee != null ? Number(args.serviceFee) || 0 : Number(sale.service_fee) || 0;
    const discount = args?.discount != null ? Number(args.discount) || 0 : Number(sale.discount) || 0;
    const total = Math.max(0, subtotal + serviceFee - discount);
    const oldTotal = Number(sale.total) || 0;

    const paymentMethodId = args?.paymentMethodId !== undefined ? args.paymentMethodId : sale.payment_method_id;
    const paymentMethodName = args?.paymentMethodName !== undefined ? args.paymentMethodName : sale.payment_method_name;
    const paymentType = args?.paymentType !== undefined ? args.paymentType : sale.payment_type;
    const notes = args?.notes !== undefined ? args.notes : sale.notes;
    const isOnCredit = args?.isOnCredit != null
      ? !!args.isOnCredit
      : (paymentType === 'credit_account' || !!sale.is_on_credit);

    await grillPool.query(
      `UPDATE grill_sales SET
         subtotal = $1,
         service_fee = $2,
         discount = $3,
         total = $4,
         payment_method_id = $5,
         payment_method_name = $6,
         payment_type = $7,
         is_on_credit = $8,
         notes = $9
       WHERE id = $10`,
      [
        subtotal,
        serviceFee,
        discount,
        total,
        paymentMethodId || null,
        paymentMethodName || null,
        paymentType || null,
        isOnCredit,
        notes || null,
        saleId,
      ]
    );

    const delta = total - oldTotal;
    if (sale.caixa_id) {
      // Gaveta: diferença entre o dinheiro de antes e o de depois (inclui troca de forma de pagamento).
      const paid = (await grillPool.query('SELECT * FROM grill_sale_payments WHERE sale_id = $1', [saleId])).rows;
      const before = cashPortion(sale, paid);
      const after = paid.length > 0
        ? (before > 0 ? before + delta : 0)
        : cashPortion({ paymentType, paymentMethodName, isOnCredit, total });
      if (after !== before) {
        await grillPool.query(
          'UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2',
          [after - before, sale.caixa_id]
        );
      }
    }
    if (delta !== 0 && sale.caixa_id && !sale.is_on_credit && !isOnCredit) {
      await grillPool.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by)
         VALUES ($1,$2,$3,$4,$5,$6,$7)`,
        [
          orgSlug,
          sale.caixa_id,
          delta >= 0 ? 'ajuste_venda' : 'estorno',
          Math.abs(delta),
          `Ajuste venda ${sale.modality || ''}`.trim(),
          saleId,
          grillUser.email,
        ]
      );
    }

    return { success: true, saleId, total, subtotal, serviceFee, discount };
  },

  'grill:stock:adjust': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { menuItemId, quantity, movementType, notes } = args;

    await grillPool.query(
      `UPDATE grill_menu_items SET estoque_atual = estoque_atual + $1, updated_at = NOW()
       WHERE id = $2 AND organization_slug = $3`,
      [quantity, menuItemId, orgSlug]
    );
    await grillPool.query(
      `INSERT INTO grill_stock_movements (organization_slug, menu_item_id, movement_type, quantity, notes, created_by)
       VALUES ($1,$2,$3,$4,$5,$6)`,
      [orgSlug, menuItemId, movementType || 'ajuste', quantity, notes || null, grillUser.email]
    );
    return true;
  },
};

export async function closeTableWithSale(grillUser, args) {
  const orgSlug = requireOrg(grillUser);
  assertCashier(grillUser);
  const caixa = await requireOpenCaixa(orgSlug, grillUser.email);

  // Venda, pagamentos e mesa mudam juntos: qualquer falha desfaz tudo.
  const client = await grillPool.connect();
  try {
    await client.query('BEGIN');
    const result = await closeTableInTransaction(client, caixa, orgSlug, grillUser, args);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

async function closeTableInTransaction(client, caixa, orgSlug, grillUser, args) {
  const {
    tableNumber, paymentMethodId, paymentMethodName, paymentType,
    serviceFee, discount, isOnCredit, customerId, notes, expectedPaid,
  } = args;

  // FOR UPDATE: um segundo fechamento da mesma mesa espera e encontra a conta já encerrada.
  const tableMeta = await client.query(
    `SELECT id, waiter_name, status FROM grill_tables
     WHERE organization_slug = $1 AND table_number = $2 LIMIT 1 FOR UPDATE`,
    [orgSlug, tableNumber]
  );
  if (tableMeta.rows.length === 0) throw new Error('Mesa não encontrada');
  const { items, subtotal, tableId } = await collectTableItems(orgSlug, tableNumber, client);
  if (!tableId) throw new Error('Mesa não encontrada');
  if (tableMeta.rows[0].status === 'livre' && items.length === 0) throw new Error('Esta mesa já foi fechada.');
  const waiterName = (tableMeta.rows[0].waiter_name || '').trim();
  if (!waiterName) {
    throw new Error('Defina o garçom da mesa antes de finalizar');
  }

  const fee = Number(serviceFee) || 0;
  const disc = Number(discount) || 0;

  // Pagamentos parciais da mesa + (se sobrar saldo) o pagamento final informado no fechamento.
  const partials = await listTablePaymentRows(tableId, client);
  const finalPayment = { paymentMethodId, paymentMethodName, paymentType, isOnCredit };
  assertExpectedPaid({
    expectedPaid,
    partials,
    total: computeTableBalance({ subtotal, serviceFee: fee, discount: disc }).total,
    finalPayment,
  });
  const settlement = settleTableClose({ subtotal, serviceFee: fee, discount: disc, partials, finalPayment });
  const total = settlement.total;
  const discountAuthor = await resolveDiscount(grillUser, partials, args);

  const saleId = await recordSaleAndCaixa({
    orgSlug,
    modality: 'mesa',
    referenceId: String(tableNumber),
    tableNumber,
    customerId,
    items,
    subtotal,
    serviceFee: fee,
    discount: disc,
    total,
    payments: settlement.payments,
    closedBy: grillUser.email,
    discountReason: discountAuthor.reason,
    discountBy: discountAuthor.by,
    notes: notes || `Garçom: ${waiterName}`,
    waiterName,
    db: client,
    openCaixa: caixa,
  });

  // Apaga só os pagamentos que entraram na venda; se algum sumiu no meio, desfaz tudo.
  const removed = await client.query(
    'DELETE FROM grill_table_payments WHERE id = ANY($1::uuid[])',
    [partials.map((p) => p.id)]
  );
  if (removed.rowCount !== partials.length) {
    throw new Error('Os pagamentos da mesa mudaram. Volte e abra o fechamento de novo.');
  }
  await client.query(
    `UPDATE grill_orders SET status = 'pago' WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
    [tableId]
  );
  await client.query(
    `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL,
       guest_count = 0, ident = NULL, updated_at = NOW()
     WHERE organization_slug = $1 AND table_number = $2`,
    [orgSlug, tableNumber]
  );
  await client.query(
    `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
     WHERE organization_slug = $1 AND status::text = $2`,
    [orgSlug, 'agrupada_' + tableNumber]
  );

  return { saleId, total };
}

// Por forma de pagamento: vendas com várias formas somam cada uma; vendas antigas usam a da venda.
async function queryCaixaPaymentTotals(caixaId) {
  return grillPool.query(
    `SELECT payment_method_name, payment_type, SUM(amount)::float as total
     FROM (
       SELECT sp.payment_method_name, sp.payment_type, sp.amount
       FROM grill_sales s JOIN grill_sale_payments sp ON sp.sale_id = s.id
       WHERE s.caixa_id = $1 AND s.status = 'closed'
       UNION ALL
       SELECT s.payment_method_name, s.payment_type, s.total
       FROM grill_sales s
       WHERE s.caixa_id = $1 AND s.status = 'closed'
         AND NOT EXISTS (SELECT 1 FROM grill_sale_payments sp WHERE sp.sale_id = s.id)
     ) x GROUP BY payment_method_name, payment_type`,
    [caixaId]
  );
}

// Conferência do fechamento: o que o sistema espera em cada forma de pagamento.
export async function buildCaixaClosingPreview(caixa) {
  const paymentsRes = await queryCaixaPaymentTotals(caixa.id);
  return {
    caixaId: caixa.id,
    openedAt: caixa.opened_at ? new Date(caixa.opened_at).getTime() : null,
    openedBy: caixa.opened_by || null,
    initialBalance: Number(caixa.initial_balance),
    // Dinheiro esperado = saldo do caixa (abertura + vendas em dinheiro + reforços - retiradas).
    cashExpected: Number(caixa.current_balance),
    byPayment: paymentsRes.rows.map((r) => ({
      method: r.payment_method_name,
      type: r.payment_type,
      total: Number(r.total),
    })),
  };
}

export async function closeCaixaWithSummary(grillUser, args) {
  const orgSlug = requireOrg(grillUser);
  const { id } = args;
  const closingNotes = String(args.notes ?? '').trim().slice(0, 500) || null;
  const counted = Array.isArray(args.counted)
    ? args.counted
        .map((c) => ({ method: String(c?.method ?? '').slice(0, 80), amount: Number(c?.amount) }))
        .filter((c) => c.method && Number.isFinite(c.amount))
    : null;

  const caixaRes = await grillPool.query(
    'SELECT * FROM grill_caixas WHERE id = $1 AND organization_slug = $2',
    [id, orgSlug]
  );
  if (caixaRes.rows.length === 0) throw new Error('Caixa não encontrado');
  const caixa = caixaRes.rows[0];
  if (caixa.status !== 'aberto') throw new Error('Este caixa já está fechado');

  const openTablesRes = await grillPool.query(
    `SELECT COUNT(*)::int AS count FROM grill_tables
     WHERE organization_slug = $1
       AND status::text NOT IN ('livre')
       AND status::text NOT LIKE 'agrupada%'`,
    [orgSlug]
  );
  const openTables = openTablesRes.rows[0]?.count || 0;
  if (openTables > 0) {
    throw new Error(
      `Não é possível fechar o caixa: há ${openTables} mesa(s) aberta(s). Finalize ou cancele antes.`
    );
  }

  const openComandasRes = await grillPool.query(
    `SELECT COUNT(*)::int AS count FROM grill_comandas
     WHERE organization_slug = $1 AND status = 'aberta'`,
    [orgSlug]
  );
  const openComandas = openComandasRes.rows[0]?.count || 0;
  if (openComandas > 0) {
    throw new Error(
      `Não é possível fechar o caixa: há ${openComandas} comanda(s) aberta(s). Finalize antes.`
    );
  }

  const salesRes = await grillPool.query(
    `SELECT modality, payment_method_name, payment_type, SUM(total)::float as total, COUNT(*)::int as count
     FROM grill_sales WHERE caixa_id = $1 AND status = 'closed' GROUP BY modality, payment_method_name, payment_type`,
    [id]
  );

  const paymentsRes = await queryCaixaPaymentTotals(id);

  const productsRes = await grillPool.query(
    `SELECT si.product_name, SUM(si.quantity)::int as qty, SUM(si.quantity * si.unit_price)::float as revenue
     FROM grill_sale_items si JOIN grill_sales s ON s.id = si.sale_id
     WHERE s.caixa_id = $1 GROUP BY si.product_name ORDER BY revenue DESC LIMIT 20`,
    [id]
  );

  const movementsRes = await grillPool.query(
    'SELECT movement_type, SUM(amount)::float as total FROM grill_caixa_movements WHERE caixa_id = $1 GROUP BY movement_type',
    [id]
  );

  const summary = {
    byModality: salesRes.rows.map((r) => ({
      modality: r.modality,
      total: Number(r.total),
      count: r.count,
    })),
    byPayment: paymentsRes.rows.map((r) => ({
      method: r.payment_method_name,
      type: r.payment_type,
      total: Number(r.total),
    })),
    topProducts: productsRes.rows,
    movements: movementsRes.rows,
    finalBalance: Number(caixa.current_balance),
    initialBalance: Number(caixa.initial_balance),
  };

  // Diferença em dinheiro = contado - saldo do sistema; sem contagem, fica vazia.
  const countedCash = counted?.find((c) => c.method.toLowerCase() === 'dinheiro');
  const cashDifference = countedCash
    ? Math.round((countedCash.amount - Number(caixa.current_balance)) * 100) / 100
    : null;

  await grillPool.query(
    `UPDATE grill_caixas SET status = 'fechado',
            closed_at = COALESCE(NOW() - $8::double precision * INTERVAL '1 millisecond', NOW()), closing_summary = $1, closed_by = $2,
            closing_notes = $4, closing_counted = $5, closed_by_name = $6, cash_difference = $7
     WHERE id = $3`,
    [JSON.stringify(summary), offlineOperator() || grillUser.email, id, closingNotes, counted ? JSON.stringify(counted) : null,
      await operatorName(offlineOperator() || grillUser.email), cashDifference, offlineAgeMs()]
  );
  return summary;
}
