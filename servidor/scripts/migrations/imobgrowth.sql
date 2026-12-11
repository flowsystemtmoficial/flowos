-- ImobGrowth: clientes (tenants) e imóveis. Aditivo e idempotente.
-- Espelha IMOB_SCHEMA_SQL de src/imobgrowth/service.js (aplicado também no boot da API).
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
