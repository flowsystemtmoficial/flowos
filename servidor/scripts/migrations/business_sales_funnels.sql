CREATE TABLE IF NOT EXISTS aln_sales_funnels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'funil',
  infra_key VARCHAR(60) NOT NULL DEFAULT '',
  dados JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_aln_sales_funnels_owner ON aln_sales_funnels(owner_email, updated_at DESC);
