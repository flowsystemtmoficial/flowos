import { grillPool } from '../db_grill.js';
import { unauthorizedError } from '../grill/auth_error.js';
import { assertCashier } from '../grill/cashier_rules.js';
import { toConvex, getGrillUserFromRequest } from './convex_emu_core.js';
import { parseLoggedResult } from './grill_sync_log_result.js';
import { OPEN_CAIXA_INDEX } from '../grill/caixa_opening.js';
import {
  ensureGrillPdvSchema,
  ensureDefaultPaymentMethods,
  getOrgSettings,
  getOpenCaixa,
} from './grill_pdv_schema.js';

function requireOrg(grillUser) {
  if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado ou organização não associada.');
  return grillUser.orgSlug;
}

async function isMutationApplied(clientMutationId) {
  if (!clientMutationId) return false;
  const { rows } = await grillPool.query(
    'SELECT result_json FROM grill_sync_log WHERE client_mutation_id = $1 LIMIT 1',
    [clientMutationId]
  );
  return rows.length > 0 ? rows[0].result_json : null;
}

async function logMutation({ orgSlug, deviceId, clientMutationId, path, result, status }) {
  await grillPool.query(
    `INSERT INTO grill_sync_log (client_mutation_id, organization_slug, device_id, path, result_json, status, created_at)
     VALUES ($1,$2,$3,$4,$5,$6,NOW())
     ON CONFLICT (client_mutation_id) DO NOTHING`,
    [clientMutationId, orgSlug, deviceId || null, path, JSON.stringify(result ?? {}), status || 'applied']
  );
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
    const menuRes = await grillPool.query(
      'SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true ORDER BY nome',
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

    return {
      cursor: new Date().toISOString(),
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
      comandas: comandasRes.rows.map(toConvex),
      caixa: caixa ? toConvex(caixa) : null,
      menu: menuRes.rows.map(toConvex),
      config: {
        serviceFeePercent: Number(settings.service_fee_percent) || 10,
        serviceFeeEnabled: settings.service_fee_enabled !== false,
        paymentMethods: pmRes.rows.map(toConvex),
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

    for (const mutation of mutations) {
      const { clientMutationId, path, args: mutationArgs } = mutation;
      if (!path) {
        rejected.push({ clientMutationId, error: 'path obrigatório' });
        continue;
      }

      const existing = await isMutationApplied(clientMutationId);
      if (existing) {
        applied.push({ clientMutationId, path, result: parseLoggedResult(existing), deduped: true });
        continue;
      }

      const handler = ALL_MUTATIONS[path];
      if (!handler) {
        rejected.push({ clientMutationId, path, error: `Mutation desconhecida: ${path}` });
        continue;
      }

      try {
        const payload = { ...(mutationArgs || {}) };
        delete payload.clientMutationId;
        delete payload.deviceId;

        if (path === 'grill:removeOrderItem' && payload.lineId) {
          assertCashier(grillUser); // este atalho não passa pelo handler
          await applyRemoveByLineId(orgSlug, payload);
          const result = { success: true };
          await logMutation({ orgSlug, deviceId, clientMutationId, path, result });
          applied.push({ clientMutationId, path, result });
          continue;
        }

        const result = await handler(req, payload);
        await logMutation({ orgSlug, deviceId, clientMutationId, path, result });

        if (payload.tableNumber != null) {
          await recalcTableTotal(orgSlug, payload.tableNumber);
        }

        applied.push({ clientMutationId, path, result });
      } catch (err) {
        const msg = err.message || String(err);
        if (msg.includes('CONFLICT') || msg.includes('já ocupada')) {
          conflicts.push({ clientMutationId, path, error: msg });
          await logMutation({ orgSlug, deviceId, clientMutationId, path, result: { error: msg }, status: 'conflict' });
        } else {
          rejected.push({ clientMutationId, path, error: msg });
        }
      }
    }

    return { applied, rejected, conflicts };
  },
};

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
