-- Workspaces criados pelo próprio sistema (ex.: ImobGrowth). Aditiva e idempotente.
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS system_key VARCHAR(40);
ALTER TABLE aln_business_markets ADD COLUMN IF NOT EXISTS system_key VARCHAR(40);
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_infrastructures_system_key
  ON aln_business_infrastructures(owner_email, system_key) WHERE system_key IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_markets_system_key
  ON aln_business_markets(owner_email, system_key) WHERE system_key IS NOT NULL;
