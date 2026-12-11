ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS primary_kpi JSONB NOT NULL DEFAULT '{}';
