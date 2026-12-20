-- Plano Odisseia por BU e por produto (2027–2031). `produto` vazio = a BU inteira. Aditiva e idempotente.
-- A Odisseia pessoal continua em aln_revisoes_ano (chave owner+ano) e não é tocada.
CREATE TABLE IF NOT EXISTS aln_bu_odisseia (
  owner_email VARCHAR(255) NOT NULL,
  bu_key VARCHAR(40) NOT NULL,
  produto VARCHAR(40) NOT NULL DEFAULT '',
  ano INTEGER NOT NULL CHECK (ano BETWEEN 2000 AND 2100),
  palavra VARCHAR(80),
  dados JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (owner_email, bu_key, produto, ano)
);
