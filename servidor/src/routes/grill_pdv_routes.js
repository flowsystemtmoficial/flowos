import { grillPool } from '../db_grill.js';
import { toConvex, getGrillUserFromRequest } from './convex_emu_core.js';
import {
  ensureGrillPdvSchema,
  ensureDefaultPaymentMethods,
  getOrgSettings,
  getOpenCaixa,
  requireOpenCaixa,
  collectTableItems,
  recordSaleAndCaixa,
} from './grill_pdv_schema.js';

function requireOrg(grillUser) {
  if (!grillUser?.orgSlug) throw new Error('Não autenticado ou organização não associada.');
  return grillUser.orgSlug;
}

export const grillPdvQueries = {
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
      serviceFeePercent: Number(settings.service_fee_percent) || 10,
      serviceFeeEnabled: settings.service_fee_enabled !== false,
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

  'grill:comandas:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_comandas WHERE organization_slug = $1 AND status = 'aberta'
       ORDER BY comanda_number ASC`,
      [orgSlug]
    );
    return rows.map(toConvex);
  },

  'grill:comandas:getOrders': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { comandaId } = args;
    const { rows } = await grillPool.query(
      `SELECT o.* FROM grill_comanda_orders o
       JOIN grill_comandas c ON c.id = o.comanda_id
       WHERE c.id = $1 AND c.organization_slug = $2 AND o.status IN ('preparando','entregue')`,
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
    const caixa = await getOpenCaixa(orgSlug);
    if (!caixa) return [];
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_caixa_movements WHERE caixa_id = $1 ORDER BY created_at DESC LIMIT 100`,
      [caixa.id]
    );
    return rows.map(toConvex);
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

  'grill:delivery:list': async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { rows } = await grillPool.query(
      `SELECT * FROM grill_delivery_orders WHERE organization_slug = $1
       AND status NOT IN ('entregue','cancelado') ORDER BY created_at DESC`,
      [orgSlug]
    );
    return rows.map((r) => ({
      ...toConvex(r),
      items: typeof r.items === 'string' ? JSON.parse(r.items) : r.items,
    }));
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

  'grill:reports:payments': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const days = args?.days || 30;
    const { rows } = await grillPool.query(
      `SELECT payment_method_name, payment_type, COUNT(*)::int as count, SUM(total)::float as total
       FROM grill_sales WHERE organization_slug = $1 AND status = 'closed' AND is_on_credit = false
       AND created_at >= NOW() - ($2 || ' days')::interval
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

export const grillPdvMutations = {
  'grill:config:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const { serviceFeePercent, serviceFeeEnabled } = args;
    await grillPool.query(
      `INSERT INTO grill_org_settings (organization_slug, service_fee_percent, service_fee_enabled, updated_at)
       VALUES ($1, $2, $3, NOW())
       ON CONFLICT (organization_slug) DO UPDATE SET
         service_fee_percent = COALESCE($2, grill_org_settings.service_fee_percent),
         service_fee_enabled = COALESCE($3, grill_org_settings.service_fee_enabled),
         updated_at = NOW()`,
      [orgSlug, serviceFeePercent ?? 10, serviceFeeEnabled ?? true]
    );
    return { success: true };
  },

  'grill:paymentMethods:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { name, type } = args;
    const res = await grillPool.query(
      `INSERT INTO grill_payment_methods (organization_slug, name, type) VALUES ($1,$2,$3) RETURNING id`,
      [orgSlug, name, type || 'other']
    );
    return res.rows[0].id;
  },

  'grill:paymentMethods:remove': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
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
    const { name, phone, email, address, notes } = args;
    const res = await grillPool.query(
      `INSERT INTO grill_customers (organization_slug, name, phone, email, address, notes)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING id`,
      [orgSlug, name, phone || null, email || null, address || null, notes || null]
    );
    return res.rows[0].id;
  },

  'grill:customers:update': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { id, name, phone, email, address, notes } = args;
    await grillPool.query(
      `UPDATE grill_customers SET name=$1, phone=$2, email=$3, address=$4, notes=$5, updated_at=NOW()
       WHERE id=$6 AND organization_slug=$7`,
      [name, phone || null, email || null, address || null, notes || null, id, orgSlug]
    );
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
    await requireOpenCaixa(orgSlug);
    const { tableNumber } = args;
    await grillPool.query(
      `UPDATE grill_tables SET status = 'fechando', updated_at = NOW()
       WHERE organization_slug = $1 AND table_number = $2`,
      [orgSlug, tableNumber]
    );
    return true;
  },

  'grill:comandas:open': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    await requireOpenCaixa(orgSlug);
    const { customerName, customerId } = args;

    const maxRes = await grillPool.query(
      'SELECT COALESCE(MAX(comanda_number), 0) + 1 as next FROM grill_comandas WHERE organization_slug = $1',
      [orgSlug]
    );
    const comandaNumber = maxRes.rows[0].next;

    const res = await grillPool.query(
      `INSERT INTO grill_comandas (organization_slug, comanda_number, status, customer_id, customer_name, opened_by)
       VALUES ($1,$2,'aberta',$3,$4,$5) RETURNING *`,
      [orgSlug, comandaNumber, customerId || null, customerName || null, grillUser.email]
    );
    return toConvex(res.rows[0]);
  },

  'grill:comandas:addItems': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug);
    const { comandaId, items } = args;

    const comRes = await grillPool.query(
      'SELECT * FROM grill_comandas WHERE id = $1 AND organization_slug = $2 AND status = $3',
      [comandaId, orgSlug, 'aberta']
    );
    if (comRes.rows.length === 0) throw new Error('Comanda não encontrada');

    await grillPool.query(
      `INSERT INTO grill_comanda_orders (comanda_id, items, status) VALUES ($1,$2,'preparando')`,
      [comandaId, JSON.stringify(items)]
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
    await requireOpenCaixa(orgSlug);
    const {
      comandaId, paymentMethodId, paymentMethodName, paymentType,
      serviceFee, discount, isOnCredit, customerId,
    } = args;

    const comRes = await grillPool.query(
      'SELECT * FROM grill_comandas WHERE id = $1 AND organization_slug = $2',
      [comandaId, orgSlug]
    );
    if (comRes.rows.length === 0) throw new Error('Comanda não encontrada');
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
          menuItemId: item.id || null,
          productName: item.nome,
          quantity: item.qtd || 1,
          unitPrice: Number(item.preco) || 0,
          unitCost: Number(item.custo) || 0,
          observation: item.observacao || null,
        });
      }
    }

    const subtotal = items.reduce((s, i) => s + i.unitPrice * i.quantity, 0);
    const fee = Number(serviceFee) || 0;
    const disc = Number(discount) || 0;
    const total = subtotal + fee - disc;
    const isCredit = isOnCredit || paymentType === 'credit_account';

    const saleId = await recordSaleAndCaixa({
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

    await grillPool.query(
      `UPDATE grill_comanda_orders SET status = 'pago' WHERE comanda_id = $1`,
      [comandaId]
    );
    await grillPool.query(
      `UPDATE grill_comandas SET status = 'fechada', current_total = 0, updated_at = NOW() WHERE id = $1`,
      [comandaId]
    );
    return { saleId, total };
  },

  'grill:counterSale:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug);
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
    const caixa = await getOpenCaixa(orgSlug);
    if (!caixa) throw new Error('Nenhum caixa aberto');

    await grillPool.query(
      'UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2',
      [amount, caixa.id]
    );
    await grillPool.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
       VALUES ($1,$2,'sangria',$3,$4,$5)`,
      [orgSlug, caixa.id, amount, description || 'Sangria', grillUser.email]
    );
    return true;
  },

  'grill:caixa:suprimento': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { amount, description } = args;
    const caixa = await getOpenCaixa(orgSlug);
    if (!caixa) throw new Error('Nenhum caixa aberto');

    await grillPool.query(
      'UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2',
      [amount, caixa.id]
    );
    await grillPool.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, created_by)
       VALUES ($1,$2,'suprimento',$3,$4,$5)`,
      [orgSlug, caixa.id, amount, description || 'Suprimento', grillUser.email]
    );
    return true;
  },

  'grill:delivery:create': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    await requireOpenCaixa(orgSlug);
    const {
      customerId, customerName, customerPhone, address, items,
      deliveryFee, driverName, notes,
    } = args;
    const subtotal = (items || []).reduce((s, i) => s + (i.preco * i.qtd), 0);
    const fee = Number(deliveryFee) || 0;
    const total = subtotal + fee;

    const res = await grillPool.query(
      `INSERT INTO grill_delivery_orders (
        organization_slug, customer_id, customer_name, customer_phone, address,
        items, delivery_fee, subtotal, total, driver_name, notes, status
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,'preparando') RETURNING id`,
      [
        orgSlug, customerId || null, customerName, customerPhone || null, address,
        JSON.stringify(items), fee, subtotal, total, driverName || null, notes || null,
      ]
    );
    return res.rows[0].id;
  },

  'grill:delivery:updateStatus': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    const { orderId, status, paymentMethodId, paymentMethodName, paymentType } = args;

    if (status === 'entregue') {
      await requireOpenCaixa(orgSlug);
      const orderRes = await grillPool.query(
        'SELECT * FROM grill_delivery_orders WHERE id = $1 AND organization_slug = $2',
        [orderId, orgSlug]
      );
      if (orderRes.rows.length === 0) throw new Error('Pedido não encontrado');
      const order = orderRes.rows[0];
      const parsed = typeof order.items === 'string' ? JSON.parse(order.items) : order.items;
      const items = (parsed || []).map((item) => ({
        menuItemId: item.id || null,
        productName: item.nome,
        quantity: item.qtd || 1,
        unitPrice: Number(item.preco) || 0,
        unitCost: Number(item.custo) || 0,
        observation: item.observacao || null,
      }));

      const saleId = await recordSaleAndCaixa({
        orgSlug,
        modality: 'delivery',
        referenceId: orderId,
        customerId: order.customer_id,
        items,
        subtotal: Number(order.subtotal),
        serviceFee: Number(order.delivery_fee),
        discount: 0,
        total: Number(order.total),
        paymentMethodId,
        paymentMethodName,
        paymentType,
        isOnCredit: paymentType === 'credit_account',
        closedBy: grillUser.email,
      });

      await grillPool.query(
        'UPDATE grill_delivery_orders SET status = $1, sale_id = $2, updated_at = NOW() WHERE id = $3',
        [status, saleId, orderId]
      );
      return { saleId };
    }

    await grillPool.query(
      'UPDATE grill_delivery_orders SET status = $1, updated_at = NOW() WHERE id = $2 AND organization_slug = $3',
      [status, orderId, orgSlug]
    );
    return true;
  },

  'grill:accountsReceivable:pay': async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await requireOpenCaixa(orgSlug);
    const { id, amount, paymentMethodName } = args;

    const row = await grillPool.query(
      'SELECT * FROM grill_accounts_receivable WHERE id = $1 AND organization_slug = $2',
      [id, orgSlug]
    );
    if (row.rows.length === 0) throw new Error('Conta não encontrada');
    const acc = row.rows[0];
    const paid = Number(acc.amount_paid) + Number(amount);
    const status = paid >= Number(acc.amount) ? 'paid' : 'open';

    await grillPool.query(
      `UPDATE grill_accounts_receivable SET amount_paid = $1, status = $2,
       paid_at = CASE WHEN $2 = 'paid' THEN NOW() ELSE paid_at END WHERE id = $3`,
      [paid, status, id]
    );

    const caixa = await getOpenCaixa(orgSlug);
    if (caixa) {
      await grillPool.query(
        'UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2',
        [amount, caixa.id]
      );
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
    const { saleId, reason, refundCaixa } = args;

    const saleRes = await grillPool.query(
      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2',
      [saleId, orgSlug]
    );
    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');
    const sale = saleRes.rows[0];

    await grillPool.query(
      `INSERT INTO grill_sale_cancellations (organization_slug, sale_id, cancelled_by, reason, amount)
       VALUES ($1,$2,$3,$4,$5)`,
      [orgSlug, saleId, grillUser.email, reason, sale.total]
    );
    await grillPool.query(
      `UPDATE grill_sales SET status = 'cancelled' WHERE id = $1`,
      [saleId]
    );

    if (refundCaixa && sale.caixa_id && !sale.is_on_credit) {
      await grillPool.query(
        'UPDATE grill_caixas SET current_balance = current_balance - $1 WHERE id = $2',
        [sale.total, sale.caixa_id]
      );
      await grillPool.query(
        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by)
         VALUES ($1,$2,'estorno',$3,$4,$5,$6)`,
        [orgSlug, sale.caixa_id, sale.total, reason, saleId, grillUser.email]
      );
    }
    return true;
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
  await requireOpenCaixa(orgSlug);
  const {
    tableNumber, paymentMethodId, paymentMethodName, paymentType,
    serviceFee, discount, isOnCredit, customerId, notes,
  } = args;

  const { items, subtotal, tableId } = await collectTableItems(orgSlug, tableNumber);
  if (!tableId) throw new Error('Mesa não encontrada');

  const fee = Number(serviceFee) || 0;
  const disc = Number(discount) || 0;
  const total = subtotal + fee - disc;
  const isCredit = isOnCredit || paymentType === 'credit_account';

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
    paymentMethodId,
    paymentMethodName,
    paymentType,
    isOnCredit: isCredit,
    closedBy: grillUser.email,
    notes,
  });

  await grillPool.query(
    `UPDATE grill_orders SET status = 'pago' WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
    [tableId]
  );
  await grillPool.query(
    `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
     WHERE organization_slug = $1 AND table_number = $2`,
    [orgSlug, tableNumber]
  );
  await grillPool.query(
    `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
     WHERE organization_slug = $1 AND status::text = $2`,
    [orgSlug, 'agrupada_' + tableNumber]
  );

  return { saleId, total };
}

export async function closeCaixaWithSummary(grillUser, args) {
  const orgSlug = requireOrg(grillUser);
  const { id } = args;

  const caixaRes = await grillPool.query(
    'SELECT * FROM grill_caixas WHERE id = $1 AND organization_slug = $2',
    [id, orgSlug]
  );
  if (caixaRes.rows.length === 0) throw new Error('Caixa não encontrado');
  const caixa = caixaRes.rows[0];

  const salesRes = await grillPool.query(
    `SELECT modality, payment_method_name, payment_type, SUM(total)::float as total, COUNT(*)::int as count
     FROM grill_sales WHERE caixa_id = $1 AND status = 'closed' GROUP BY modality, payment_method_name, payment_type`,
    [id]
  );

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
    byPayment: salesRes.rows.map((r) => ({
      method: r.payment_method_name,
      type: r.payment_type,
      total: Number(r.total),
    })),
    topProducts: productsRes.rows,
    movements: movementsRes.rows,
    finalBalance: Number(caixa.current_balance),
    initialBalance: Number(caixa.initial_balance),
  };

  await grillPool.query(
    `UPDATE grill_caixas SET status = 'fechado', closed_at = NOW(), closing_summary = $1, closed_by = $2
     WHERE id = $3`,
    [JSON.stringify(summary), grillUser.email, id]
  );
  return summary;
}
