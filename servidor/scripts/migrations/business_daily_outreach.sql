CREATE TABLE IF NOT EXISTS aln_daily_outreach (
  owner_email VARCHAR(255) NOT NULL,
  dia DATE NOT NULL,
  total INTEGER NOT NULL DEFAULT 0,
  meta INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (owner_email, dia)
);
