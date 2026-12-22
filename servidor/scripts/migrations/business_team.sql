CREATE TABLE IF NOT EXISTS aln_business_team (
  owner_email VARCHAR(255) PRIMARY KEY,
  dados JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
