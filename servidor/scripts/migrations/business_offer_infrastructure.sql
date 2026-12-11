ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS infrastructure_id UUID;
CREATE INDEX IF NOT EXISTS idx_aln_business_offers_infra ON aln_business_offers(infrastructure_id, owner_email);
