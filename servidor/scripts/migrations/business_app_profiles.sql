CREATE TABLE IF NOT EXISTS aln_business_app_profiles (
  owner_email VARCHAR(255) NOT NULL,
  bu_key VARCHAR(60) NOT NULL,
  app VARCHAR(30) NOT NULL,
  dados JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (owner_email, bu_key, app)
);
