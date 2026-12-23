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
