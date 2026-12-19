import { grillPool } from '../db_grill.js';

let schemaReady = false;

export async function ensureGrillPdvSchema() {
  if (schemaReady) return;

  const statements = [
    `CREATE TABLE IF NOT EXISTS grill_org_settings (
      organization_slug VARCHAR(100) PRIMARY KEY,
      service_fee_percent DECIMAL(5,2) DEFAULT 10,
      service_fee_enabled BOOLEAN DEFAULT true,
      updated_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_payment_methods (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(100) NOT NULL,
      type VARCHAR(50) DEFAULT 'other',
      active BOOLEAN DEFAULT true,
      sort_order INTEGER DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_sectors (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(100) NOT NULL,
      active BOOLEAN DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_fees (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(100) NOT NULL,
      fee_type VARCHAR(50) DEFAULT 'percent',
      value DECIMAL(10,2) DEFAULT 0,
      active BOOLEAN DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_customers (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(200) NOT NULL,
      phone VARCHAR(50),
      email VARCHAR(200),
      address TEXT,
      notes TEXT,
      active BOOLEAN DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_comandas (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      comanda_number INTEGER NOT NULL,
      status VARCHAR(50) DEFAULT 'aberta',
      customer_id UUID,
      customer_name VARCHAR(200),
      current_total DECIMAL(10,2) DEFAULT 0,
      opened_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW(),
      UNIQUE(organization_slug, comanda_number)
    )`,
    `CREATE TABLE IF NOT EXISTS grill_comanda_orders (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      comanda_id UUID NOT NULL,
      items JSONB NOT NULL DEFAULT '[]',
      status VARCHAR(50) DEFAULT 'preparando',
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_sales (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      modality VARCHAR(50) NOT NULL,
      reference_id VARCHAR(100),
      table_number INTEGER,
      comanda_number INTEGER,
      customer_id UUID,
      subtotal DECIMAL(10,2) DEFAULT 0,
      service_fee DECIMAL(10,2) DEFAULT 0,
      discount DECIMAL(10,2) DEFAULT 0,
      total DECIMAL(10,2) DEFAULT 0,
      payment_method_id UUID,
      payment_method_name VARCHAR(100),
      payment_type VARCHAR(50),
      is_on_credit BOOLEAN DEFAULT false,
      caixa_id UUID,
      closed_by VARCHAR(255),
      notes TEXT,
      status VARCHAR(50) DEFAULT 'closed',
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_sale_items (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      sale_id UUID NOT NULL,
      menu_item_id UUID,
      product_name VARCHAR(200) NOT NULL,
      quantity INTEGER DEFAULT 1,
      unit_price DECIMAL(10,2) DEFAULT 0,
      unit_cost DECIMAL(10,2) DEFAULT 0,
      observation TEXT,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_caixa_movements (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      caixa_id UUID NOT NULL,
      movement_type VARCHAR(50) NOT NULL,
      amount DECIMAL(10,2) NOT NULL,
      description TEXT,
      sale_id UUID,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_accounts_receivable (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      customer_id UUID,
      customer_name VARCHAR(200),
      sale_id UUID,
      amount DECIMAL(10,2) NOT NULL,
      amount_paid DECIMAL(10,2) DEFAULT 0,
      due_date TIMESTAMP,
      status VARCHAR(50) DEFAULT 'open',
      notes TEXT,
      created_at TIMESTAMP DEFAULT NOW(),
      paid_at TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS grill_sale_cancellations (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      sale_id UUID,
      cancelled_by VARCHAR(255),
      reason TEXT NOT NULL,
      amount DECIMAL(10,2) DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_delivery_orders (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      customer_id UUID,
      customer_name VARCHAR(200),
      customer_phone VARCHAR(50),
      address TEXT,
      items JSONB NOT NULL DEFAULT '[]',
      delivery_fee DECIMAL(10,2) DEFAULT 0,
      subtotal DECIMAL(10,2) DEFAULT 0,
      total DECIMAL(10,2) DEFAULT 0,
      status VARCHAR(50) DEFAULT 'preparando',
      driver_name VARCHAR(200),
      notes TEXT,
      sale_id UUID,
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW()
    )`,
    // Cliente com vários endereços (lista JSON) e documento. Só adiciona colunas, com default.
    `ALTER TABLE grill_customers ADD COLUMN IF NOT EXISTS addresses JSONB NOT NULL DEFAULT '[]'::jsonb`,
    `ALTER TABLE grill_customers ADD COLUMN IF NOT EXISTS document VARCHAR(30)`,
    // Quadro de pedidos (delivery / balcão / ficha). Só adiciona colunas: código antigo continua funcionando.
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS order_type VARCHAR(20) NOT NULL DEFAULT 'delivery'`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS comanda_id UUID`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS order_number INTEGER`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_method_id VARCHAR(64)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_type VARCHAR(50)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS change_for DECIMAL(10,2)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_method_name VARCHAR(100)`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_delivery_org_number
       ON grill_delivery_orders(organization_slug, order_number)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_delivery_org_status
       ON grill_delivery_orders(organization_slug, status, created_at)`,
    `CREATE TABLE IF NOT EXISTS grill_delivery_integrations (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      provider VARCHAR(50) NOT NULL,
      config JSONB DEFAULT '{}',
      active BOOLEAN DEFAULT false,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_stock_movements (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      menu_item_id UUID NOT NULL,
      movement_type VARCHAR(50) NOT NULL,
      quantity DECIMAL(10,2) NOT NULL,
      notes TEXT,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `ALTER TABLE grill_menu_items ADD COLUMN IF NOT EXISTS estoque_atual DECIMAL(10,2) DEFAULT 0`,
    `ALTER TABLE grill_menu_items ADD COLUMN IF NOT EXISTS estoque_minimo DECIMAL(10,2) DEFAULT 0`,
    `ALTER TABLE grill_menu_items ADD COLUMN IF NOT EXISTS custo DECIMAL(10,2) DEFAULT 0`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closing_summary JSONB`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closed_by VARCHAR(255)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS opening_notes TEXT`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sales_org_date ON grill_sales(organization_slug, created_at)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sales_modality ON grill_sales(organization_slug, modality)`,
    `CREATE TABLE IF NOT EXISTS grill_sync_log (
      client_mutation_id UUID PRIMARY KEY,
      organization_slug VARCHAR(100) NOT NULL,
      device_id VARCHAR(100),
      path VARCHAR(200) NOT NULL,
      result_json JSONB DEFAULT '{}',
      status VARCHAR(50) DEFAULT 'applied',
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `ALTER TABLE grill_tables ADD COLUMN IF NOT EXISTS version INTEGER DEFAULT 0`,
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT NOW()`,
    `CREATE TABLE IF NOT EXISTS grill_print_jobs (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      job_type VARCHAR(30) NOT NULL,
      payload JSONB NOT NULL DEFAULT '{}',
      status VARCHAR(20) NOT NULL DEFAULT 'pending',
      error TEXT,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW(),
      claimed_at TIMESTAMP,
      printed_at TIMESTAMP
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_print_jobs_pending
       ON grill_print_jobs(organization_slug, status, created_at)`,
  ];

  for (const sql of statements) {
    await grillPool.query(sql);
  }

  schemaReady = true;
}

export async function getOpenCaixa(orgSlug) {
  const { rows } = await grillPool.query(
    `SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = 'aberto'
     ORDER BY opened_at DESC LIMIT 1`,
    [orgSlug]
  );
  return rows[0] || null;
}

export const CAIXA_FECHADO_MSG = 'Abra o caixa para iniciar as operações de venda.';

export async function requireOpenCaixa(orgSlug) {
  await ensureGrillPdvSchema();
  const caixa = await getOpenCaixa(orgSlug);
  if (!caixa) {
    throw new Error(CAIXA_FECHADO_MSG);
  }
  return caixa;
}

export async function ensureDefaultPaymentMethods(orgSlug) {
  const existing = await grillPool.query(
    'SELECT id FROM grill_payment_methods WHERE organization_slug = $1 LIMIT 1',
    [orgSlug]
  );
  if (existing.rows.length > 0) return;

  const defaults = [
    ['Dinheiro', 'cash', 0],
    ['PIX', 'pix', 1],
    ['Cartão Débito', 'debit', 2],
    ['Cartão Crédito', 'credit', 3],
    ['Fiado', 'credit_account', 4],
  ];
  for (const [name, type, order] of defaults) {
    await grillPool.query(
      `INSERT INTO grill_payment_methods (organization_slug, name, type, sort_order)
       VALUES ($1, $2, $3, $4)`,
      [orgSlug, name, type, order]
    );
  }
}

export async function getOrgSettings(orgSlug) {
  await ensureGrillPdvSchema();
  const { rows } = await grillPool.query(
    'SELECT * FROM grill_org_settings WHERE organization_slug = $1 LIMIT 1',
    [orgSlug]
  );
  if (rows.length === 0) {
    await grillPool.query(
      `INSERT INTO grill_org_settings (organization_slug) VALUES ($1) ON CONFLICT DO NOTHING`,
      [orgSlug]
    );
    return { service_fee_percent: 10, service_fee_enabled: true };
  }
  return rows[0];
}

export async function collectTableItems(orgSlug, tableNumber) {
  const tableRes = await grillPool.query(
    'SELECT id, current_total FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
    [orgSlug, tableNumber]
  );
  if (tableRes.rows.length === 0) return { items: [], subtotal: 0, tableId: null };

  const tableId = tableRes.rows[0].id;
  const ordersRes = await grillPool.query(
    `SELECT items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue')`,
    [tableId]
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
        observation: item.observacao || item.observation || null,
      });
    }
  }

  const subtotal = items.reduce((s, i) => s + i.unitPrice * i.quantity, 0);
  return { items, subtotal, tableId };
}

export async function recordSaleAndCaixa({
  orgSlug,
  modality,
  referenceId,
  tableNumber,
  comandaNumber,
  customerId,
  items,
  subtotal,
  serviceFee,
  discount,
  total,
  paymentMethodId,
  paymentMethodName,
  paymentType,
  isOnCredit,
  closedBy,
  notes,
}) {
  await ensureGrillPdvSchema();
  const caixa = await requireOpenCaixa(orgSlug);

  const saleRes = await grillPool.query(
    `INSERT INTO grill_sales (
      organization_slug, modality, reference_id, table_number, comanda_number, customer_id,
      subtotal, service_fee, discount, total, payment_method_id, payment_method_name,
      payment_type, is_on_credit, caixa_id, closed_by, notes, status
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,'closed')
    RETURNING id`,
    [
      orgSlug, modality, referenceId || null, tableNumber || null, comandaNumber || null,
      customerId || null, subtotal, serviceFee, discount, total,
      paymentMethodId || null, paymentMethodName || null, paymentType || null,
      isOnCredit || false, caixa?.id || null, closedBy || null, notes || null,
    ]
  );
  const saleId = saleRes.rows[0].id;

  for (const item of items) {
    await grillPool.query(
      `INSERT INTO grill_sale_items (sale_id, menu_item_id, product_name, quantity, unit_price, unit_cost, observation)
       VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [
        saleId, item.menuItemId || null, item.productName, item.quantity,
        item.unitPrice, item.unitCost || 0, item.observation || null,
      ]
    );

    if (item.menuItemId) {
      await grillPool.query(
        `UPDATE grill_menu_items SET estoque_atual = GREATEST(estoque_atual - $1, 0), updated_at = NOW()
         WHERE id = $2 AND organization_slug = $3`,
        [item.quantity, item.menuItemId, orgSlug]
      );
    }
  }

  if (caixa && !isOnCredit) {
    await grillPool.query(
      `UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2`,
      [total, caixa.id]
    );
    await grillPool.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by)
       VALUES ($1,$2,'venda',$3,$4,$5,$6)`,
      [orgSlug, caixa.id, total, `Venda ${modality}`, saleId, closedBy || null]
    );
  }

  if (isOnCredit) {
    await grillPool.query(
      `INSERT INTO grill_accounts_receivable (organization_slug, customer_id, sale_id, amount, status)
       VALUES ($1,$2,$3,$4,'open')`,
      [orgSlug, customerId || null, saleId, total]
    );
  }

  return saleId;
}

export async function deductStockForItems(orgSlug, items) {
  for (const item of items) {
    if (!item.menuItemId && !item.id) continue;
    const menuId = item.menuItemId || item.id;
    const qty = item.quantity || item.qtd || 1;
    await grillPool.query(
      `UPDATE grill_menu_items SET estoque_atual = GREATEST(estoque_atual - $1, 0), updated_at = NOW()
       WHERE id = $2 AND organization_slug = $3`,
      [qty, menuId, orgSlug]
    );
  }
}
