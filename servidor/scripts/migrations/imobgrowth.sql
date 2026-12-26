-- ImobGrowth: clientes (tenants), imóveis, leads, suporte, catálogo de planos e cobrança PIX.
-- Aditivo e idempotente. Espelha IMOB_SCHEMA_SQL (src/imobgrowth/service.js) e IMOB_BILLING_SQL
-- (src/imobgrowth/billing.js), que a API também aplica no boot. Ao mudar o schema, atualize os três.
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS ig_tenants (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  slug VARCHAR(60) UNIQUE NOT NULL,
  name VARCHAR(160) NOT NULL,
  owner_name VARCHAR(160),
  email VARCHAR(255),
  whatsapp VARCHAR(40),
  creci VARCHAR(40),
  creci_state VARCHAR(4),
  city VARCHAR(120),
  logo_url TEXT,
  primary_color VARCHAR(7) DEFAULT '#0EA5E9',
  about TEXT,
  custom_domain VARCHAR(253) UNIQUE,
  status VARCHAR(20) NOT NULL DEFAULT 'active',
  created_by VARCHAR(255),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Domínio do app web white-label (separado do domínio do site).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS app_domain VARCHAR(253);
CREATE UNIQUE INDEX IF NOT EXISTS ux_ig_tenants_app_domain ON ig_tenants(app_domain);

CREATE TABLE IF NOT EXISTS ig_properties (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  slug VARCHAR(90) NOT NULL,
  title VARCHAR(200) NOT NULL,
  purpose VARCHAR(10) NOT NULL DEFAULT 'sale',
  property_type VARCHAR(20) NOT NULL DEFAULT 'apartment',
  status VARCHAR(20) NOT NULL DEFAULT 'available',
  price NUMERIC(14,2) DEFAULT 0,
  condo_fee NUMERIC(12,2) DEFAULT 0,
  iptu NUMERIC(12,2) DEFAULT 0,
  area_m2 NUMERIC(10,2) DEFAULT 0,
  bedrooms INTEGER DEFAULT 0,
  suites INTEGER DEFAULT 0,
  bathrooms INTEGER DEFAULT 0,
  parking_spots INTEGER DEFAULT 0,
  neighborhood VARCHAR(160),
  city VARCHAR(120),
  state VARCHAR(4),
  address VARCHAR(255),
  description TEXT,
  photo_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
  featured BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, slug)
);
CREATE INDEX IF NOT EXISTS idx_ig_properties_tenant ON ig_properties(tenant_id, status);

-- Plano e cobrança + atividade do cliente.
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS plan_name VARCHAR(80);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS monthly_fee NUMERIC(12,2) NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS setup_fee NUMERIC(12,2) NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS billing_day SMALLINT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS started_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS payment_status VARCHAR(20) NOT NULL DEFAULT 'em_dia';
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS canceled_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS billing_notes TEXT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ;

-- Marca do app white-label.
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS app_name VARCHAR(80);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS secondary_color VARCHAR(7);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS login_video_url TEXT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS theme_mode VARCHAR(10) NOT NULL DEFAULT 'dark';

-- Leads do site do corretor.
CREATE TABLE IF NOT EXISTS ig_leads (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  name VARCHAR(160),
  phone VARCHAR(40),
  email VARCHAR(255),
  message TEXT,
  source VARCHAR(20) NOT NULL DEFAULT 'form',
  status VARCHAR(20) NOT NULL DEFAULT 'novo',
  notes TEXT,
  client_key VARCHAR(64),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_leads_tenant ON ig_leads(tenant_id, created_at DESC);

-- Suporte.
CREATE TABLE IF NOT EXISTS ig_support_settings (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  whatsapp VARCHAR(20),
  photo_url TEXT,
  display_name VARCHAR(80),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_support_tickets (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  subject VARCHAR(140) NOT NULL,
  message TEXT NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'open',
  admin_reply TEXT,
  replied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_support_tickets_tenant ON ig_support_tickets(tenant_id, created_at DESC);

-- Catálogo de planos do site (singleton).
CREATE TABLE IF NOT EXISTS ig_plan_catalog (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  draft JSONB,
  published JSONB,
  published_at TIMESTAMPTZ,
  published_by VARCHAR(160),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS plan_id VARCHAR(60);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS site_enabled BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS onboarding_done TEXT[] NOT NULL DEFAULT '{}';

-- Cobrança mensal por PIX (isolada de gt_invoices).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS trial_ends_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS source_lead_id UUID;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_source_lead ON ig_tenants(source_lead_id) WHERE source_lead_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS ig_invoices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  reference_month CHAR(7) NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  due_date DATE NOT NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'pending',
  payment_id TEXT,
  old_payment_ids TEXT[] NOT NULL DEFAULT '{}',
  pix_code TEXT,
  pix_qr_base64 TEXT,
  pix_created_at TIMESTAMPTZ,
  mp_account SMALLINT,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, reference_month)
);
CREATE INDEX IF NOT EXISTS idx_ig_invoices_payment ON ig_invoices(payment_id);

-- CRM: linha do tempo, visitas/tarefas e lembrete diário (src/imobgrowth/crm.js).
CREATE TABLE IF NOT EXISTS ig_lead_events (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL REFERENCES ig_leads(id) ON DELETE CASCADE,
  kind VARCHAR(20) NOT NULL,
  detail TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_lead_events_lead ON ig_lead_events(tenant_id, lead_id, created_at DESC);

CREATE TABLE IF NOT EXISTS ig_tasks (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID REFERENCES ig_leads(id) ON DELETE CASCADE,
  kind VARCHAR(12) NOT NULL DEFAULT 'followup',
  title VARCHAR(160) NOT NULL,
  due_at TIMESTAMPTZ NOT NULL,
  done_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_tasks_open ON ig_tasks(tenant_id, due_at) WHERE done_at IS NULL;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS last_task_reminder_on DATE;

-- Captação automática, origem/consentimento e CEP (src/imobgrowth/inbound.js).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_token VARCHAR(64);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_lead_token ON ig_tenants(lead_token) WHERE lead_token IS NOT NULL;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS external_id VARCHAR(120);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_source VARCHAR(80);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_medium VARCHAR(80);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_campaign VARCHAR(120);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS consent_at TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_leads_external ON ig_leads(tenant_id, source, external_id) WHERE external_id IS NOT NULL;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS zip_code VARCHAR(8);

-- Equipe, roleta e responsável pelo lead (src/imobgrowth/team.js).
CREATE TABLE IF NOT EXISTS ig_members (
  user_id VARCHAR(64) PRIMARY KEY,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(160),
  in_rotation BOOLEAN NOT NULL DEFAULT TRUE,
  last_assigned_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_members_tenant ON ig_members(tenant_id);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_rotation BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS assigned_to VARCHAR(64);
ALTER TABLE ig_tasks ADD COLUMN IF NOT EXISTS assigned_to VARCHAR(64);
CREATE INDEX IF NOT EXISTS idx_ig_leads_assigned ON ig_leads(tenant_id, assigned_to);

-- Propostas, proprietário e comissão (src/imobgrowth/deals.js).
CREATE TABLE IF NOT EXISTS ig_property_owners (
  property_id UUID PRIMARY KEY REFERENCES ig_properties(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  owner_name VARCHAR(160),
  owner_phone VARCHAR(40),
  owner_email VARCHAR(255),
  captor_id VARCHAR(64),
  commission_percent NUMERIC(5,2),
  notes TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_proposals (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL REFERENCES ig_leads(id) ON DELETE CASCADE,
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'offer',
  amount NUMERIC(14,2) NOT NULL,
  conditions TEXT,
  status VARCHAR(10) NOT NULL DEFAULT 'pending',
  commission_percent NUMERIC(5,2) NOT NULL DEFAULT 0,
  broker_percent NUMERIC(5,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  decided_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_ig_proposals_lead ON ig_proposals(tenant_id, lead_id, created_at DESC);

-- Assistente e limite de uso de IA (src/imobgrowth/ai.js).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS ai_assistant BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS ai_outreach BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS ai_handoff_at TIMESTAMPTZ;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS mcp_token_hash VARCHAR(64);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_mcp_token ON ig_tenants(mcp_token_hash) WHERE mcp_token_hash IS NOT NULL;
CREATE TABLE IF NOT EXISTS ig_ai_usage (
  id BIGSERIAL PRIMARY KEY,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  kind VARCHAR(20) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_ai_usage_tenant ON ig_ai_usage(tenant_id, created_at);

-- Medição do site, blog e lançamentos (src/imobgrowth/content.js).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS ga_id VARCHAR(30);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS pixel_id VARCHAR(30);
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS price_reduced_at TIMESTAMPTZ;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS banner_url VARCHAR(1000);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS banner_link VARCHAR(1000);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS team_on_site BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS ig_redirects (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  from_path VARCHAR(500) NOT NULL,
  to_path VARCHAR(500) NOT NULL,
  PRIMARY KEY (tenant_id, from_path)
);
CREATE TABLE IF NOT EXISTS ig_posts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  slug VARCHAR(120) NOT NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'post',
  title VARCHAR(160) NOT NULL,
  excerpt VARCHAR(300),
  body TEXT NOT NULL,
  cover_url VARCHAR(1000),
  published BOOLEAN NOT NULL DEFAULT FALSE,
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, slug)
);

-- Atendimento digitado: venda/locação e origem. Metas mensais da imobiliária. Aditivo.
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS purpose VARCHAR(10);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS channel VARCHAR(20);
CREATE TABLE IF NOT EXISTS ig_goals (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  month DATE NOT NULL,
  captures INTEGER NOT NULL DEFAULT 0,
  sales INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (tenant_id, month)
);

-- Comunidade, imóvel exclusivo e metas detalhadas. Aditivo.
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS exclusive BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS ig_network_shares (
  property_id UUID PRIMARY KEY REFERENCES ig_properties(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  commission_percent NUMERIC(5,2),
  shared_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_network_shares_tenant ON ig_network_shares(tenant_id);
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS clients INTEGER NOT NULL DEFAULT 0;
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS visits INTEGER NOT NULL DEFAULT 0;
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS proposals INTEGER NOT NULL DEFAULT 0;

-- Funil editável por cliente (NULL = as 6 etapas padrão).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_stages JSONB;

-- Aprovação de imóvel, temporada e validade de proposta (aditivo).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS require_approval BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS pending_approval BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS season_unit VARCHAR(6);
ALTER TABLE ig_proposals ADD COLUMN IF NOT EXISTS valid_until DATE;

-- Perda, tempo de resposta, repasse de lead parado e importação.
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS lost_reason VARCHAR(20);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS first_response_at TIMESTAMPTZ;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS response_tracked BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_leads ALTER COLUMN response_tracked SET DEFAULT TRUE;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS assigned_at TIMESTAMPTZ;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS rotation_count SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS rotation_sla_minutes INTEGER;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS rotation_sla_since TIMESTAMPTZ;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS imported BOOLEAN NOT NULL DEFAULT FALSE;

-- Visualizações do site (src/imobgrowth/visits.js).
CREATE TABLE IF NOT EXISTS ig_site_visits (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  day DATE NOT NULL,
  property_id UUID REFERENCES ig_properties(id) ON DELETE CASCADE,
  utm_source VARCHAR(80) NOT NULL DEFAULT '',
  utm_campaign VARCHAR(120) NOT NULL DEFAULT '',
  views INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_ig_site_visits
  ON ig_site_visits (tenant_id, day, (COALESCE(property_id, '00000000-0000-0000-0000-000000000000'::uuid)), utm_source, utm_campaign);
CREATE TABLE IF NOT EXISTS ig_site_devices (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  day DATE NOT NULL,
  device VARCHAR(8) NOT NULL,
  views INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (tenant_id, day, device)
);
CREATE TABLE IF NOT EXISTS ig_site_salt (
  day DATE PRIMARY KEY,
  salt VARCHAR(64) NOT NULL
);
CREATE TABLE IF NOT EXISTS ig_site_sessions (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  id VARCHAR(36) NOT NULL,
  day DATE NOT NULL,
  visitor VARCHAR(32) NOT NULL,
  device VARCHAR(8) NOT NULL DEFAULT '',
  city VARCHAR(80) NOT NULL DEFAULT '',
  region VARCHAR(8) NOT NULL DEFAULT '',
  channel VARCHAR(10) NOT NULL DEFAULT 'direto',
  utm_source VARCHAR(80) NOT NULL DEFAULT '',
  utm_campaign VARCHAR(120) NOT NULL DEFAULT '',
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  duration_s INTEGER NOT NULL DEFAULT 0,
  pages INTEGER NOT NULL DEFAULT 1,
  form_viewed BOOLEAN NOT NULL DEFAULT FALSE,
  form_started BOOLEAN NOT NULL DEFAULT FALSE,
  form_sent BOOLEAN NOT NULL DEFAULT FALSE,
  whatsapp BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (tenant_id, id)
);
CREATE INDEX IF NOT EXISTS idx_ig_site_sessions_day ON ig_site_sessions(tenant_id, day);
CREATE TABLE IF NOT EXISTS ig_site_session_properties (
  tenant_id UUID NOT NULL,
  session_id VARCHAR(36) NOT NULL,
  property_id UUID NOT NULL REFERENCES ig_properties(id) ON DELETE CASCADE,
  PRIMARY KEY (tenant_id, session_id, property_id),
  FOREIGN KEY (tenant_id, session_id) REFERENCES ig_site_sessions(tenant_id, id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS ig_site_searches (
  tenant_id UUID NOT NULL,
  session_id VARCHAR(36) NOT NULL,
  signature VARCHAR(400) NOT NULL,
  day DATE NOT NULL,
  purpose VARCHAR(10) NOT NULL DEFAULT '',
  property_type VARCHAR(20) NOT NULL DEFAULT '',
  bedrooms SMALLINT NOT NULL DEFAULT 0,
  bathrooms SMALLINT NOT NULL DEFAULT 0,
  parking SMALLINT NOT NULL DEFAULT 0,
  query VARCHAR(60) NOT NULL DEFAULT '',
  amenities TEXT[] NOT NULL DEFAULT '{}',
  results INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (tenant_id, session_id, signature),
  FOREIGN KEY (tenant_id, session_id) REFERENCES ig_site_sessions(tenant_id, id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_ig_site_searches_day ON ig_site_searches(tenant_id, day);
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS amenities TEXT[] NOT NULL DEFAULT '{}';

-- ERP: aluguéis (src/imobgrowth/erp/schema.js).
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

-- ERP: cobrança, financeiro e fiscal.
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

-- Página do cliente (src/imobgrowth/selections.js). Aditivo.
CREATE TABLE IF NOT EXISTS ig_selections (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL UNIQUE REFERENCES ig_leads(id) ON DELETE CASCADE,
  token VARCHAR(64) NOT NULL UNIQUE,
  message VARCHAR(600),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  last_viewed_at TIMESTAMPTZ,
  view_logged_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ
);
CREATE TABLE IF NOT EXISTS ig_selection_items (
  selection_id UUID NOT NULL REFERENCES ig_selections(id) ON DELETE CASCADE,
  property_id UUID NOT NULL REFERENCES ig_properties(id) ON DELETE CASCADE,
  position SMALLINT NOT NULL DEFAULT 0,
  reaction VARCHAR(10),
  reacted_at TIMESTAMPTZ,
  PRIMARY KEY (selection_id, property_id)
);

-- Aparelhos que usam o app (painel: Adoção).
CREATE TABLE IF NOT EXISTS ig_app_clients (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  device_id VARCHAR(64) NOT NULL,
  channel VARCHAR(20) NOT NULL DEFAULT 'web',
  app_version VARCHAR(30),
  version_code INTEGER,
  os VARCHAR(40),
  user_id VARCHAR(64),
  first_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (tenant_id, device_id)
);

-- Termo de adesão (src/imobgrowth/terms.js)
CREATE TABLE IF NOT EXISTS ig_terms_acceptances (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  user_id VARCHAR(64) NOT NULL,
  version VARCHAR(20) NOT NULL,
  text_hash CHAR(64) NOT NULL,
  name VARCHAR(160) NOT NULL,
  document VARCHAR(14) NOT NULL,
  ip VARCHAR(64),
  user_agent VARCHAR(400),
  accepted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, version)
);

-- Contratos digitais (src/imobgrowth/agreements.js)
CREATE TABLE IF NOT EXISTS ig_agreements (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  broker_id VARCHAR(64),
  kind VARCHAR(16) NOT NULL DEFAULT 'custom',
  title VARCHAR(200) NOT NULL,
  body TEXT NOT NULL,
  body_hash CHAR(64),
  status VARCHAR(10) NOT NULL DEFAULT 'draft',
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  lead_id UUID REFERENCES ig_leads(id) ON DELETE SET NULL,
  rent_contract_id UUID,
  proposal_id UUID,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  sent_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  canceled_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_ig_agreements_tenant ON ig_agreements(tenant_id, created_at DESC);
CREATE TABLE IF NOT EXISTS ig_agreement_signers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  agreement_id UUID NOT NULL REFERENCES ig_agreements(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  position SMALLINT NOT NULL DEFAULT 0,
  role VARCHAR(40),
  name VARCHAR(160) NOT NULL,
  document VARCHAR(14),
  phone VARCHAR(40),
  email VARCHAR(255),
  token VARCHAR(64) NOT NULL UNIQUE,
  viewed_at TIMESTAMPTZ,
  accepted_at TIMESTAMPTZ,
  accepted_name VARCHAR(160),
  accepted_document VARCHAR(14),
  ip VARCHAR(64),
  user_agent VARCHAR(400),
  accepted_hash CHAR(64)
);
CREATE INDEX IF NOT EXISTS idx_ig_agreement_signers ON ig_agreement_signers(agreement_id, position);
CREATE TABLE IF NOT EXISTS ig_agreement_templates (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  kind VARCHAR(16) NOT NULL,
  title VARCHAR(200) NOT NULL,
  body TEXT NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (tenant_id, kind)
);
