-- Site público de uma Infraestrutura de IA (Triforce › Infraestrutura › Recursos › Site).
-- Aditiva: só cria a tabela se não existir. `draft` é o que o editor salva; `published` é o que o site lê.
CREATE TABLE IF NOT EXISTS aln_infra_sites (
  infra_key VARCHAR(80) PRIMARY KEY,
  owner_email VARCHAR(255) NOT NULL,
  draft JSONB NOT NULL DEFAULT '{}'::jsonb,
  published JSONB,
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
