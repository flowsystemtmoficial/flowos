CREATE TABLE IF NOT EXISTS aln_business_infra_clients (
  owner_email VARCHAR(255) NOT NULL,
  bu_key VARCHAR(60) NOT NULL,
  ref VARCHAR(120) NOT NULL,
  tipo VARCHAR(10) NOT NULL DEFAULT '',
  mensalidade NUMERIC(12,2),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (owner_email, bu_key, ref)
);
