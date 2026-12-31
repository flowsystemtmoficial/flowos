import { grillPool } from '../db_grill.js';
import { CATEGORY_HIDDEN_SQL, ensureMenuCategoriesTable } from '../grill/menu_categories.js';
import { readServiceFeePercent } from '../grill/service_fee.js';
import { unauthorizedError } from '../grill/auth_error.js';
import { assertCashier } from '../grill/cashier_rules.js';
import { toConvex, getGrillUserFromRequest } from './convex_emu_core.js';
import { canHandleMoney } from '../grill/cashier_rules.js';
import { pool } from '../db.js';
import { MUTATION_ID_RE, runOnce } from '../grill/mutation_once.js';
import { ageFromOccurredAt, isTransientDbError, offlineContext } from '../grill/offline_context.js';
import { OPEN_CAIXA_INDEX } from '../grill/caixa_opening.js';
import {
  ensureGrillPdvSchema,
  ensureDefaultPaymentMethods,
  getOrgSettings,
  getOpenCaixa,
  listTablePaymentRows,
} from './grill_pdv_schema.js';

function requireOrg(grillUser) {
  if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado ou organização não associada.');
  return grillUser.orgSlug;
}

async function recalcTableTotal(orgSlug, tableNumber) {
  const tableRes = await grillPool.query(
    'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
    [orgSlug, tableNumber]
  );
  if (tableRes.rows.length === 0) return;
  const tableId = tableRes.rows[0].id;
  const ordersRes = await grillPool.query(
    `SELECT items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando','entregue')`,
    [tableId]
  );
  let total = 0;
  for (const row of ordersRes.rows) {
    const items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
    for (const item of items || []) {
      total += (Number(item.preco) || 0) * (Number(item.qtd) || 1);
    }
  }
  await grillPool.query(
    `UPDATE grill_tables SET current_total = $1, updated_at = NOW(),
     version = COALESCE(version, 0) + 1
     WHERE id = $2`,
    [total, tableId]
  );
}

export const grillSyncQueries = {
  'grill:sync:pull': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const since = args?.since ? new Date(args.since) : null;

    const tablesWhere = since
      ? 'organization_slug = $1 AND updated_at > $2'
      : 'organization_slug = $1';
    const tablesArgs = since ? [orgSlug, since] : [orgSlug];
    const tablesRes = await grillPool.query(
      `SELECT * FROM grill_tables WHERE ${tablesWhere} ORDER BY table_number`,
      tablesArgs
    );

    const ordersRes = await grillPool.query(
      `SELECT o.*, t.table_number
       FROM grill_orders o
       JOIN grill_tables t ON t.id = o.table_id
       WHERE t.organization_slug = $1 AND o.status IN ('preparando','entregue')
       ORDER BY o.created_at ASC`,
      [orgSlug]
    );

    const comandasRes = await grillPool.query(
      `SELECT * FROM grill_comandas WHERE organization_slug = $1 AND status = 'aberta' ORDER BY comanda_number`,
      [orgSlug]
    );

    const caixa = await getOpenCaixa(orgSlug, grillUser.email);
    await ensureMenuCategoriesTable();
    const menuRes = await grillPool.query(
      `SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true AND NOT ${CATEGORY_HIDDEN_SQL} ORDER BY nome`,
      [orgSlug]
    );

    await ensureDefaultPaymentMethods(orgSlug);
    const settings = await getOrgSettings(orgSlug);
    const pmRes = await grillPool.query(
      'SELECT * FROM grill_payment_methods WHERE organization_slug = $1 AND active = true ORDER BY sort_order, name',
      [orgSlug]
    );
    const customersRes = await grillPool.query(
      'SELECT * FROM grill_customers WHERE organization_slug = $1 AND active = true ORDER BY name',
      [orgSlug]
    );
    const deliveryRes = await grillPool.query(
      `SELECT * FROM grill_delivery_orders WHERE organization_slug = $1
       AND status NOT IN ('entregue','cancelado') ORDER BY created_at DESC LIMIT 100`,
      [orgSlug]
    );
    const employeesRes = await grillPool.query(
      'SELECT * FROM grill_users WHERE organization_slug = $1 ORDER BY email',
      [orgSlug]
    );

    const orders = ordersRes.rows.map((row) => ({
      ...toConvex(row),
      tableNumber: row.table_number,
      createdAt: row.created_at ? new Date(row.created_at).getTime() : Date.now(),
    }));

    const comandaOrdersRes = await grillPool.query(
      `SELECT o.* FROM grill_comanda_orders o
       JOIN grill_comandas c ON c.id = o.comanda_id
       WHERE c.organization_slug = $1 AND c.status = 'aberta' AND o.status IN ('preparando','entregue')
       ORDER BY o.created_at ASC`,
      [orgSlug]
    );
    const comandaOrders = {};
    for (const row of comandaOrdersRes.rows) {
      (comandaOrders[row.comanda_id] ??= []).push({
        ...toConvex(row),
        items: typeof row.items === 'string' ? JSON.parse(row.items) : row.items,
      });
    }

    const tablePayments = {};
    for (const table of tablesRes.rows) {
      if (table.status === 'livre') continue;
      const rows = await listTablePaymentRows(table.id);
      if (rows.length === 0) continue;
      tablePayments[table.table_number] = rows.map((r) => ({
        ...r,
        createdAt: r.createdAt ? new Date(r.createdAt).getTime() : null,
      }));
    }

    return {
      cursor: new Date().toISOString(),
      comandaOrders,
      tablePayments,
      tables: tablesRes.rows.map((r) => ({
        ...toConvex(r),
        tableNumber: r.table_number,
        currentTotal: Number(r.current_total) || 0,
        waiterName: r.waiter_name,
        version: r.version || 0,
        // Pedidos vêm do mais antigo para o mais novo: o primeiro da mesa é a abertura.
        openedAt: ordersRes.rows.find((o) => o.table_id === r.id)?.created_at?.getTime() ?? null,
      })),
      orders,
      // NUMERIC chega do Postgres como texto e o app espera número.
      comandas: comandasRes.rows.map((r) => ({ ...toConvex(r), currentTotal: Number(r.current_total) || 0 })),
      caixa: caixa ? toConvex(caixa) : null,
      menu: menuRes.rows.map(toConvex),
      config: {
        serviceFeePercent: readServiceFeePercent(settings.service_fee_percent),
        serviceFeeEnabled: settings.service_fee_enabled !== false,
        paymentMethods: pmRes.rows.map(toConvex),
        // Mesas cadastradas pela casa; sem elas o app não teria como desenhar o mesmo mapa do PDV.
        ...(Array.isArray(settings.table_numbers) && settings.table_numbers.length
          ? { tableNumbers: settings.table_numbers }
          : {}),
      },
      customers: customersRes.rows.map(toConvex),
      delivery: deliveryRes.rows.map(toConvex),
      employees: employeesRes.rows.map(toConvex),
      conflicts: [],
    };
  },
};

async function getAllMutations() {
  const [{ grillMutations }, { grillPdvMutations }] = await Promise.all([
    import('./grill_routes.js'),
    import('./grill_pdv_routes.js'),
  ]);
  return { ...grillMutations, ...grillPdvMutations };
}

export const grillSyncMutations = {
  'grill:sync:push': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillSyncSchema();

    const ALL_MUTATIONS = await getAllMutations();

    const deviceId = args?.deviceId || null;
    const mutations = args?.mutations || [];
    const applied = [];
    const rejected = [];
    const conflicts = [];

    const pusher = String(grillUser.email || '').toLowerCase();
    const retry = [];
    const operators = new Map();

    for (const [index, mutation] of mutations.entries()) {
      const { clientMutationId, path, args: mutationArgs } = mutation;
      if (!path || !MUTATION_ID_RE.test(clientMutationId || '')) {
        rejected.push({ clientMutationId, path, error: 'Operação sem identificação válida' });
        continue;
      }

      const handler = ALL_MUTATIONS[path];
      if (!handler) {
        rejected.push({ clientMutationId, path, error: `Mutation desconhecida: ${path}` });
        continue;
      }

      const sentBy = String(mutation.operator || '').toLowerCase();
      const otherOperator = Boolean(sentBy) && sentBy !== pusher;
      try {
        const payload = { ...(mutationArgs || {}) };
        delete payload.clientMutationId;
        delete payload.deviceId;

        // Só quem mexe em dinheiro pode enviar em nome de outro operador da mesma loja.
        let operator = null;
        if (otherOperator && canHandleMoney(grillUser.role)) {
          if (!operators.has(sentBy)) operators.set(sentBy, await belongsToOrg(sentBy, orgSlug));
          if (operators.get(sentBy)) operator = sentBy;
        }

        const context = { ageMs: ageFromOccurredAt(mutation.occurredAt), operator };
        const { result, deduped } = await offlineContext.run(context, () =>
          runOnce({ orgSlug, deviceId, clientMutationId, path }, async () => {
            if (path === 'grill:removeOrderItem' && payload.lineId) {
              assertCashier(grillUser); // este atalho não passa pelo handler
              await applyRemoveByLineId(orgSlug, payload);
              return { success: true };
            }
            return handler(req, payload);
          }));

        applied.push({ clientMutationId, path, result, deduped });

        if (!deduped && payload.tableNumber != null) {
          await recalcTableTotal(orgSlug, payload.tableNumber)
            .catch((err) => console.error('[Grill Sync] Total da mesa não recalculado:', err.message));
        }
      } catch (err) {
        const msg = err.message || String(err);
        // Banco fora, operação em andamento ou de outro operador que exige o caixa logado:
        // segura esta e as seguintes, para manter a ordem.
        if (err.inProgress || isTransientDbError(err) || (err.statusCode === 403 && otherOperator)) {
          retry.push(...mutations.slice(index).map((m) => ({ clientMutationId: m.clientMutationId, error: msg })));
          break;
        }
        rejected.push({ clientMutationId, path, error: msg });
      }
    }

    return { applied, rejected, conflicts, retry };
  },
};

async function belongsToOrg(email, orgSlug) {
  const staff = await grillPool.query(
    'SELECT 1 FROM grill_users WHERE LOWER(email) = $1 AND organization_slug = $2 LIMIT 1',
    [email, orgSlug]
  );
  if (staff.rowCount > 0) return true;
  const owner = await pool.query(
    'SELECT 1 FROM auth_users WHERE LOWER(email) = $1 AND organization_slug = $2 LIMIT 1',
    [email, orgSlug]
  );
  return owner.rowCount > 0;
}

/** Chamada direta do PDV com X-Client-Mutation-Id: o mesmo id vale se a operação for para a fila. */
export async function runClientMutation(req, path, args, handler) {
  const clientMutationId = req.headers['x-client-mutation-id'];
  if (!path.startsWith('grill:') || path.startsWith('grill:sync:') || !MUTATION_ID_RE.test(clientMutationId || '')) {
    return handler(req, args);
  }
  const grillUser = await getGrillUserFromRequest(req);
  const orgSlug = requireOrg(grillUser);
  const { result } = await runOnce({ orgSlug, clientMutationId, path }, () => handler(req, args));
  return result;
}

async function applyRemoveByLineId(orgSlug, args) {
  const { tableNumber, lineId, itemName, itemPrice } = args;
  const tableRes = await grillPool.query(
    'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
    [orgSlug, tableNumber]
  );
  if (tableRes.rows.length === 0) throw new Error('Mesa não encontrada');
  const tableId = tableRes.rows[0].id;

  const ordersRes = await grillPool.query(
    `SELECT id, items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando','entregue') ORDER BY created_at DESC`,
    [tableId]
  );

  for (const row of ordersRes.rows) {
    let items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
    let foundIndex = -1;
    if (lineId) {
      foundIndex = items.findIndex((i) => i.lineId === lineId);
    }
    if (foundIndex === -1 && itemName) {
      foundIndex = items.findIndex((i) => i.nome === itemName);
    }
    if (foundIndex === -1) continue;

    // O PDV envia `quantidade` e `qtd`: os dois precisam andar juntos.
    const qty = Number(items[foundIndex].qtd ?? items[foundIndex].quantidade) || 1;
    if (qty > 1) {
      items[foundIndex].qtd = qty - 1;
      items[foundIndex].quantidade = qty - 1;
    } else {
      items.splice(foundIndex, 1);
    }
    await grillPool.query('UPDATE grill_orders SET items = $1, updated_at = NOW() WHERE id = $2', [
      JSON.stringify(items),
      row.id,
    ]);
    await recalcTableTotal(orgSlug, tableNumber);
    return true;
  }
  throw new Error('Item não encontrado');
}

export async function ensureGrillSyncSchema() {
  await ensureGrillPdvSchema();
  await grillPool.query(`
    CREATE TABLE IF NOT EXISTS grill_sync_log (
      client_mutation_id UUID PRIMARY KEY,
      organization_slug VARCHAR(100) NOT NULL,
      device_id VARCHAR(100),
      path VARCHAR(200) NOT NULL,
      result_json JSONB DEFAULT '{}',
      status VARCHAR(50) DEFAULT 'applied',
      created_at TIMESTAMP DEFAULT NOW()
    )
  `);
  await grillPool.query('ALTER TABLE grill_tables ADD COLUMN IF NOT EXISTS version INTEGER DEFAULT 0');
  await grillPool.query('ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT NOW()');
  // Um caixa aberto por operador (frentes de caixa). O novo é criado antes de remover o antigo,
  // que só permitia um por loja: se a criação falhar, o banco continua protegido.
  await grillPool.query(`
    CREATE UNIQUE INDEX IF NOT EXISTS ${OPEN_CAIXA_INDEX}
    ON grill_caixas (organization_slug, lower(opened_by)) WHERE status = 'aberto'
  `);
  await grillPool.query('DROP INDEX IF EXISTS idx_grill_caixa_one_open');
}
