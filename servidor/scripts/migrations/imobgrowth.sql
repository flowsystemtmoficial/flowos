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
