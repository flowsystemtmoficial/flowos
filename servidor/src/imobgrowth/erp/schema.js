// ImobGrowth ERP — tabelas de aluguéis: pessoas, contratos, parcelas e repasses.
// Aditivo. Espelhado em scripts/migrations/imobgrowth.sql.

export const IMOB_ERP_SQL = `
CREATE TABLE IF NOT EXISTS ig_people (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(160) NOT NULL,
  document VARCHAR(14),
  email VARCHAR(255),
  phone VARCHAR(40),
  pix_key VARCHAR(160),
  address VARCHAR(255),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_people_tenant ON ig_people(tenant_id, name);

CREATE TABLE IF NOT EXISTS ig_rent_contracts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  property_title VARCHAR(200) NOT NULL,
  renter_id UUID NOT NULL REFERENCES ig_people(id),
  guarantor_id UUID REFERENCES ig_people(id),
  status VARCHAR(10) NOT NULL DEFAULT 'active',
  start_date DATE NOT NULL,
  end_date DATE,
  term_months SMALLINT NOT NULL,
  rent_amount NUMERIC(12,2) NOT NULL,
  condo_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  iptu_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  due_day SMALLINT NOT NULL,
  billing_mode VARCHAR(8) NOT NULL DEFAULT 'arrears',
  admin_fee_percent NUMERIC(5,2) NOT NULL DEFAULT 0,
  intermediation_percent NUMERIC(6,2) NOT NULL DEFAULT 0,
  adjust_index VARCHAR(8) NOT NULL DEFAULT 'igpm',
  guarantee VARCHAR(10) NOT NULL DEFAULT 'none',
  guaranteed_payout BOOLEAN NOT NULL DEFAULT FALSE,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_rent_contracts_tenant ON ig_rent_contracts(tenant_id, status);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_rent_contracts_active ON ig_rent_contracts(property_id) WHERE status = 'active';

CREATE TABLE IF NOT EXISTS ig_rent_contract_owners (
  contract_id UUID NOT NULL REFERENCES ig_rent_contracts(id) ON DELETE CASCADE,
  person_id UUID NOT NULL REFERENCES ig_people(id),
  share_percent NUMERIC(5,2) NOT NULL,
  PRIMARY KEY (contract_id, person_id)
);

CREATE TABLE IF NOT EXISTS ig_rent_charges (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  contract_id UUID NOT NULL REFERENCES ig_rent_contracts(id) ON DELETE CASCADE,
  competence CHAR(7) NOT NULL,
  due_date DATE NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'open',
  paid_on DATE,
  paid_amount NUMERIC(12,2),
  paid_method VARCHAR(12),
  irrf_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (contract_id, competence)
);
CREATE INDEX IF NOT EXISTS idx_ig_rent_charges_tenant ON ig_rent_charges(tenant_id, due_date);

CREATE TABLE IF NOT EXISTS ig_rent_charge_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  charge_id UUID NOT NULL REFERENCES ig_rent_charges(id) ON DELETE CASCADE,
  kind VARCHAR(8) NOT NULL,
  description VARCHAR(160),
  amount NUMERIC(12,2) NOT NULL,
  destination VARCHAR(6) NOT NULL DEFAULT 'owner',
  position SMALLINT NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_ig_rent_charge_items_charge ON ig_rent_charge_items(charge_id);

CREATE TABLE IF NOT EXISTS ig_owner_payouts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  charge_id UUID NOT NULL REFERENCES ig_rent_charges(id) ON DELETE CASCADE,
  person_id UUID NOT NULL REFERENCES ig_people(id),
  share_percent NUMERIC(5,2) NOT NULL,
  gross NUMERIC(12,2) NOT NULL,
  admin_fee NUMERIC(12,2) NOT NULL DEFAULT 0,
  intermediation_fee NUMERIC(12,2) NOT NULL DEFAULT 0,
  irrf NUMERIC(12,2) NOT NULL DEFAULT 0,
  expenses NUMERIC(12,2) NOT NULL DEFAULT 0,
  expenses_note VARCHAR(500),
  net NUMERIC(12,2) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'pending',
  paid_on DATE,
  paid_method VARCHAR(12),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (charge_id, person_id)
);
CREATE INDEX IF NOT EXISTS idx_ig_owner_payouts_tenant ON ig_owner_payouts(tenant_id, status);

-- Fase 2: cobrança.
ALTER TABLE ig_rent_contracts ADD COLUMN IF NOT EXISTS late_fine_percent NUMERIC(5,2) NOT NULL DEFAULT 10;
ALTER TABLE ig_rent_contracts ADD COLUMN IF NOT EXISTS interest_month_percent NUMERIC(5,2) NOT NULL DEFAULT 1;
ALTER TABLE ig_rent_contracts ADD COLUMN IF NOT EXISTS early_discount_percent NUMERIC(5,2) NOT NULL DEFAULT 0;
ALTER TABLE ig_rent_contracts ADD COLUMN IF NOT EXISTS termination_fine_months NUMERIC(4,1) NOT NULL DEFAULT 3;
ALTER TABLE ig_rent_contracts ADD COLUMN IF NOT EXISTS last_adjusted_on DATE;
ALTER TABLE ig_rent_charge_items ADD COLUMN IF NOT EXISTS auto BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS last_rent_reminder_on DATE;
CREATE TABLE IF NOT EXISTS ig_rent_contacts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  charge_id UUID NOT NULL REFERENCES ig_rent_charges(id) ON DELETE CASCADE,
  note VARCHAR(500) NOT NULL,
  created_by VARCHAR(255),
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_rent_contacts_charge ON ig_rent_contacts(charge_id, created_at DESC);
CREATE TABLE IF NOT EXISTS ig_rent_adjustments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  contract_id UUID NOT NULL REFERENCES ig_rent_contracts(id) ON DELETE CASCADE,
  percent NUMERIC(7,4) NOT NULL,
  old_amount NUMERIC(12,2) NOT NULL,
  new_amount NUMERIC(12,2) NOT NULL,
  from_competence CHAR(7) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Fase 3: financeiro.
CREATE TABLE IF NOT EXISTS ig_accounts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(120) NOT NULL,
  kind VARCHAR(8) NOT NULL,
  system_key VARCHAR(30),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE (tenant_id, system_key)
);
CREATE TABLE IF NOT EXISTS ig_bank_accounts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(120) NOT NULL,
  opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_entries (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  account_id UUID NOT NULL REFERENCES ig_accounts(id),
  bank_account_id UUID REFERENCES ig_bank_accounts(id),
  direction VARCHAR(3) NOT NULL,
  description VARCHAR(200) NOT NULL,
  amount NUMERIC(14,2) NOT NULL,
  competence_date DATE NOT NULL,
  due_date DATE NOT NULL,
  paid_on DATE,
  cash BOOLEAN NOT NULL DEFAULT TRUE,
  source VARCHAR(14) NOT NULL DEFAULT 'manual',
  source_id UUID,
  series_id UUID,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, source, source_id)
);
CREATE INDEX IF NOT EXISTS idx_ig_entries_due ON ig_entries(tenant_id, due_date);
CREATE TABLE IF NOT EXISTS ig_bank_transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  bank_account_id UUID NOT NULL REFERENCES ig_bank_accounts(id) ON DELETE CASCADE,
  fitid VARCHAR(120) NOT NULL,
  posted_on DATE NOT NULL,
  amount NUMERIC(14,2) NOT NULL,
  memo VARCHAR(200),
  entry_id UUID REFERENCES ig_entries(id) ON DELETE SET NULL,
  UNIQUE (bank_account_id, fitid)
);

-- Fase 4: fiscal e organização.
CREATE TABLE IF NOT EXISTS ig_service_notes (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  ref VARCHAR(60) NOT NULL,
  number VARCHAR(40) NOT NULL,
  issued_on DATE NOT NULL,
  url VARCHAR(500),
  PRIMARY KEY (tenant_id, ref)
);
CREATE TABLE IF NOT EXISTS ig_sale_documents (
  proposal_id UUID PRIMARY KEY REFERENCES ig_proposals(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  seller_document VARCHAR(14),
  buyer_document VARCHAR(14)
);
CREATE TABLE IF NOT EXISTS ig_checklist_templates (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(120) NOT NULL,
  items JSONB NOT NULL DEFAULT '[]'::jsonb
);
CREATE TABLE IF NOT EXISTS ig_contract_checklist (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  contract_id UUID NOT NULL REFERENCES ig_rent_contracts(id) ON DELETE CASCADE,
  checklist VARCHAR(120) NOT NULL,
  label VARCHAR(200) NOT NULL,
  done BOOLEAN NOT NULL DEFAULT FALSE,
  url VARCHAR(500),
  position SMALLINT NOT NULL DEFAULT 0
);
ALTER TABLE ig_members ADD COLUMN IF NOT EXISTS can_erp BOOLEAN NOT NULL DEFAULT FALSE;

-- Cobrança por boleto e Pix (Asaas da própria imobiliária) e régua por e-mail.
CREATE TABLE IF NOT EXISTS ig_gateway_accounts (
  tenant_id UUID PRIMARY KEY REFERENCES ig_tenants(id) ON DELETE CASCADE,
  environment VARCHAR(8) NOT NULL,
  api_key_sealed TEXT NOT NULL,
  webhook_token VARCHAR(64) NOT NULL,
  webhook_id VARCHAR(60),
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE ig_people ADD COLUMN IF NOT EXISTS gateway_customer_id VARCHAR(60);
ALTER TABLE ig_rent_charges ADD COLUMN IF NOT EXISTS gateway_id VARCHAR(60);
ALTER TABLE ig_rent_charges ADD COLUMN IF NOT EXISTS gateway_url VARCHAR(500);
ALTER TABLE ig_rent_charges ADD COLUMN IF NOT EXISTS gateway_total NUMERIC(12,2);
ALTER TABLE ig_rent_charges ADD COLUMN IF NOT EXISTS gateway_due DATE;
ALTER TABLE ig_rent_charges ADD COLUMN IF NOT EXISTS gateway_paid BOOLEAN NOT NULL DEFAULT FALSE;
CREATE INDEX IF NOT EXISTS idx_ig_rent_charges_gateway ON ig_rent_charges(tenant_id, gateway_id);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS rent_email_reminders BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS ig_rent_reminders (
  charge_id UUID NOT NULL REFERENCES ig_rent_charges(id) ON DELETE CASCADE,
  kind VARCHAR(8) NOT NULL,
  sent_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (charge_id, kind)
);
`;
