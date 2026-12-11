CREATE TABLE IF NOT EXISTS aln_business_infrastructures (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  client VARCHAR(160) NOT NULL DEFAULT '',
  environment VARCHAR(20) NOT NULL DEFAULT 'producao' CHECK (environment IN ('producao','homologacao','desenvolvimento')),
  status VARCHAR(20) NOT NULL DEFAULT 'planejada' CHECK (status IN ('planejada','ativa','pausada','arquivada')),
  revenue NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (revenue >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id, owner_email)
);
CREATE TABLE IF NOT EXISTS aln_business_modules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  kind VARCHAR(20) NOT NULL CHECK (kind IN ('atendimento','ia','automacao','dados','observabilidade','outro')),
  description TEXT NOT NULL DEFAULT '',
  provider VARCHAR(160) NOT NULL DEFAULT '',
  version VARCHAR(80) NOT NULL DEFAULT '1.0',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id, owner_email),
  UNIQUE (owner_email, name)
);
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS provides TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS needs TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS layer VARCHAR(20);
UPDATE aln_business_modules SET layer=CASE kind WHEN 'dados' THEN 'dados' WHEN 'ia' THEN 'inteligencia' WHEN 'atendimento' THEN 'interface' WHEN 'observabilidade' THEN 'governanca' ELSE 'orquestracao' END WHERE layer IS NULL;
DO $$ BEGIN
  IF NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conname='aln_business_module_layer_check') THEN
    ALTER TABLE aln_business_modules ADD CONSTRAINT aln_business_module_layer_check CHECK(layer IS NULL OR layer IN ('dados','inteligencia','orquestracao','interface','governanca'));
  END IF;
END $$;
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS layers JSONB NOT NULL DEFAULT '{}';
UPDATE aln_business_infrastructures SET layers=jsonb_build_object(
  'dados',jsonb_build_object('status','pendente','plan','','owner','','evidence',''),
  'inteligencia',jsonb_build_object('status','pendente','plan','','owner','','evidence',''),
  'orquestracao',jsonb_build_object('status','pendente','plan','','owner','','evidence',''),
  'interface',jsonb_build_object('status','pendente','plan','','owner','','evidence',''),
  'governanca',jsonb_build_object('status','pendente','plan','','owner','','evidence','')) || layers
WHERE NOT(layers ?& ARRAY['dados','inteligencia','orquestracao','interface','governanca']);
CREATE TABLE IF NOT EXISTS aln_business_connections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL,
  module_id UUID NOT NULL,
  alias VARCHAR(160) NOT NULL,
  provider VARCHAR(160) NOT NULL DEFAULT '',
  endpoint VARCHAR(2048) NOT NULL DEFAULT '',
  instance VARCHAR(160) NOT NULL DEFAULT '',
  model VARCHAR(160) NOT NULL DEFAULT '',
  credential_ref VARCHAR(255) NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'configurando' CHECK (status IN ('configurando','ativa','pausada')),
  monthly_cost NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (monthly_cost >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (infrastructure_id, owner_email) REFERENCES aln_business_infrastructures(id, owner_email) ON DELETE CASCADE,
  FOREIGN KEY (module_id, owner_email) REFERENCES aln_business_modules(id, owner_email) ON DELETE RESTRICT,
  UNIQUE (infrastructure_id, alias)
);
CREATE INDEX IF NOT EXISTS idx_aln_business_infra_owner ON aln_business_infrastructures(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_modules_owner ON aln_business_modules(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_connections_owner ON aln_business_connections(owner_email, infrastructure_id);
CREATE INDEX IF NOT EXISTS idx_aln_business_connections_module ON aln_business_connections(module_id, owner_email);

CREATE TABLE IF NOT EXISTS aln_business_tools (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  provider VARCHAR(160) NOT NULL DEFAULT '',
  pricing_model VARCHAR(40) NOT NULL DEFAULT 'mensal' CHECK (pricing_model IN ('mensal','uso','gratuito','outro')),
  cost_monthly NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (cost_monthly >= 0),
  cost_unit NUMERIC(12,4) NOT NULL DEFAULT 0 CHECK (cost_unit >= 0),
  unit_name VARCHAR(80) NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  plans JSONB NOT NULL DEFAULT '[]',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id, owner_email),
  UNIQUE (owner_email, name)
);
ALTER TABLE aln_business_tools ADD COLUMN IF NOT EXISTS plans JSONB NOT NULL DEFAULT '[]';

CREATE TABLE IF NOT EXISTS aln_business_module_tools (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  module_id UUID NOT NULL,
  tool_id UUID NOT NULL,
  plan_id VARCHAR(80) NOT NULL DEFAULT '',
  plan_name VARCHAR(120) NOT NULL DEFAULT '',
  cost_monthly NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (cost_monthly >= 0),
  notes TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (module_id, owner_email) REFERENCES aln_business_modules(id, owner_email) ON DELETE CASCADE,
  FOREIGN KEY (tool_id, owner_email) REFERENCES aln_business_tools(id, owner_email) ON DELETE RESTRICT,
  UNIQUE (module_id, tool_id)
);
ALTER TABLE aln_business_module_tools ADD COLUMN IF NOT EXISTS plan_id VARCHAR(80) NOT NULL DEFAULT '';
ALTER TABLE aln_business_module_tools ADD COLUMN IF NOT EXISTS plan_name VARCHAR(120) NOT NULL DEFAULT '';
ALTER TABLE aln_business_module_tools ADD COLUMN IF NOT EXISTS cost_monthly NUMERIC(12,2) NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS idx_aln_business_tools_owner ON aln_business_tools(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_mod_tools_module ON aln_business_module_tools(module_id, owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_mod_tools_tool ON aln_business_module_tools(tool_id, owner_email);

CREATE TABLE IF NOT EXISTS aln_business_strategies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  niche VARCHAR(160) NOT NULL DEFAULT '',
  icp_description TEXT NOT NULL DEFAULT '',
  buying_triggers TEXT[] NOT NULL DEFAULT '{}',
  objections TEXT[] NOT NULL DEFAULT '{}',
  limiting_beliefs TEXT[] NOT NULL DEFAULT '{}',
  communication_channels TEXT[] NOT NULL DEFAULT '{}',
  conversion_points TEXT[] NOT NULL DEFAULT '{}',
  notes TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'ativa' CHECK (status IN ('ativa','rascunho','pausada','arquivada')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id, owner_email)
);

CREATE TABLE IF NOT EXISTS aln_business_offers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  strategy_id UUID,
  name VARCHAR(160) NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'Oferta',
  positioning VARCHAR(1000) NOT NULL DEFAULT '',
  personality VARCHAR(1000) NOT NULL DEFAULT '',
  headline VARCHAR(255) NOT NULL DEFAULT '',
  expanded_promise TEXT NOT NULL DEFAULT '',
  price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (price >= 0),
  pricing_model VARCHAR(40) NOT NULL DEFAULT 'recorrente_mensal' CHECK (pricing_model IN ('recorrente_mensal','unico','setup_mais_mensal','por_performance','outro')),
  plans JSONB NOT NULL DEFAULT '[]'::jsonb,
  deliverables TEXT[] NOT NULL DEFAULT '{}',
  guarantee VARCHAR(255) NOT NULL DEFAULT '',
  bonuses TEXT[] NOT NULL DEFAULT '{}',
  status VARCHAR(20) NOT NULL DEFAULT 'ativa' CHECK (status IN ('ativa','rascunho','pausada','arquivada')),
  notes TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (strategy_id, owner_email) REFERENCES aln_business_strategies(id, owner_email) ON DELETE SET NULL,
  UNIQUE (id, owner_email)
);

-- Planos são entidades próprias da oferta. O JSONB da oferta é mantido apenas
-- para compatibilidade com registros antigos e integrações já publicadas.
CREATE TABLE IF NOT EXISTS aln_business_offer_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  offer_id UUID NOT NULL,
  name VARCHAR(120) NOT NULL,
  model VARCHAR(3) NOT NULL DEFAULT 'DIY' CHECK (model IN ('DIY','DWY','DFY')),
  headline VARCHAR(255) NOT NULL DEFAULT '',
  bullets TEXT[] NOT NULL DEFAULT '{}',
  setup_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (setup_price >= 0),
  monthly_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (monthly_price >= 0),
  order_index INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (offer_id, owner_email) REFERENCES aln_business_offers(id, owner_email) ON DELETE CASCADE,
  UNIQUE (id, owner_email)
);

CREATE INDEX IF NOT EXISTS idx_aln_business_strategies_owner ON aln_business_strategies(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_offers_owner ON aln_business_offers(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_offers_strat ON aln_business_offers(strategy_id, owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_offer_plans_offer ON aln_business_offer_plans(offer_id, owner_email, order_index);

CREATE TABLE IF NOT EXISTS aln_business_agents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  role_description TEXT NOT NULL DEFAULT '',
  functions TEXT[] NOT NULL DEFAULT '{}',
  performance_metrics JSONB NOT NULL DEFAULT '[]',
  context_inputs TEXT[] NOT NULL DEFAULT '{}',
  strategy_id UUID,
  module_id UUID,
  status VARCHAR(20) NOT NULL DEFAULT 'ativo' CHECK (status IN ('ativo','treinamento','pausado','arquivado')),
  notes TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (strategy_id, owner_email) REFERENCES aln_business_strategies(id, owner_email) ON DELETE SET NULL,
  FOREIGN KEY (module_id, owner_email) REFERENCES aln_business_modules(id, owner_email) ON DELETE SET NULL,
  UNIQUE (id, owner_email)
);

CREATE INDEX IF NOT EXISTS idx_aln_business_agents_owner ON aln_business_agents(owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_agents_strat ON aln_business_agents(strategy_id, owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_agents_mod ON aln_business_agents(module_id, owner_email);

-- Persona: o contexto humano e comercial que orienta estratégia, oferta e IA.
CREATE TABLE IF NOT EXISTS aln_business_personas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL,
  name VARCHAR(160) NOT NULL,
  profile TEXT NOT NULL DEFAULT '',
  characteristics TEXT NOT NULL DEFAULT '',
  mindset_pains TEXT NOT NULL DEFAULT '',
  central_problem TEXT NOT NULL DEFAULT '',
  inaction_cost TEXT NOT NULL DEFAULT '',
  desires TEXT NOT NULL DEFAULT '',
  aspirations TEXT NOT NULL DEFAULT '',
  transformation TEXT NOT NULL DEFAULT '',
  language_quotes TEXT NOT NULL DEFAULT '',
  objections TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'ativa' CHECK (status IN ('ativa','rascunho','arquivada')),
  notes TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (infrastructure_id, owner_email) REFERENCES aln_business_infrastructures(id, owner_email) ON DELETE CASCADE,
  UNIQUE (id, owner_email)
);
CREATE INDEX IF NOT EXISTS idx_aln_business_personas_owner ON aln_business_personas(owner_email, infrastructure_id);

-- Marca: diretrizes de comunicação que mantêm a experiência coerente em cada canal.
CREATE TABLE IF NOT EXISTS aln_business_brands (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL,
  name VARCHAR(160) NOT NULL,
  logo_url TEXT NOT NULL DEFAULT '',
  voice_tone TEXT NOT NULL DEFAULT '',
  personality TEXT NOT NULL DEFAULT '',
  keywords TEXT NOT NULL DEFAULT '',
  avoid_terms TEXT NOT NULL DEFAULT '',
  master_message TEXT NOT NULL DEFAULT '',
  commercial_message TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'ativa' CHECK (status IN ('ativa','rascunho','arquivada')),
  notes TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (infrastructure_id, owner_email) REFERENCES aln_business_infrastructures(id, owner_email) ON DELETE CASCADE,
  UNIQUE (id, owner_email)
);
CREATE INDEX IF NOT EXISTS idx_aln_business_brands_owner ON aln_business_brands(owner_email, infrastructure_id);



CREATE TABLE IF NOT EXISTS aln_business_systems (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'rascunho' CHECK (status IN ('rascunho','configurando','pausada','arquivada')),
  stages JSONB NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(stages) = 'array'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id, owner_email)
);
CREATE INDEX IF NOT EXISTS idx_aln_business_systems_owner ON aln_business_systems(owner_email);

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'aln_business_systems') THEN
    BEGIN
      ALTER TABLE aln_business_systems ADD CONSTRAINT aln_business_systems_id_owner_uq UNIQUE (id, owner_email);
    EXCEPTION
      WHEN duplicate_object OR duplicate_table THEN
        NULL;
    END;
  END IF;
END $$;

ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS market VARCHAR(160) NOT NULL DEFAULT '';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS niche VARCHAR(160) NOT NULL DEFAULT '';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS pains TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS mechanism TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS offer_definition TEXT NOT NULL DEFAULT '';

ALTER TABLE aln_business_tools ADD COLUMN IF NOT EXISTS category VARCHAR(20) NOT NULL DEFAULT 'ferramenta' CHECK (category IN ('ferramenta','servidor'));
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS architecture JSONB NOT NULL DEFAULT '{"version":1,"pattern":"ai-first"}';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS commercial JSONB NOT NULL DEFAULT '{"version":1}';
