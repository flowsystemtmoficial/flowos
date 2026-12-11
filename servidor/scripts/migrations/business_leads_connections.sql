ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS niche VARCHAR(160) NOT NULL DEFAULT '';
ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS infrastructure_id UUID;
ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS offer_id UUID;
ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS indicated_plan VARCHAR(160) NOT NULL DEFAULT '';
ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS next_step TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_leads ADD COLUMN IF NOT EXISTS next_step_date DATE;

