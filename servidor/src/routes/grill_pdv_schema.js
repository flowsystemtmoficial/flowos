import { offlineAgeMs, offlineOperator } from '../grill/offline_context.js';
import { grillPool } from '../db_grill.js';
import { salePaymentLabel } from '../grill/table_payment_rules.js';
import { normalizeChosenOptions } from '../grill/menu_options.js';
import { cashPortion } from '../grill/drawer.js';

let schemaReady = false;
let ledgerColumnsReady = false;

/**
 * Colunas de vencimento/pagamento/conta/método em grill_transactions (aditivas).
 * A tabela nasce fora do bootstrap: se ainda não existe, tenta de novo na próxima chamada.
 * Linha sem due_date é legado e conta como paga (ver LEDGER_PAID_SQL em grill/ledger.js).
 */
export async function ensureLedgerColumns() {
  if (ledgerColumnsReady) return;
  try {
    for (const sql of [
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS due_date DATE',
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS paid_at TIMESTAMP',
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS bank_account_id UUID',
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS payment_method VARCHAR(100)',
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS supplier_name VARCHAR(100)',
      'ALTER TABLE grill_transactions ADD COLUMN IF NOT EXISTS transfer_id UUID',
    ]) {
      await grillPool.query(sql);
    }
    ledgerColumnsReady = true;
  } catch (e) {
    if (e?.code !== '42P01') throw e;
  }
}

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
    // Mesa da comanda: só referência para levar o pedido; não muda o status da mesa.
    `ALTER TABLE grill_comandas ADD COLUMN IF NOT EXISTS table_number INTEGER`,
    // Cliente com vários endereços (lista JSON) e documento. Só adiciona colunas, com default.
    `ALTER TABLE grill_customers ADD COLUMN IF NOT EXISTS addresses JSONB NOT NULL DEFAULT '[]'::jsonb`,
    `ALTER TABLE grill_customers ADD COLUMN IF NOT EXISTS document VARCHAR(30)`,
    `ALTER TABLE grill_payment_methods ADD COLUMN IF NOT EXISTS fee_percent DECIMAL(5,2) NOT NULL DEFAULT 0`,
    `ALTER TABLE grill_payment_methods ADD COLUMN IF NOT EXISTS receive_days INTEGER NOT NULL DEFAULT 0`,
    `ALTER TABLE grill_payment_methods ADD COLUMN IF NOT EXISTS bank_account_id UUID`,
    `ALTER TABLE grill_payment_methods ADD COLUMN IF NOT EXISTS allows_change BOOLEAN`, // NULL = padrão do tipo (dinheiro dá troco)
    // Quadro de pedidos (delivery / balcão / ficha). Só adiciona colunas: código antigo continua funcionando.
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS order_type VARCHAR(20) NOT NULL DEFAULT 'delivery'`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS comanda_id UUID`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS order_number INTEGER`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_method_id VARCHAR(64)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_type VARCHAR(50)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS change_for DECIMAL(10,2)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS payment_method_name VARCHAR(100)`,
    // Canal de venda do pedido (telefone, iFood, Rappi...) e o número do pedido no canal externo.
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS sales_channel_id VARCHAR(64)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS sales_channel_name VARCHAR(60)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS external_order_number VARCHAR(40)`,
    // Acréscimo, desconto e observação de entrega lançados na tela de pagamento.
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS surcharge DECIMAL(10,2) NOT NULL DEFAULT 0`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS discount DECIMAL(10,2) NOT NULL DEFAULT 0`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS delivery_notes TEXT`,
    `CREATE TABLE IF NOT EXISTS grill_sales_channels (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_sales_channels_org_name
       ON grill_sales_channels(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_delivery_areas (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(80) NOT NULL,
      fee DECIMAL(10,2) NOT NULL DEFAULT 0,
      min_order DECIMAL(10,2) NOT NULL DEFAULT 0,
      eta_minutes INTEGER,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_delivery_areas_org_name
       ON grill_delivery_areas(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_coupons (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      code VARCHAR(30) NOT NULL,
      type VARCHAR(10) NOT NULL DEFAULT 'percent',
      value DECIMAL(10,2) NOT NULL,
      min_order DECIMAL(10,2) NOT NULL DEFAULT 0,
      valid_from DATE,
      valid_until DATE,
      max_uses INTEGER,
      used_count INTEGER NOT NULL DEFAULT 0,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_coupons_org_code
       ON grill_coupons(organization_slug, code)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS coupon_code VARCHAR(30)`,
    `ALTER TABLE grill_org_settings ADD COLUMN IF NOT EXISTS store_profile JSONB`,
    `ALTER TABLE grill_org_settings ADD COLUMN IF NOT EXISTS fiscal_profile JSONB`,
    `ALTER TABLE grill_org_settings ADD COLUMN IF NOT EXISTS delivery_enabled BOOLEAN NOT NULL DEFAULT true`,
    `ALTER TABLE grill_org_settings ADD COLUMN IF NOT EXISTS table_numbers JSONB`,
    // Acerto de entregadores: diária e comissão padrão, comissão por pedido e ligação com o acerto pago.
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS driver_commission DECIMAL(10,2)`,
    `ALTER TABLE grill_delivery_orders ADD COLUMN IF NOT EXISTS driver_settlement_id UUID`,
    `CREATE TABLE IF NOT EXISTS grill_driver_settlements (
      id UUID PRIMARY KEY,
      organization_slug VARCHAR(100) NOT NULL,
      driver_name VARCHAR(200) NOT NULL,
      period_from DATE NOT NULL,
      period_to DATE NOT NULL,
      deliveries_count INTEGER NOT NULL DEFAULT 0,
      deliveries_total DECIMAL(10,2) NOT NULL DEFAULT 0,
      dailies_count INTEGER NOT NULL DEFAULT 0,
      dailies_total DECIMAL(10,2) NOT NULL DEFAULT 0,
      total DECIMAL(10,2) NOT NULL,
      caixa_id UUID,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_driver_dailies (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      driver_name VARCHAR(200) NOT NULL,
      day DATE NOT NULL,
      amount DECIMAL(10,2) NOT NULL,
      settlement_id UUID,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_driver_dailies_org_driver_day
       ON grill_driver_dailies(organization_slug, lower(driver_name), day)`,
    // Acerto de garçons: garçom da venda (antes só nas observações) e ligação com o acerto pago.
    `ALTER TABLE grill_sales ADD COLUMN IF NOT EXISTS waiter_name VARCHAR(200)`,
    `ALTER TABLE grill_sales ADD COLUMN IF NOT EXISTS waiter_settlement_id UUID`,
    `CREATE TABLE IF NOT EXISTS grill_waiter_settlements (
      id UUID PRIMARY KEY,
      organization_slug VARCHAR(100) NOT NULL,
      waiter_name VARCHAR(200) NOT NULL,
      period_from DATE NOT NULL,
      period_to DATE NOT NULL,
      sales_count INTEGER NOT NULL DEFAULT 0,
      total DECIMAL(10,2) NOT NULL,
      caixa_id UUID,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE TABLE IF NOT EXISTS grill_finance_categories (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      type VARCHAR(10) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `ALTER TABLE grill_finance_categories ADD COLUMN IF NOT EXISTS dre_group VARCHAR(20)`,
    `ALTER TABLE grill_finance_categories ADD COLUMN IF NOT EXISTS color VARCHAR(9)`,
    `ALTER TABLE grill_finance_categories ADD COLUMN IF NOT EXISTS parent_id UUID`,
    `ALTER TABLE grill_finance_categories ADD COLUMN IF NOT EXISTS sort_order INTEGER NOT NULL DEFAULT 0`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_finance_categories_org_name
       ON grill_finance_categories(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_suppliers (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(100) NOT NULL,
      document VARCHAR(14),
      contact VARCHAR(80),
      phone VARCHAR(11),
      email VARCHAR(120),
      notes TEXT,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_suppliers_org_name
       ON grill_suppliers(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_bank_accounts (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      icon VARCHAR(20) NOT NULL DEFAULT 'banco',
      is_default BOOLEAN NOT NULL DEFAULT false,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_bank_accounts_org_name
       ON grill_bank_accounts(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_accounts_payable (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      supplier_id UUID,
      supplier_name VARCHAR(100),
      description VARCHAR(120) NOT NULL,
      category VARCHAR(60),
      amount DECIMAL(10,2) NOT NULL,
      amount_paid DECIMAL(10,2) NOT NULL DEFAULT 0,
      due_date DATE NOT NULL,
      paid_at TIMESTAMP,
      notes TEXT,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_payable_org_due ON grill_accounts_payable(organization_slug, due_date)`,
    // Uma linha por pagamento (baixa total ou parcial). Estorno não apaga: preenche reversed_at.
    // method: caixa | banco | outro | anterior (pago antes desta tabela existir).
    `CREATE TABLE IF NOT EXISTS grill_payable_payments (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      payable_id UUID NOT NULL,
      amount DECIMAL(10,2) NOT NULL,
      paid_on DATE NOT NULL,
      method VARCHAR(10) NOT NULL,
      payment_method VARCHAR(40),
      bank_account_id UUID,
      caixa_id UUID,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW(),
      reversed_at TIMESTAMP,
      reversed_by VARCHAR(255)
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_payable_payments_payable ON grill_payable_payments(payable_id)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_payable_payments_org_day ON grill_payable_payments(organization_slug, paid_on)`,
    // O índice único impede importar duas vezes se duas requisições subirem o schema juntas.
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_payable_payments_legacy ON grill_payable_payments(payable_id) WHERE method = 'anterior'`,
    `INSERT INTO grill_payable_payments (organization_slug, payable_id, amount, paid_on, method, created_at)
     SELECT p.organization_slug, p.id, p.amount_paid,
            COALESCE((p.paid_at - interval '3 hours')::date, LEAST(p.due_date, CURRENT_DATE)), 'anterior',
            COALESCE(p.paid_at, p.created_at)
     FROM grill_accounts_payable p
     WHERE p.amount_paid > 0 AND NOT EXISTS (SELECT 1 FROM grill_payable_payments x WHERE x.payable_id = p.id)
     ON CONFLICT DO NOTHING`,
    `CREATE TABLE IF NOT EXISTS grill_ingredient_groups (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    // Árvore de grupos: subgrupo (parent_id) e se o grupo compõe o CMV. Mudanças aditivas.
    `ALTER TABLE grill_ingredient_groups ADD COLUMN IF NOT EXISTS parent_id UUID`,
    `ALTER TABLE grill_ingredient_groups ADD COLUMN IF NOT EXISTS composes_cmv BOOLEAN NOT NULL DEFAULT true`,
    `DROP INDEX IF EXISTS uq_grill_ingredient_group_name`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_ingredient_group_name_parent ON grill_ingredient_groups(organization_slug, COALESCE(parent_id, '00000000-0000-0000-0000-000000000000'::uuid), lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_ingredients (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      group_id UUID,
      name VARCHAR(100) NOT NULL,
      unit VARCHAR(10) NOT NULL DEFAULT 'un',
      current_stock DECIMAL(12,3) NOT NULL DEFAULT 0,
      min_stock DECIMAL(12,3) NOT NULL DEFAULT 0,
      cost DECIMAL(12,3) NOT NULL DEFAULT 0,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_ingredient_name ON grill_ingredients(organization_slug, lower(name)) WHERE active = true`,
    // Fornecedor principal do ingrediente (opcional). Mudança aditiva.
    `ALTER TABLE grill_ingredients ADD COLUMN IF NOT EXISTS supplier_id UUID`,
    // Movimentações passam a valer também para ingredientes (menu_item_id deixa de ser obrigatório).
    `ALTER TABLE grill_stock_movements ADD COLUMN IF NOT EXISTS ingredient_id UUID`,
    `ALTER TABLE grill_stock_movements ALTER COLUMN menu_item_id DROP NOT NULL`,
    `ALTER TABLE grill_stock_movements ALTER COLUMN quantity TYPE DECIMAL(12,3)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_stock_mov_ingredient ON grill_stock_movements(ingredient_id)`,
    `CREATE TABLE IF NOT EXISTS grill_recipes (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      menu_item_id UUID NOT NULL,
      ingredient_id UUID NOT NULL,
      quantity DECIMAL(12,3) NOT NULL,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_recipe_item ON grill_recipes(menu_item_id, ingredient_id)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_recipe_org ON grill_recipes(organization_slug)`,
    `CREATE TABLE IF NOT EXISTS grill_stock_entries (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      number VARCHAR(30),
      supplier_id UUID,
      supplier_name VARCHAR(100),
      issue_date DATE NOT NULL,
      total DECIMAL(12,2) NOT NULL DEFAULT 0,
      notes TEXT,
      status VARCHAR(20) NOT NULL DEFAULT 'lancada',
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW(),
      cancelled_at TIMESTAMP
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_stock_entry_org ON grill_stock_entries(organization_slug, issue_date)`,
    `CREATE TABLE IF NOT EXISTS grill_stock_entry_items (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      entry_id UUID NOT NULL,
      ingredient_id UUID NOT NULL,
      quantity DECIMAL(12,3) NOT NULL,
      unit_cost DECIMAL(12,3) NOT NULL DEFAULT 0
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_stock_entry_items ON grill_stock_entry_items(entry_id)`,
    `CREATE TABLE IF NOT EXISTS grill_purchase_orders (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      order_number INTEGER NOT NULL,
      supplier_id UUID,
      supplier_name VARCHAR(100),
      status VARCHAR(20) NOT NULL DEFAULT 'rascunho',
      expected_date DATE,
      total DECIMAL(12,2) NOT NULL DEFAULT 0,
      notes TEXT,
      entry_id UUID,
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW(),
      sent_at TIMESTAMP,
      received_at TIMESTAMP
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_purchase_order_number ON grill_purchase_orders(organization_slug, order_number)`,
    `CREATE TABLE IF NOT EXISTS grill_purchase_order_items (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      order_id UUID NOT NULL,
      ingredient_id UUID NOT NULL,
      quantity DECIMAL(12,3) NOT NULL,
      unit_cost DECIMAL(12,3) NOT NULL DEFAULT 0
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_purchase_order_items ON grill_purchase_order_items(order_id)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_delivery_driver_settlement
       ON grill_delivery_orders(organization_slug, driver_settlement_id)`,
    `CREATE TABLE IF NOT EXISTS grill_delivery_drivers (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_delivery_drivers_org_name
       ON grill_delivery_drivers(organization_slug, lower(name))`,
    // Diária e comissão padrão: só depois do CREATE da tabela (antes quebrava em banco novo).
    `ALTER TABLE grill_delivery_drivers ADD COLUMN IF NOT EXISTS daily_rate DECIMAL(10,2) NOT NULL DEFAULT 0`,
    `ALTER TABLE grill_delivery_drivers ADD COLUMN IF NOT EXISTS default_commission DECIMAL(10,2) NOT NULL DEFAULT 0`,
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
    `ALTER TABLE grill_menu_items ADD COLUMN IF NOT EXISTS option_groups JSONB DEFAULT '[]'::jsonb`,
    // Grupos de opções globais (fonte da verdade); grill_menu_items.option_groups é só a projeção lida pelo PDV.
    `CREATE TABLE IF NOT EXISTS grill_option_groups (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      nome VARCHAR(255) NOT NULL,
      tipo VARCHAR(20) NOT NULL DEFAULT 'adicional',
      obrigatorio BOOLEAN NOT NULL DEFAULT false,
      min INTEGER NOT NULL DEFAULT 0,
      max INTEGER NOT NULL DEFAULT 0,
      ativo BOOLEAN NOT NULL DEFAULT true,
      opcoes JSONB NOT NULL DEFAULT '[]'::jsonb,
      produto_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
      created_at TIMESTAMP DEFAULT NOW(),
      updated_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_option_groups_org ON grill_option_groups(organization_slug)`,
    // Variações/adicionais escolhidos na linha (snapshot): alimenta o painel "Opções" de Itens vendidos.
    `ALTER TABLE grill_sale_items ADD COLUMN IF NOT EXISTS options JSONB DEFAULT '[]'::jsonb`,
    // Quanto saiu do estoque do produto nesta linha (a baixa para em zero): é o que volta no cancelamento.
    // NULL = venda anterior a este controle, que não mexe no estoque ao cancelar ou editar.
    `ALTER TABLE grill_sale_items ADD COLUMN IF NOT EXISTS stock_deducted DECIMAL(10,2)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closing_summary JSONB`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closed_by VARCHAR(255)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS opening_notes TEXT`,
    `ALTER TABLE grill_caixa_movements ADD COLUMN IF NOT EXISTS related_caixa_id UUID`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closing_notes TEXT`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closing_counted JSONB`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS previous_balance DECIMAL(10,2)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS opening_difference DECIMAL(10,2)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS opened_by_name VARCHAR(255)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS closed_by_name VARCHAR(255)`,
    `ALTER TABLE grill_caixas ADD COLUMN IF NOT EXISTS cash_difference DECIMAL(10,2)`,
    `CREATE TABLE IF NOT EXISTS grill_caixa_deleted (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(255) NOT NULL,
      caixa_id UUID NOT NULL,
      deleted_by VARCHAR(255),
      deleted_at TIMESTAMP DEFAULT NOW(),
      snapshot JSONB NOT NULL
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sales_org_date ON grill_sales(organization_slug, created_at)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sales_modality ON grill_sales(organization_slug, modality)`,
    // Franquia: a franqueadora (organização) enxerga as unidades ligadas a ela. Cada unidade tem uma só franqueadora.
    `CREATE TABLE IF NOT EXISTS grill_franchise_units (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      franchisor_org_slug VARCHAR(100) NOT NULL,
      unit_org_slug VARCHAR(100) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_franchise_unit ON grill_franchise_units(unit_org_slug)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_franchise_franchisor ON grill_franchise_units(franchisor_org_slug)`,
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
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS cancel_reason VARCHAR(200)`,
    `ALTER TYPE "OrderStatus" ADD VALUE IF NOT EXISTS 'cancelado'`,
    // Cancelamento de mesa: quem cancelou, garçom/identificação da hora e turno do caixa.
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS cancelled_by VARCHAR(255)`,
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS cancel_waiter_name VARCHAR(200)`,
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS cancel_ident VARCHAR(120)`,
    `ALTER TABLE grill_orders ADD COLUMN IF NOT EXISTS cancel_caixa_id UUID`,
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
    `ALTER TABLE grill_print_jobs ADD COLUMN IF NOT EXISTS attempts INTEGER NOT NULL DEFAULT 0`,
    // Pagamento parcial/dividido de mesa (aditivo: código antigo ignora estas tabelas/colunas).
    `ALTER TABLE grill_tables ADD COLUMN IF NOT EXISTS guest_count INTEGER DEFAULT 0`,
    `ALTER TABLE grill_tables ADD COLUMN IF NOT EXISTS ident VARCHAR(120)`,
    `CREATE TABLE IF NOT EXISTS grill_table_payments (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      table_id UUID NOT NULL,
      table_number INTEGER NOT NULL,
      payment_method_id UUID,
      payment_method_name VARCHAR(100),
      payment_type VARCHAR(50),
      is_on_credit BOOLEAN DEFAULT false,
      amount DECIMAL(10,2) NOT NULL,
      allocations JSONB NOT NULL DEFAULT '[]',
      created_by VARCHAR(255),
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_table_payments_table ON grill_table_payments(table_id)`,
    // Autoria de fiado e desconto (aditivo).
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS customer_id UUID`,
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS discount DECIMAL(10,2) DEFAULT 0`,
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS discount_reason VARCHAR(200)`,
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS discount_by VARCHAR(255)`,
    // Acréscimo e serviço ajustado à mão voltam ao reabrir a conta (aditivo).
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS surcharge DECIMAL(10,2) DEFAULT 0`,
    `ALTER TABLE grill_table_payments ADD COLUMN IF NOT EXISTS service_override DECIMAL(10,2)`,
    `ALTER TABLE grill_sales ADD COLUMN IF NOT EXISTS discount_reason VARCHAR(200)`,
    `ALTER TABLE grill_sales ADD COLUMN IF NOT EXISTS discount_by VARCHAR(255)`,
    `ALTER TABLE grill_accounts_receivable ADD COLUMN IF NOT EXISTS created_by VARCHAR(255)`,
    `CREATE TABLE IF NOT EXISTS grill_sale_payments (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      sale_id UUID NOT NULL,
      payment_method_id UUID,
      payment_method_name VARCHAR(100),
      payment_type VARCHAR(50),
      is_on_credit BOOLEAN DEFAULT false,
      amount DECIMAL(10,2) NOT NULL,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sale_payments_sale ON grill_sale_payments(sale_id)`,
    `CREATE INDEX IF NOT EXISTS idx_grill_sale_items_sale ON grill_sale_items(sale_id)`,
    // Cadastros da loja: motivos de cancelamento, status da venda e turnos (aditivo).
    `CREATE TABLE IF NOT EXISTS grill_cancel_reasons (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(60) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      is_default BOOLEAN NOT NULL DEFAULT false,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_cancel_reasons_org_name
       ON grill_cancel_reasons(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_sale_statuses (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(40) NOT NULL,
      color VARCHAR(7) NOT NULL DEFAULT '#6B7280',
      active BOOLEAN NOT NULL DEFAULT true,
      is_default BOOLEAN NOT NULL DEFAULT false,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_sale_statuses_org_name
       ON grill_sale_statuses(organization_slug, lower(name))`,
    `CREATE TABLE IF NOT EXISTS grill_shifts (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_slug VARCHAR(100) NOT NULL,
      name VARCHAR(40) NOT NULL,
      start_time VARCHAR(5) NOT NULL,
      end_time VARCHAR(5) NOT NULL,
      active BOOLEAN NOT NULL DEFAULT true,
      is_default BOOLEAN NOT NULL DEFAULT false,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TIMESTAMP DEFAULT NOW()
    )`,
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_grill_shifts_org_name
       ON grill_shifts(organization_slug, lower(name))`,
  ];

  for (const sql of statements) {
    await grillPool.query(sql);
  }

  schemaReady = true;
  await ensureLedgerColumns();
}

// Frente de caixa = um caixa aberto por operador. Com userEmail prefere o caixa aberto por ele;
// sem caixa próprio (ou sem e-mail) cai no mais recente da loja, como era antes do multi-frente.
export async function getOpenCaixa(orgSlug, userEmail = null) {
  // No reenvio da fila offline vale a frente de quem fez a operação.
  const owner = offlineOperator() || userEmail;
  const email = owner ? String(owner).trim().toLowerCase() : null;
  const { rows } = await grillPool.query(
    `SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = 'aberto'
     ORDER BY (CASE WHEN $2::text IS NOT NULL AND LOWER(opened_by) = $2::text THEN 0 ELSE 1 END),
              opened_at DESC LIMIT 1`,
    [orgSlug, email]
  );
  return rows[0] || null;
}

export async function listOpenCaixas(orgSlug) {
  const { rows } = await grillPool.query(
    `SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = 'aberto'
     ORDER BY opened_at ASC`,
    [orgSlug]
  );
  return rows;
}

export const CAIXA_FECHADO_MSG = 'Abra o caixa para iniciar as operações de venda.';

export async function requireOpenCaixa(orgSlug, userEmail = null) {
  await ensureGrillPdvSchema();
  const caixa = await getOpenCaixa(orgSlug, userEmail);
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
    return { service_fee_percent: 10, service_fee_enabled: true, delivery_enabled: true };
  }
  return rows[0];
}

export async function collectTableItems(orgSlug, tableNumber, db = grillPool) {
  const tableRes = await db.query(
    'SELECT id, current_total FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
    [orgSlug, tableNumber]
  );
  if (tableRes.rows.length === 0) return { items: [], subtotal: 0, tableId: null };

  const tableId = tableRes.rows[0].id;
  const ordersRes = await db.query(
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
        options: item.opcoes,
      });
    }
  }

  const subtotal = items.reduce((s, i) => s + i.unitPrice * i.quantity, 0);
  return { items, subtotal, tableId };
}

/** Pagamentos parciais já registrados na mesa (camelCase para as regras puras). */
export async function listTablePaymentRows(tableId, db = grillPool) {
  if (!tableId) return [];
  await ensureGrillPdvSchema();
  const { rows } = await db.query(
    `SELECT id, payment_method_id, payment_method_name, payment_type, is_on_credit, amount, allocations, created_at,
            customer_id, discount, discount_reason, discount_by, created_by, surcharge, service_override
     FROM grill_table_payments WHERE table_id = $1 ORDER BY created_at ASC`,
    [tableId]
  );
  return rows.map((r) => ({
    id: r.id,
    paymentMethodId: r.payment_method_id,
    customerId: r.customer_id,
    discount: Number(r.discount) || 0,
    discountReason: r.discount_reason,
    discountBy: r.discount_by,
    createdBy: r.created_by,
    surcharge: Number(r.surcharge) || 0,
    serviceOverride: r.service_override == null ? null : Number(r.service_override),
    paymentMethodName: r.payment_method_name,
    paymentType: r.payment_type,
    isOnCredit: r.is_on_credit === true,
    amount: Number(r.amount) || 0,
    allocations: typeof r.allocations === 'string' ? JSON.parse(r.allocations) : r.allocations || [],
    createdAt: r.created_at,
  }));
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
  payments,
  waiterName,
  discountReason,
  discountBy,
  // Quem fecha dentro de uma transação passa o cliente dela e o caixa já lido.
  db = grillPool,
  openCaixa = null,
}) {
  await ensureGrillPdvSchema();
  closedBy = offlineOperator() || closedBy;
  const ageMs = offlineAgeMs();
  const caixa = openCaixa || await requireOpenCaixa(orgSlug, closedBy);

  // `payments` (opcional): venda com uma ou várias formas de pagamento (mesa dividida).
  const pays = Array.isArray(payments) && payments.length > 0 ? payments : null;
  if (pays) {
    const label = salePaymentLabel(pays);
    paymentMethodId = label.id;
    paymentMethodName = label.name;
    paymentType = label.type;
    isOnCredit = pays.every((p) => p.isOnCredit);
  }

  const saleRes = await db.query(
    `INSERT INTO grill_sales (
      organization_slug, modality, reference_id, table_number, comanda_number, customer_id,
      subtotal, service_fee, discount, total, payment_method_id, payment_method_name,
      payment_type, is_on_credit, caixa_id, closed_by, notes, status, waiter_name, discount_reason, discount_by,
      created_at
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,'closed',$18,$19,$20,
      COALESCE(NOW() - $21::double precision * INTERVAL '1 millisecond', NOW()))
    RETURNING id`,
    [
      orgSlug, modality, referenceId || null, tableNumber || null, comandaNumber || null,
      customerId || null, subtotal, serviceFee, discount, total,
      paymentMethodId || null, paymentMethodName || null, paymentType || null,
      isOnCredit || false, caixa?.id || null, closedBy || null, notes || null, waiterName || null,
      discountReason || null, discountBy || null, ageMs,
    ]
  );
  const saleId = saleRes.rows[0].id;

  for (const item of items) {
    const itemRes = await db.query(
      `INSERT INTO grill_sale_items (sale_id, menu_item_id, product_name, quantity, unit_price, unit_cost, observation, options)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8::jsonb) RETURNING id`,
      [
        saleId, item.menuItemId || null, item.productName, item.quantity,
        item.unitPrice, item.unitCost || 0, item.observation || null,
        JSON.stringify(normalizeChosenOptions(item.options)),
      ]
    );

    if (item.menuItemId) {
      await deductSaleItemStock(db, orgSlug, itemRes.rows[0].id, item.menuItemId, item.quantity);
    }
  }

  if (pays) {
    for (const p of pays) {
      await db.query(
        `INSERT INTO grill_sale_payments (sale_id, payment_method_id, payment_method_name, payment_type, is_on_credit, amount)
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [saleId, p.paymentMethodId || null, p.paymentMethodName || null, p.paymentType || null, Boolean(p.isOnCredit), p.amount]
      );
    }
  }

  // O movimento registra tudo que foi recebido; na gaveta (saldo) só entra dinheiro.
  const received = pays ? pays.filter((p) => !p.isOnCredit).reduce((s, p) => s + p.amount, 0) : total;
  if (caixa && (pays ? received > 0 : !isOnCredit)) {
    const cash = cashPortion({ paymentType, paymentMethodName, isOnCredit, total }, pays || []);
    await db.query(
      `UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2`,
      [cash, caixa.id]
    );
    await db.query(
      `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by, created_at)
       VALUES ($1,$2,'venda',$3,$4,$5,$6, COALESCE(NOW() - $7::double precision * INTERVAL '1 millisecond', NOW()))`,
      [orgSlug, caixa.id, received, [`Venda ${modality}`, paymentMethodName].filter(Boolean).join(' · '), saleId, closedBy || null, ageMs]
    );
  }

  if (pays) {
    for (const p of pays.filter((x) => x.isOnCredit)) {
      await db.query(
        `INSERT INTO grill_accounts_receivable (organization_slug, customer_id, sale_id, amount, status, created_by, customer_name)
         VALUES ($1,$2,$3,$4,'open',$5,
           (SELECT name FROM grill_customers WHERE id = $2 AND organization_slug = $1))`,
        [orgSlug, p.customerId || customerId || null, saleId, p.amount, p.createdBy || closedBy || null]
      );
    }
  } else if (isOnCredit) {
    await db.query(
      `INSERT INTO grill_accounts_receivable (organization_slug, customer_id, sale_id, amount, status, created_by)
       VALUES ($1,$2,$3,$4,'open',$5)`,
      [orgSlug, customerId || null, saleId, total, closedBy || null]
    );
  }

  return saleId;
}

/** Baixa o estoque do produto e anota na linha da venda quanto saiu de fato. */
export async function deductSaleItemStock(db, orgSlug, saleItemId, menuItemId, quantity) {
  await db.query(
    `WITH antes AS (
       SELECT id, GREATEST(COALESCE(estoque_atual, 0), 0) AS saldo FROM grill_menu_items
       WHERE id = $1 AND organization_slug = $2 FOR UPDATE
     ), baixa AS (
       UPDATE grill_menu_items m SET estoque_atual = GREATEST(m.estoque_atual - $3::numeric, 0), updated_at = NOW()
       FROM antes WHERE m.id = antes.id
     )
     UPDATE grill_sale_items
     SET stock_deducted = LEAST($3::numeric, COALESCE((SELECT saldo::numeric FROM antes), 0))
     WHERE id = $4`,
    [menuItemId, orgSlug, quantity, saleItemId]
  );
}

/** Devolve ao estoque o que a venda baixou. Zera a anotação, então repetir não devolve em dobro. */
export async function returnSaleStock(db, orgSlug, saleId) {
  await db.query(
    `WITH itens AS (
       SELECT id, menu_item_id, stock_deducted FROM grill_sale_items
       WHERE sale_id = $1 AND stock_deducted > 0 FOR UPDATE
     ), zerar AS (
       UPDATE grill_sale_items si SET stock_deducted = 0 FROM itens WHERE si.id = itens.id
     )
     UPDATE grill_menu_items m SET estoque_atual = m.estoque_atual + t.qtd, updated_at = NOW()
     FROM (SELECT menu_item_id, SUM(stock_deducted) AS qtd FROM itens GROUP BY menu_item_id) t
     WHERE m.id = t.menu_item_id AND m.organization_slug = $2`,
    [saleId, orgSlug]
  );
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
