ALTER TABLE aln_business_company_maps ADD COLUMN IF NOT EXISTS market_id UUID;
ALTER TABLE aln_business_company_maps ALTER COLUMN infrastructure_id DROP NOT NULL;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'aln_business_company_maps_market_fk'
  ) THEN
    ALTER TABLE aln_business_company_maps
    ADD CONSTRAINT aln_business_company_maps_market_fk
    FOREIGN KEY (market_id, owner_email) REFERENCES aln_business_markets(id, owner_email) ON DELETE CASCADE;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS aln_business_company_maps_market ON aln_business_company_maps(market_id, owner_email) WHERE market_id IS NOT NULL;

ALTER TABLE aln_business_company_processes ADD COLUMN IF NOT EXISTS market_id UUID;
ALTER TABLE aln_business_company_processes ALTER COLUMN infrastructure_id DROP NOT NULL;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'aln_business_company_processes_market_fk'
  ) THEN
    ALTER TABLE aln_business_company_processes
    ADD CONSTRAINT aln_business_company_processes_market_fk
    FOREIGN KEY (market_id, owner_email) REFERENCES aln_business_markets(id, owner_email) ON DELETE CASCADE;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS aln_business_company_processes_market_act ON aln_business_company_processes(market_id, owner_email, activity_id) WHERE market_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS aln_business_company_processes_market_idx ON aln_business_company_processes(owner_email, market_id);

-- Migra dados existentes de infraestrutura para mercado quando houver link estabelecido
UPDATE aln_business_company_maps m
SET market_id = l.market_id
FROM aln_business_market_links l
WHERE m.market_id IS NULL AND m.infrastructure_id = l.infrastructure_id AND m.owner_email = l.owner_email;

UPDATE aln_business_company_processes p
SET market_id = l.market_id
FROM aln_business_market_links l
WHERE p.market_id IS NULL AND p.infrastructure_id = l.infrastructure_id AND p.owner_email = l.owner_email;
