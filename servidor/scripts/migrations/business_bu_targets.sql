-- Metas por BU (infraestrutura de IA) e perfil da BU (responsável e estágio). Aditiva e idempotente.
-- Roda sozinha na cadeia `ready()` de alinhamento_business_routes.js.
CREATE TABLE IF NOT EXISTS aln_business_targets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL,
  metric VARCHAR(30) NOT NULL,
  target NUMERIC(16,2) NOT NULL,
  due_on DATE NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(id, owner_email),
  UNIQUE(infrastructure_id, metric, due_on),
  FOREIGN KEY(infrastructure_id, owner_email) REFERENCES aln_business_infrastructures(id, owner_email) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_aln_business_targets_owner ON aln_business_targets(owner_email, infrastructure_id);
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS responsible VARCHAR(120) NOT NULL DEFAULT '';
ALTER TABLE aln_business_infrastructures ADD COLUMN IF NOT EXISTS stage VARCHAR(20) NOT NULL DEFAULT 'ideia';
