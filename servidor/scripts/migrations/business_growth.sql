CREATE TABLE IF NOT EXISTS aln_business_clients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL, contact TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'prospect' CHECK(status IN ('prospect','ativo','inativo')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(id,owner_email)
);
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_clients_name ON aln_business_clients(owner_email,lower(trim(name)));
CREATE TABLE IF NOT EXISTS aln_business_journeys (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL, client_id UUID, strategy_id UUID, offer_id UUID,
  stage VARCHAR(20) NOT NULL DEFAULT 'diagnostico' CHECK(stage IN ('diagnostico','proposta','contratacao','implantacao','operacao','resultado','expansao','pausada')),
  bottleneck TEXT NOT NULL DEFAULT '', goal TEXT NOT NULL DEFAULT '', responsible TEXT NOT NULL DEFAULT '',
  delivery_plan TEXT NOT NULL DEFAULT '', delivery_evidence TEXT NOT NULL DEFAULT '',
  execution_mode VARCHAR(20) NOT NULL DEFAULT 'planejamento' CHECK(execution_mode IN ('planejamento','regras','ia','hibrido')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(id,owner_email), UNIQUE(infrastructure_id,owner_email),
  FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE,
  FOREIGN KEY(client_id,owner_email) REFERENCES aln_business_clients(id,owner_email),
  FOREIGN KEY(strategy_id,owner_email) REFERENCES aln_business_strategies(id,owner_email),
  FOREIGN KEY(offer_id,owner_email) REFERENCES aln_business_offers(id,owner_email)
);
CREATE TABLE IF NOT EXISTS aln_business_proposals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL, client_id UUID NOT NULL, offer_id UUID,
  revision INTEGER NOT NULL, title VARCHAR(160) NOT NULL, terms JSONB NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'proposta' CHECK(status IN ('proposta','aceita')),
  acceptance_evidence TEXT NOT NULL DEFAULT '', accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), UNIQUE(id,owner_email), UNIQUE(infrastructure_id,revision),
  FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE,
  FOREIGN KEY(client_id,owner_email) REFERENCES aln_business_clients(id,owner_email),
  FOREIGN KEY(offer_id,owner_email) REFERENCES aln_business_offers(id,owner_email)
);
CREATE TABLE IF NOT EXISTS aln_business_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL, proposal_id UUID, period DATE NOT NULL,
  metric VARCHAR(160) NOT NULL, unit VARCHAR(40) NOT NULL DEFAULT '',
  baseline NUMERIC(16,4) NOT NULL, observed NUMERIC(16,4) NOT NULL, target NUMERIC(16,4),
  direction VARCHAR(20) NOT NULL CHECK(direction IN ('aumentar','reduzir')),
  evidence TEXT NOT NULL, status VARCHAR(20) NOT NULL CHECK(status IN ('registrado','validado')),
  reviewer VARCHAR(160) NOT NULL DEFAULT '', eligible_result NUMERIC(14,2), attribution TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(id,owner_email), UNIQUE(infrastructure_id,period,metric),
  FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE,
  FOREIGN KEY(proposal_id,owner_email) REFERENCES aln_business_proposals(id,owner_email)
);
CREATE TABLE IF NOT EXISTS aln_business_finance (
-- Ledger de caixa: custos previstos das conexões não são somados aos realizados.
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL, occurred_on DATE NOT NULL, kind VARCHAR(20) NOT NULL CHECK(kind IN ('entrada','saida')),
  category VARCHAR(40) NOT NULL, amount NUMERIC(14,2) NOT NULL CHECK(amount>0),
  status VARCHAR(20) NOT NULL CHECK(status IN ('previsto','realizado','cancelado')), description TEXT NOT NULL,
  reference VARCHAR(160) NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(id,owner_email),
  FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE
);
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_results_fee_period ON aln_business_results(proposal_id,period) WHERE eligible_result IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_finance_reference ON aln_business_finance(owner_email,infrastructure_id,reference) WHERE reference<>'';
ALTER TABLE aln_business_finance DROP CONSTRAINT IF EXISTS aln_business_finance_status_check;
ALTER TABLE aln_business_finance ADD CONSTRAINT aln_business_finance_status_check CHECK(status IN ('previsto','realizado','cancelado'));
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
CREATE TABLE IF NOT EXISTS aln_business_system_infrastructures (
  owner_email VARCHAR(255) NOT NULL, infrastructure_id UUID NOT NULL, system_id UUID NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), PRIMARY KEY(infrastructure_id,system_id),
  FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE,
  FOREIGN KEY(system_id,owner_email) REFERENCES aln_business_systems(id,owner_email) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS aln_business_finance_period ON aln_business_finance(owner_email,occurred_on);
CREATE TABLE IF NOT EXISTS aln_business_growth_audit (
  id BIGSERIAL PRIMARY KEY, owner_email VARCHAR(255) NOT NULL, entity TEXT NOT NULL,
  record_id UUID NOT NULL, operation TEXT NOT NULL, before_data JSONB, after_data JSONB, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS aln_business_growth_audit_owner ON aln_business_growth_audit(owner_email,created_at DESC);
CREATE OR REPLACE FUNCTION aln_business_growth_audit_fn() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP='DELETE' THEN
    INSERT INTO aln_business_growth_audit(owner_email,entity,record_id,operation,before_data) VALUES(OLD.owner_email,TG_TABLE_NAME,OLD.id,TG_OP,to_jsonb(OLD));
    RETURN OLD;
  ELSIF TG_OP='UPDATE' THEN
    IF to_jsonb(OLD) IS DISTINCT FROM to_jsonb(NEW) THEN
      INSERT INTO aln_business_growth_audit(owner_email,entity,record_id,operation,before_data,after_data) VALUES(NEW.owner_email,TG_TABLE_NAME,NEW.id,TG_OP,to_jsonb(OLD),to_jsonb(NEW));
    END IF;
  ELSE
    INSERT INTO aln_business_growth_audit(owner_email,entity,record_id,operation,after_data) VALUES(NEW.owner_email,TG_TABLE_NAME,NEW.id,TG_OP,to_jsonb(NEW));
  END IF;
  RETURN NEW;
END $$;
DO $$ DECLARE t TEXT; BEGIN
  FOREACH t IN ARRAY ARRAY['aln_business_clients','aln_business_journeys','aln_business_proposals','aln_business_results','aln_business_finance'] LOOP
    IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname=t||'_audit') THEN
      EXECUTE format('CREATE TRIGGER %I AFTER INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION aln_business_growth_audit_fn()',t||'_audit',t);
    END IF;
  END LOOP;
END $$;
INSERT INTO aln_business_clients(owner_email,name)
SELECT DISTINCT ON(owner_email,lower(trim(client))) owner_email,trim(client) FROM aln_business_infrastructures WHERE trim(client)<>'' ORDER BY owner_email,lower(trim(client)),created_at
ON CONFLICT DO NOTHING;
INSERT INTO aln_business_journeys(owner_email,infrastructure_id,client_id)
SELECT i.owner_email,i.id,c.id FROM aln_business_infrastructures i LEFT JOIN aln_business_clients c ON c.owner_email=i.owner_email AND lower(trim(c.name))=lower(trim(i.client))
ON CONFLICT(infrastructure_id,owner_email) DO NOTHING;
