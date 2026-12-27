-- Foto mensal de MRR, custo e clientes pagantes de cada BU (Visão geral › Rota até a meta).
CREATE TABLE IF NOT EXISTS aln_business_mrr_snapshots (
  owner_email VARCHAR(255) NOT NULL,
  bu_key VARCHAR(80) NOT NULL,
  mes CHAR(7) NOT NULL,
  mrr NUMERIC(14,2) NOT NULL DEFAULT 0,
  custo NUMERIC(14,2) NOT NULL DEFAULT 0,
  clientes INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (owner_email, bu_key, mes)
);
